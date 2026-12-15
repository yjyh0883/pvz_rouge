shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float time_sec = 0.0;

void fragment() {
	vec4 src = texture(screen_tex, SCREEN_UV);
	float lum = dot(src.rgb, vec3(0.299, 0.587, 0.114));

	// 色彩抽离 + 清冷钢青时停滤镜（保持清晰可读性）
	vec3 desat = mix(src.rgb, vec3(lum), 0.42 * intensity);
	vec3 cool_tint = mix(desat, desat * vec3(0.76, 0.94, 1.15) + vec3(0.02, 0.07, 0.13), 0.55 * intensity);

	// 柔和冷青蓝呼吸暗角（中心 72% 完全透亮，仅边缘轻度收暗）
	vec2 centered = (SCREEN_UV - vec2(0.5)) * vec2(1.0, 0.84);
	float dist = length(centered);
	float vig = smoothstep(0.36, 0.72, dist);
	float breath = 0.90 + 0.10 * sin(time_sec * 3.0);
	vec3 vig_col = vec3(0.10, 0.42, 0.74);
	vec3 out_rgb = mix(cool_tint, vig_col, vig * 0.34 * intensity * breath);

	// 外圈极淡缓慢旋转细线刻度水印
	vec2 px = (SCREEN_UV - vec2(0.5)) * vec2(1280.0, 720.0);
	float r = length(px);
	float ang = atan(px.y, px.x) + time_sec * 0.14;
	float ring1 = smoothstep(3.0, 0.6, abs(r - 322.0));
	float tick = smoothstep(0.92, 0.99, cos(ang * 24.0)) * smoothstep(14.0, 2.0, abs(r - 314.0));
	float mark = clamp(ring1 * 0.45 + tick * 0.75, 0.0, 1.0);
	out_rgb = mix(out_rgb, vec3(0.62, 0.92, 1.0), mark * 0.10 * intensity);

	COLOR = vec4(clamp(out_rgb, 0.0, 1.0), clamp(intensity, 0.0, 1.0));
}
