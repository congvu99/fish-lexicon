shader_type canvas_item;
// Thân cá: vảy xếp lệch hàng, vệt ánh kim chạy dọc thân, viền tối ở mép (tạo khối), quầng phát sáng tuỳ chọn.
// UV do fish.gd truyền: x = 1 ở đầu cá, 0 ở cuống đuôi (không phụ thuộc hướng bơi); y = 0 lưng, 1 bụng.
uniform float sheen_speed = 0.35;
uniform float glow_amount = 0.0;
uniform vec4 glow_color : source_color = vec4(1.0, 0.3, 0.9, 1.0);

void fragment() {
	vec2 uv = UV;
	vec3 base = COLOR.rgb;
	vec2 s = uv * vec2(13.0, 7.0);
	s.x += step(1.0, mod(s.y, 2.0)) * 0.5;
	float r = length(fract(s) - vec2(0.5, 0.0));
	float scale_line = smoothstep(0.40, 0.48, r) * (1.0 - smoothstep(0.48, 0.56, r));
	float scale_mask = 1.0 - smoothstep(0.62, 0.78, uv.x);
	base *= 1.0 - 0.22 * scale_line * scale_mask;
	float edge = length((uv - 0.5) * vec2(2.0, 2.0));
	base *= 1.0 - 0.45 * smoothstep(0.62, 1.0, edge);
	float band = fract(uv.x * 0.8 + uv.y * 0.35 - TIME * sheen_speed);
	float sheen = smoothstep(0.08, 0.0, abs(band - 0.5)) * (1.0 - uv.y) * 0.55;
	vec3 irid = 0.5 + 0.5 * cos(6.2831 * (uv.x + TIME * 0.1) + vec3(0.0, 2.1, 4.2));
	base += sheen * mix(vec3(1.0), irid, 0.5);
	base += glow_color.rgb * glow_amount * (0.6 + 0.4 * sin(TIME * 5.0));
	COLOR = vec4(base, COLOR.a);
}
