shader_type canvas_item;
// Nền biển: chuyển màu theo độ sâu + vân sáng (caustics) + tia sáng mặt trời; gold_tide nhuộm vàng khi "thuỷ triều vàng".
uniform vec4 top_color : source_color = vec4(0.06, 0.38, 0.58, 1.0);
uniform vec4 bottom_color : source_color = vec4(0.01, 0.05, 0.13, 1.0);
uniform float gold_tide : hint_range(0.0, 1.0) = 0.0;

float caustic(vec2 uv, float t) {
	vec2 p = uv * 7.0;
	float c = 0.0;
	for (int i = 0; i < 3; i++) {
		p += vec2(sin(p.y * 1.3 + t * 0.7), cos(p.x * 1.1 - t * 0.6));
		c += 1.0 / (1.0 + 6.0 * abs(sin(p.x) + sin(p.y)));
	}
	return c / 3.0;
}

void fragment() {
	vec2 uv = UV;
	float t = TIME;
	vec3 col = mix(top_color.rgb, bottom_color.rgb, smoothstep(0.0, 1.0, uv.y));
	float c = caustic(uv * vec2(1.7, 1.0), t);
	col += vec3(0.25, 0.5, 0.55) * pow(c, 3.0) * (1.0 - uv.y) * 0.7;
	float x = uv.x + uv.y * 0.28;
	float ray = smoothstep(0.62, 1.0, sin(x * 13.0 + t * 0.25) * 0.5 + 0.5)
		+ 0.6 * smoothstep(0.75, 1.0, sin(x * 23.0 - t * 0.4) * 0.5 + 0.5);
	col += vec3(0.6, 0.88, 0.95) * ray * smoothstep(1.0, 0.0, uv.y) * 0.11;
	float lum = dot(col, vec3(0.3, 0.59, 0.11));
	vec3 gold = vec3(1.0, 0.74, 0.28) * (0.25 + lum * 1.9);
	COLOR = vec4(mix(col, gold, gold_tide), 1.0);
}
