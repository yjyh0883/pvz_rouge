shader_type canvas_item;

uniform float tile_alpha : hint_range(0.0, 1.0) = 0.85;
uniform float edge_feather : hint_range(0.0, 0.25) = 0.10;
uniform float contrast_mult : hint_range(0.5, 1.3) = 0.85;
uniform float sat_mult : hint_range(0.5, 1.3) = 0.86;
uniform float luma_mult : hint_range(0.5, 1.3) = 0.90;
uniform float lawn_mix : hint_range(0.0, 0.35) = 0.11;
uniform float pulse_val : hint_range(0.0, 1.0) = 0.0;
uniform float emissive_boost : hint_range(0.0, 0.4) = 0.08;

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

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float a = tex.a;
	if (a <= 0.01) {
		COLOR = vec4(0.0);
	} else {
		// 柔和草缘羽化，打破矩形硬框
		float edge_d = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
		float n = vnoise(UV * 18.0) * 0.045;
		float feather = smoothstep(0.01, max(0.02, edge_feather) + n, edge_d + n * 0.35);

		// 压低对比与饱和，微调亮度并混入少量草坪暖绿统一环境光
		vec3 col = tex.rgb;
		float lum = dot(col, vec3(0.299, 0.587, 0.114));
		col = mix(vec3(lum), col, sat_mult);
		col = (col - vec3(0.5)) * contrast_mult + vec3(0.5);
		col *= luma_mult;
		col = mix(col, vec3(0.24, 0.56, 0.16), lawn_mix);

		// 仅高亮发光区（晶体/岩浆/太阳符文）温和呼吸提亮
		float max_c = max(tex.r, max(tex.g, tex.b));
		float glow_mask = smoothstep(0.60, 0.90, max_c);
		col += tex.rgb * glow_mask * emissive_boost * pulse_val;

		COLOR = vec4(clamp(col, 0.0, 1.0), a * tile_alpha * feather);
	}
}
