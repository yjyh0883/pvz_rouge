shader_type canvas_item;
render_mode blend_add, unshaded;

// 移植自 LawnFlame.slang 的三火舌程序化火焰着色器（零贴图依赖）
uniform float intensity : hint_range(0.0, 2.0) = 1.0;
uniform float time_offset = 0.0;
uniform float emit_elapsed = 1.0;
uniform float remain_sec = 1.0;
uniform bool vertical_mode = false;
uniform bool flip_x = false;
uniform vec3 color_outer : source_color = vec3(1.0, 0.24, 0.015);
uniform vec3 color_inner : source_color = vec3(1.0, 0.77, 0.055);
uniform vec3 color_hot : source_color = vec3(1.0, 0.97, 0.50);

float hash21(vec2 p) {
	vec3 q = fract(vec3(p.x, p.y, p.x) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

vec3 flame_tongue(vec2 p, float phase, float t_now) {
	const float lifetime = 0.22;
	float cycle = t_now / lifetime + phase;
	float age = fract(cycle);
	float seed = hash21(vec2(floor(cycle), phase * 17.0));
	float lived = age * lifetime;
	float emitted = step(lived, emit_elapsed);
	emitted *= smoothstep(0.035, 0.065, remain_sec + lived);
	float fade = (1.0 - smoothstep(0.70, 1.0, age)) * emitted;

	vec2 center = vec2(
		0.025 + age * 0.88,
		-age * age * 0.36 + sin(age * 8.0 + seed * 6.28318) * age * 0.24
	);
	vec2 radius = vec2(0.10 + age * 0.10, 0.075 + age * 0.48);
	radius *= 1.0 - smoothstep(0.60, 1.0, age) * 0.72;
	vec2 q = (p - center) / radius;
	q.y += q.x * (0.15 + age * 0.35);
	q.y += sin(q.x * 4.0 + age * 9.0 + seed * 6.28318) * age * 0.45;
	q.y *= 1.0 + max(q.x, 0.0) * 0.8;

	float dist = length(q);
	dist += sin(q.x * 8.0 + seed * 6.28318) * age * 0.24;
	dist += sin(q.y * 7.0 - age * 9.0) * age * 0.14;

	float outer = (1.0 - smoothstep(0.88, 1.06, dist)) * fade;
	float inner = (1.0 - smoothstep(0.56, 0.74, dist)) * fade * (1.0 - smoothstep(0.45, 0.90, age));
	float hot = (1.0 - smoothstep(0.18, 0.34, dist)) * fade * (1.0 - smoothstep(0.12, 0.40, age));
	return vec3(outer, inner, hot);
}

void fragment() {
	float t_now = TIME + time_offset;
	float u_x = flip_x ? (1.0 - UV.x) : UV.x;
	vec2 p = vertical_mode
		? vec2(1.0 - UV.y, (UV.x - 0.5) * 2.0)
		: vec2(u_x, UV.y * 2.0 - 1.0);

	vec3 fire = vec3(0.0);
	for (int i = 0; i < 3; i++) {
		fire = max(fire, flame_tongue(p, float(i) / 3.0, t_now));
	}

	float nozzle_w = 0.055 + p.x * 0.45;
	float nozzle = 1.0 - p.x / 0.18 - abs(p.y + sin(t_now * 32.0) * p.x * 0.10) / nozzle_w;
	float emission = smoothstep(0.0, 0.025, emit_elapsed) * smoothstep(0.025, 0.065, remain_sec);
	fire = max(fire, smoothstep(vec3(0.0, 0.25, 0.62), vec3(0.16, 0.42, 0.80), vec3(nozzle)) * emission);

	float alpha = fire.x * smoothstep(0.0, 0.018, p.x);
	alpha *= (1.0 - smoothstep(0.92, 1.0, p.x)) * (1.0 - smoothstep(0.86, 1.0, abs(p.y)));
	alpha = clamp(alpha * clamp(intensity, 0.0, 2.0), 0.0, 1.0);

	vec3 col = mix(color_outer, color_inner, fire.y);
	col = mix(col, color_hot, fire.z);
	COLOR = vec4(col * alpha, alpha) * COLOR;
}
