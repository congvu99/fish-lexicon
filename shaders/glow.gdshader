shader_type canvas_item;
render_mode blend_add;
// Quầng sáng cộng màu cho cá boss / đạn / lưới (vẽ lên hình tròn mềm).
uniform vec4 glow_color : source_color = vec4(1.0, 0.8, 0.3, 1.0);
uniform float pulse_speed = 3.0;

void fragment() {
	float d = distance(UV, vec2(0.5));
	float a = smoothstep(0.5, 0.0, d);
	a *= 0.75 + 0.25 * sin(TIME * pulse_speed);
	COLOR = vec4(glow_color.rgb, glow_color.a * a * a);
}
