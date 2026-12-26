shader_type canvas_item;

// PvZ2 五阶红脸憋气发力着色器：仅对头部椭圆区域做番茄红涨红 + 鼓腮膨胀 + 高频高压震颤
// 保留底部叶片、茎秆、黑墨描边、白色眼神高光与外层 v_modulate（兼容 TintCompositor）

varying vec4 v_modulate;

uniform float flush_amount : hint_range(0.0, 1.0) = 0.0;
uniform float puff_amount : hint_range(0.0, 1.0) = 0.0;
uniform float shake_amp : hint_range(0.0, 0.05) = 0.0;
uniform vec2 face_center = vec2(0.54, 0.41);
uniform vec2 face_radii = vec2(0.36, 0.22);
uniform float pivot_y = 0.64;
uniform vec3 flush_dark : source_color = vec3(0.56, 0.05, 0.03);
uniform vec3 flush_mid : source_color = vec3(0.95, 0.19, 0.11);
uniform vec3 flush_hi : source_color = vec3(1.00, 0.66, 0.50);

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	float bend = smoothstep(pivot_y, pivot_y - 0.35, UV.y);
	vec2 uv = UV;
	uv.x += sin(TIME * 64.0) * shake_amp * bend;

	vec2 ed = (uv - face_center) / max(face_radii, vec2(0.05));
	float e2 = dot(ed, ed);
	float puff_w = exp(-e2 * 1.15);
	uv -= (uv - face_center) * (puff_amount * 0.16 * puff_w);

	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		COLOR = vec4(0.0);
	} else {
		vec4 tex = texture(TEXTURE, uv);
		vec2 ed2 = (uv - face_center) / max(face_radii, vec2(0.05));
		float face_mask = 1.0 - smoothstep(0.76, 1.12, length(ed2));

		float luma = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
		float not_outline = smoothstep(0.14, 0.26, luma);
		float white_glint = smoothstep(0.84, 0.94, min(tex.r, min(tex.g, tex.b)));

		vec3 flush_rgb = luma < 0.55
			? mix(flush_dark, flush_mid, smoothstep(0.16, 0.55, luma))
			: mix(flush_mid, flush_hi, smoothstep(0.55, 0.92, luma));

		float blend_w = flush_amount * face_mask * not_outline * (1.0 - white_glint * 0.88);
		vec3 final_rgb = mix(tex.rgb, flush_rgb, blend_w) * v_modulate.rgb;
		COLOR = vec4(final_rgb, tex.a * v_modulate.a);
	}
}
