shader_type canvas_item;

varying vec4 v_modulate;

uniform sampler2D hole_mask : filter_linear, repeat_disable;

void vertex() {
	v_modulate = COLOR;
}

float sample_h(vec2 uv) {
	return texture(hole_mask, clamp(uv, vec2(0.0), vec2(1.0))).r;
}

void fragment() {
	vec2 px = vec2(1.0 / 800.0, 1.0 / 342.0);
	float h0 = sample_h(UV);
	vec4 ice = texture(TEXTURE, UV);

	// 65° 斜俯视三阶北侧冰壁 + 深藏蓝水面落影 + 深湖蓝内描边（无北顶黑线，立体感鲜明）
	float cliff_h = 14.0;
	float h_up_lip = sample_h(UV - vec2(0.0, px.y * 2.8));
	float h_up_cliff = sample_h(UV - vec2(0.0, px.y * cliff_h));
	float h_up_sh = sample_h(UV - vec2(0.0, px.y * (cliff_h + 10.5)));
	float h_up_ink = sample_h(UV - vec2(0.0, px.y * 1.4));
	float h_dn_ink = sample_h(UV + vec2(0.0, px.y * 1.8));
	float h_l_bev = sample_h(UV - vec2(px.x * 4.5, 0.0));
	float h_r_bev = sample_h(UV + vec2(px.x * 4.5, 0.0));
	float h_l_ink = sample_h(UV - vec2(px.x * 1.8, 0.0));
	float h_r_ink = sample_h(UV + vec2(px.x * 1.8, 0.0));

	if (h0 > 0.50) {
		// A. 65° 北侧厚冰崖垂直立面（顶边亮白冰唇 -> 分面冰蓝中段 -> 深湖蓝水际底线）
		if (h_up_cliff < 0.50) {
			float depth = 0.0;
			for (int k = 1; k <= 14; k++) {
				if (sample_h(UV - vec2(0.0, px.y * float(k))) < 0.50) {
					depth = float(k) / cliff_h;
					break;
				}
			}
			float facet = smoothstep(0.32, 0.68, sin(UV.x * 125.0 + sin(UV.x * 34.0) * 1.6) * 0.5 + 0.5);
			vec3 c_top = vec3(0.925, 0.988, 1.000); // #ECFCFF 亮白冰唇（无黑线遮断）
			vec3 c_mid = mix(vec3(0.231, 0.580, 0.784), vec3(0.322, 0.663, 0.859), facet); // #3B94C8 <-> #52A9DB
			vec3 c_low = vec3(0.133, 0.416, 0.608); // #226A9B
			vec3 c_wl = vec3(0.075, 0.282, 0.439);  // #134870 水际深湖蓝线
			vec3 col;
			if (depth < 0.18) {
				col = c_top;
			} else if (depth < 0.84) {
				float mt = (depth - 0.18) / 0.66;
				col = mix(c_mid, c_low, mt);
			} else {
				col = c_wl;
			}
			COLOR = vec4(col, 1.0) * v_modulate;
		}
		// B. 左右侧窄斜向冰壁倒角（深湖蓝内描边替代黑线）
		else if (h_l_bev < 0.50 || h_r_bev < 0.50) {
			float side_edge = (h_l_ink < 0.50 || h_r_ink < 0.50) ? 1.0 : 0.0;
			float bevel_t = clamp(min(h_l_bev, h_r_bev) * 2.0, 0.0, 1.0);
			vec3 b_col = mix(vec3(0.56, 0.88, 0.98), vec3(0.22, 0.55, 0.78), bevel_t);
			b_col = mix(b_col, vec3(0.094, 0.353, 0.533), side_edge * 0.82); // #185A88
			COLOR = vec4(b_col, 1.0) * v_modulate;
		}
		// C. 破洞水面区：紧贴北崖下方强深藏蓝落影，其余完全透明露出深钴蓝活水
		else if (h_up_sh < 0.50) {
			float sh_f = clamp(1.0 - smoothstep(0.05, 0.60, h_up_sh), 0.0, 1.0);
			COLOR = vec4(0.039, 0.165, 0.290, 0.56 * sh_f) * v_modulate; // #0A2A4A
		} else {
			COLOR = vec4(0.0, 0.0, 0.0, 0.0);
		}
	} else {
		// D. 完整冰面靠近破洞的南侧亮白薄冰唇与深湖蓝水岸轮廓（去黑线、无方框）
		if (h_up_ink > 0.50) {
			COLOR = vec4(0.094, 0.353, 0.533, 1.0) * v_modulate; // #185A88
		} else if (h_up_lip > 0.50) {
			COLOR = vec4(mix(ice.rgb, vec3(0.949, 0.996, 1.000), 0.86), 1.0) * v_modulate; // #F2FEFF
		} else if (h_dn_ink > 0.50) {
			COLOR = vec4(0.925, 0.988, 1.000, 1.0) * v_modulate; // 南向观察北崖顶唇亮白高光
		} else if (h_l_ink > 0.50 || h_r_ink > 0.50) {
			COLOR = vec4(0.094, 0.353, 0.533, 1.0) * v_modulate;
		} else {
			COLOR = ice * v_modulate;
		}
	}
}
