shader_type canvas_item;

// 世界坐标水平软裁切着色器：同时支持墓碑出土、水面潜泳半身隐藏与垂吊裁切，并完整保留受击/冰冻 modulate

uniform float cutoff_y = 99999.0;
uniform bool clip_above = false;
uniform bool use_world_coordinates = true;
uniform float fade_width : hint_range(0.0, 32.0, 0.1) = 4.0;
uniform vec4 water_tint : source_color = vec4(0.32, 0.70, 0.96, 1.0);
uniform float water_rim_width : hint_range(0.0, 18.0, 0.5) = 0.0;

varying float world_y;

void vertex() {
	world_y = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).y;
}

void fragment() {
	float py = use_world_coordinates ? world_y : VERTEX.y;
	float vis_dist = clip_above ? (py - cutoff_y) : (cutoff_y - py);
	float mask_a = (fade_width > 0.0) ? smoothstep(0.0, fade_width, vis_dist) : step(0.0, vis_dist);
	if (water_rim_width > 0.0 && vis_dist >= 0.0 && vis_dist <= water_rim_width) {
		float rim_t = 1.0 - (vis_dist / water_rim_width);
		COLOR.rgb = mix(COLOR.rgb, water_tint.rgb, rim_t * 0.42);
	}
	COLOR.a *= mask_a;
}
