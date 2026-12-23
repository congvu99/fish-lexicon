class_name SoundSynth
extends Node
## Âm thanh hiệu ứng + nhạc nền tổng hợp bằng code (không cần file âm thanh, không vướng bản quyền).
## Tạo sẵn 1 lần lúc khởi động, phát qua nhóm AudioStreamPlayer để nhiều tiếng chồng nhau được.

const RATE := 22050
const VOICES := 8
const MUSIC_DB := -16.0

var _sounds: Dictionary = {}
var _players: Array = []
var _next := 0
var _music: AudioStreamPlayer


func _ready() -> void:
	_sounds = {
		"shoot": _render(0.14, func(t): return _sweep(t, 900.0, 300.0, 0.14) * _env(t, 0.005, 0.14) * 0.5),
		"net": _render(0.35, func(t): return (_noise() * 0.6 + _sine(t, 180.0) * 0.4) * _env(t, 0.01, 0.35) * 0.55),
		"coin": _render(0.32, func(t): return (_sine(t, 1318.5) * (1.0 if t < 0.08 else 0.0) + _sine(t, 1760.0) * (1.0 if t >= 0.08 else 0.0)) * _env(t, 0.002, 0.32) * 0.35),
		"wrong": _render(0.35, func(t): return _square(t, 110.0 - t * 80.0) * _env(t, 0.01, 0.35) * 0.25),
		"combo": _render(0.45, func(t): return _sine(t, [523.25, 659.25, 783.99, 1046.5][mini(int(t / 0.09), 3)]) * _env(t, 0.005, 0.45) * 0.35),
		"boss": _render(1.6, func(t): return (_sine(t, 55.0 + sin(t * 6.0) * 8.0) + _noise() * 0.25) * _env(t, 0.2, 1.6) * 0.7),
		"explode": _render(1.0, func(t): return (_noise() * 0.8 + _sine(t, 60.0) * 0.6) * _env(t, 0.003, 1.0) * 0.7),
		"torpedo": _render(0.5, func(t): return (_noise() * 0.5 + _sweep(t, 140.0, 60.0, 0.5)) * _env(t, 0.01, 0.5) * 0.6),
		"laser": _render(0.3, func(t): return _square(t, 1800.0 - t * 4500.0) * _env(t, 0.002, 0.3) * 0.18 + _sine(t, 2400.0 - t * 5000.0) * _env(t, 0.002, 0.3) * 0.2),
		"zap": _render(0.4, func(t): return (_noise() * (0.5 + 0.5 * signf(sin(t * 260.0))) * 0.6 + _square(t, 90.0) * 0.2) * _env(t, 0.002, 0.4) * 0.5),
		"boom": _render(0.6, func(t): return (_noise() * 0.7 + _sine(t, 70.0 - t * 40.0) * 0.7) * _env(t, 0.002, 0.6) * 0.65),
		"tide": _render(1.2, func(t): return (_sine(t, 392.0 * (1.0 + t * 0.5)) + _sine(t, 587.3 * (1.0 + t * 0.5)) * 0.6) * _env(t, 0.05, 1.2) * 0.3),
	}
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	_music.stream = _render_music()
	_music.volume_db = MUSIC_DB
	add_child(_music)


## Dừng hết trước khi rời cây: tiếng đang phát giữ playback trong AudioServer → rò bộ nhớ lúc thoát game.
func _exit_tree() -> void:
	for p in _players + [_music]:
		p.stop()
		p.stream = null


func play(name: String, volume_db: float = 0.0) -> void:
	if not _sounds.has(name):
		return
	var p: AudioStreamPlayer = _players[_next]
	_next = (_next + 1) % VOICES
	p.stream = _sounds[name]
	p.volume_db = volume_db
	p.pitch_scale = randf_range(0.95, 1.05)
	p.play()


func start_music() -> void:
	if not _music.playing:
		_music.play()


func _render(seconds: float, fn: Callable) -> AudioStreamWAV:
	var n := int(seconds * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		data.encode_s16(i * 2, int(clampf(fn.call(float(i) / RATE), -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	return wav


## Nhạc nền 16 giây lặp: 4 hợp âm pad dịu (Am – F – C – G) có rung nhẹ + giai điệu chuông thưa.
func _render_music() -> AudioStreamWAV:
	var chords := [[220.0, 261.63, 329.63], [174.61, 220.0, 261.63], [130.81, 196.0, 261.63], [196.0, 246.94, 293.66]]
	var bells := [659.25, 523.25, 587.33, 493.88]
	var wav := _render(16.0, func(t):
		var ci := int(t / 4.0) % 4
		var local := fmod(t, 4.0)
		var pad := 0.0
		for f in chords[ci]:
			pad += _sine(t, f * (1.0 + 0.002 * sin(t * 3.0))) + 0.3 * _sine(t, f * 2.0)
		var fade := minf(local / 0.8, 1.0) * minf((4.0 - local) / 0.8, 1.0)
		var bell_t := fmod(local, 2.0)
		var bell := _sine(t, bells[ci] * (1.0 if bell_t < 1.0 else 1.5)) * exp(-bell_t * 3.0) * 0.5
		return (pad * 0.12 * fade + bell * 0.25)
	)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = int(16.0 * RATE)
	return wav


static func _sine(t: float, f: float) -> float:
	return sin(TAU * f * t)


static func _square(t: float, f: float) -> float:
	return 1.0 if fmod(t * f, 1.0) < 0.5 else -1.0


static func _sweep(t: float, f0: float, f1: float, dur: float) -> float:
	var k := t / dur
	return sin(TAU * (f0 * t + (f1 - f0) * k * t * 0.5))


static func _noise() -> float:
	return randf_range(-1.0, 1.0)


## Bao âm: lên nhanh trong attack giây, tắt dần theo hàm mũ tới hết dur.
static func _env(t: float, attack: float, dur: float) -> float:
	var a := minf(t / attack, 1.0)
	return a * exp(-4.0 * t / dur)
