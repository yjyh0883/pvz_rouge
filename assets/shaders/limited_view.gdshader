shader_type canvas_item;

// 移植自 LawnLimitedView.slang：无开方距离平方柔边视野并集遮罩（支持最多 24 盏植物/阳光光源 + 鼠标光圈）
uniform vec2 rect_origin = vec2(0.0, 0.0);
uniform vec2 canvas_size = vec2(1280.0, 720.0);
uniform float darkness : hint_range(0.0, 0.95) = 0.0;
uniform float flash_alpha : hint_range(0.0, 1.0) = 0.0;
uniform vec4 cursor_light = vec4(640.0, 360.0, 784.0, 0.0000473);
uniform int light_count = 0;
uniform vec4 light_params[24];
uniform vec3 night_tint : source_color = vec3(0.02, 0.03, 0.08);
uniform vec3 warm_rim_color : source_color = vec3(1.0, 0.78, 0.42);

float visibility_for_light(vec2 position, vec4 light) {
	vec2 offset = position - light.xy;
	float t = clamp((dot(offset, offset) - light.z) * light.w, 0.0, 1.0);
	return 1.0 - t * t * (3.0 - 2.0 * t);
}

void fragment() {
	vec2 position = rect_origin + UV * canvas_size;
	float vis = visibility_for_light(position, cursor_light) * 0.92;
	for (int i = 0; i < 24; i++) {
		if (i >= light_count) {
			break;
		}
		vis = max(vis, visibility_for_light(position, light_params[i]) * 0.88);
	}
	float effective_dark = darkness * (1.0 - vis) * (1.0 - flash_alpha);
	float rim = vis * (1.0 - vis) * 4.0 * darkness * (1.0 - flash_alpha);
	vec3 base_col = mix(night_tint, vec3(0.75, 0.88, 1.0), flash_alpha * 0.65);
	vec3 out_col = mix(base_col, warm_rim_color, clamp(rim * 0.28, 0.0, 0.32));
	COLOR = vec4(out_col, clamp(effective_dark + flash_alpha * 0.42, 0.0, 0.92));
}
