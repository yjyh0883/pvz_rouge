shader_type canvas_item;

varying vec4 v_modulate;

uniform float ripple_speed : hint_range(0.0, 2.0) = 0.28;
uniform float shimmer_strength : hint_range(0.0, 0.35) = 0.085;
uniform vec2 flow_dir = vec2(0.45, 0.14);
uniform float night_moon_strength : hint_range(0.0, 0.5) = 0.0;
uniform float overlay_mode : hint_range(0.0, 1.0) = 0.0;
uniform float row_band_strength : hint_range(0.0, 0.2) = 0.0;
uniform float edge_shadow_strength : hint_range(0.0, 0.4) = 0.12;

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
	vec4 tex = texture(TEXTURE, UV);
	float t = TIME * ripple_speed;
	vec2 uv_a = UV * vec2(7.0, 4.5) + flow_dir * t;
	vec2 uv_b = UV * vec2(11.0, 6.5) + vec2(-flow_dir.x * 0.72, flow_dir.y * 1.4 + 0.16) * t;
	float wave_a = vnoise(uv_a);
	float wave_b = vnoise(uv_b);
	float caustic = smoothstep(0.56, 0.94, wave_a * 0.55 + wave_b * 0.45);
	float moon_band = smoothstep(0.62, 0.92, vnoise(UV * vec2(5.5, 9.5) + vec2(t * 0.22, -t * 0.12)));

	if (overlay_mode > 0.5) {
		float alpha = clamp(tex.a * (0.14 + caustic * 0.24 + moon_band * night_moon_strength * 0.45), 0.0, 0.42);
		float row_f = fract(UV.y * 5.0);
		float row_alt = mod(floor(UV.y * 5.0), 2.0) * 2.0 - 1.0;
		float band = row_alt * row_band_strength;
		float sheen_fade = smoothstep(0.0, 0.08, row_f) * smoothstep(1.0, 0.92, row_f);
		vec3 base_col = mix(vec3(0.52, 0.89, 0.91), vec3(0.76, 0.86, 1.0), clamp(night_moon_strength * 2.5, 0.0, 1.0));
		vec3 ocol = clamp(base_col * (0.72 + caustic * 0.36 * sheen_fade) + vec3(band), 0.0, 1.0);
		COLOR = vec4(ocol, alpha) * v_modulate;
	} else {
		// 仅在蓝绿占比高的水面像素上叠加波光与岸影，确保石沿与金属槽壁稳固不动
		float water_mask = smoothstep(0.05, 0.20, tex.b - tex.r);
		float v_edge = min(UV.y, 1.0 - UV.y);
		float edge_shadow = (1.0 - smoothstep(0.0, 0.16, v_edge)) * edge_shadow_strength * water_mask;
		vec3 sheen = vec3(0.36, 0.72, 0.86) * caustic * shimmer_strength * water_mask;
		vec3 moon = vec3(0.58, 0.74, 0.96) * moon_band * night_moon_strength * water_mask;
		vec3 col = clamp(tex.rgb * (1.0 - edge_shadow) + sheen + moon, 0.0, 1.0);
		COLOR = vec4(col, tex.a) * v_modulate;
	}
}
