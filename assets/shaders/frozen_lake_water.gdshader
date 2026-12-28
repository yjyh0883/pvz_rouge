shader_type canvas_item;

varying vec4 v_modulate;

uniform float ripple_speed : hint_range(0.0, 2.0) = 0.24;
uniform float caustic_strength : hint_range(0.0, 0.45) = 0.14;
uniform float night_strength : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	float t = TIME * ripple_speed;
	vec2 warp = vec2(sin(UV.y * 24.0 + t * 1.4), cos(UV.x * 32.0 - t * 1.1)) * 0.0022;
	vec4 base = texture(TEXTURE, clamp(UV + warp, vec2(0.0), vec2(1.0)));

	// 细尺度圆润焦散网纹 + 克制星点反光（深钴蓝底色与亮青冰面强对比）
	float na = vnoise(UV * vec2(22.0, 10.0) + vec2(t * 0.65, t * 0.18));
	float nb = vnoise(UV * vec2(32.0, 14.5) + vec2(-t * 0.48, t * 0.30));
	float ridge = 1.0 - abs(na - nb) * 2.25;
	float caustic = smoothstep(0.70, 0.96, ridge);
	float glint = smoothstep(0.87, 0.98, vnoise(UV * vec2(44.0, 20.0) + vec2(t * 0.35, -t * 0.25)));

	vec3 col = base.rgb * vec3(0.92, 0.94, 0.98);
	vec3 light_caustic = mix(vec3(0.62, 0.90, 1.0), vec3(0.46, 0.68, 0.96), night_strength);
	col = mix(col, light_caustic, caustic * caustic_strength);
	col += vec3(0.78, 0.95, 1.0) * glint * (0.11 - night_strength * 0.04);
	col *= mix(vec3(1.0), vec3(0.62, 0.74, 0.96), night_strength);

	COLOR = vec4(clamp(col, 0.0, 1.0), base.a) * v_modulate;
}
