shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec4 vignette_color : source_color = vec4(0.68, 0.06, 0.08, 1.0);
uniform float flash_strength : hint_range(0.0, 0.45) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 0.96, 0.86, 1.0);
uniform float aberration_px : hint_range(0.0, 10.0) = 0.0;
uniform vec2 focus_uv = vec2(0.5, 0.5);
uniform float speedline_strength : hint_range(0.0, 1.0) = 0.0;
uniform float time_sec = 0.0;

void fragment() {
	float eff_flash = clamp(flash_strength, 0.0, 0.42);
	float eff_vig = clamp(vignette_strength, 0.0, 1.0);
	float eff_line = clamp(speedline_strength, 0.0, 1.0);
	if (eff_vig <= 0.002 && eff_flash <= 0.002 && aberration_px <= 0.01 && eff_line <= 0.002) {
		COLOR = vec4(0.0);
	} else {
		vec2 delta = SCREEN_UV - focus_uv;
		float focus_dist = length(delta);
		vec3 col;
		if (aberration_px > 0.01) {
			vec2 dir = focus_dist > 0.001 ? (delta / focus_dist) : vec2(1.0, 0.0);
			float edge_mask = smoothstep(0.12, 0.65, focus_dist);
			vec2 off = dir * (aberration_px * edge_mask) * SCREEN_PIXEL_SIZE;
			col.r = texture(screen_tex, clamp(SCREEN_UV + off, vec2(0.0), vec2(1.0))).r;
			col.g = texture(screen_tex, SCREEN_UV).g;
			col.b = texture(screen_tex, clamp(SCREEN_UV - off, vec2(0.0), vec2(1.0))).b;
		} else {
			col = texture(screen_tex, SCREEN_UV).rgb;
		}

		// 压迫暗角：中心 ~70% 透亮，外缘呼吸压暗并染主题/危险色
		vec2 centered = (SCREEN_UV - vec2(0.5)) * vec2(1.0, 0.86);
		float dist = length(centered);
		float vig = smoothstep(0.36, 0.78, dist);
		float breath = 0.90 + 0.10 * sin(time_sec * 5.2);
		float vig_mix = clamp(vig * eff_vig * breath, 0.0, 0.78);
		col = mix(col, vignette_color.rgb * 0.55, vig_mix * 0.72);
		col = mix(col, col * 0.38, vig_mix * 0.45);

		// 卡通漫画集中线：仅出现在外围 dist > 0.36，绝不遮挡中心战局
		if (eff_line > 0.002 && dist > 0.34) {
			float ang = atan(centered.y, centered.x);
			float ray1 = smoothstep(0.76, 0.96, cos(ang * 22.0 + floor(time_sec * 18.0) * 1.7));
			float ray2 = smoothstep(0.84, 0.98, cos(ang * 14.0 - 0.8));
			float outer = smoothstep(0.36, 0.64, dist);
			float lines = clamp((ray1 * 0.75 + ray2 * 0.55) * outer * eff_line, 0.0, 0.85);
			col = mix(col, vec3(1.0, 0.95, 0.84), lines * 0.65);
		}

		// 柔和短闪光（峰值硬锁 <= 0.42）
		if (eff_flash > 0.002) {
			col = mix(col, flash_color.rgb, eff_flash);
		}
		COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
	}
}
