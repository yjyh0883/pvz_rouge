extends RefCounted
class_name BossHpBarThemes

## 首领血条主题皮肤目录与程序化装饰构建器（零 Autoload 静态引用）
## 为不同 Boss 提供鲜明的专属色阶、框体质感、阶段名称与边角装饰，避免全部套用同一模板。

const THEMES: Dictionary = {
	"spider_silk": {
		"plaque_bg": Color(0.11, 0.06, 0.16, 0.96), "plaque_border": Color(0.70, 0.56, 0.92, 0.98),
		"medallion_bg": Color(0.18, 0.08, 0.24, 0.99), "medallion_border": Color(0.84, 0.62, 1.00, 1.0), "medallion_radius": 40,
		"trough_bg": Color(0.05, 0.03, 0.08, 0.98), "trough_border": Color(0.56, 0.42, 0.78, 0.96),
		"title_color": Color(0.95, 0.86, 1.00, 1.0), "shield_color": Color(0.86, 0.62, 1.00, 0.96),
		"trail_color": Color(0.98, 0.72, 0.94, 0.84), "divider_color": Color(0.88, 0.76, 1.00, 0.88),
		"phase_fills": [Color("#9B4DFF"), Color("#D9389A"), Color("#FF2A6D")],
		"phase_badges": [Color("#C996FF"), Color("#FF7AD1"), Color("#FF6495")],
		"phase_labels": ["织网", "毒丝", "狂茧"],
	},
	"bone_marshal": {
		"plaque_bg": Color(0.07, 0.12, 0.15, 0.96), "plaque_border": Color(0.66, 0.88, 0.90, 0.98),
		"medallion_bg": Color(0.10, 0.18, 0.22, 0.99), "medallion_border": Color(0.76, 0.94, 0.96, 1.0), "medallion_radius": 40,
		"trough_bg": Color(0.03, 0.06, 0.08, 0.98), "trough_border": Color(0.46, 0.72, 0.78, 0.96),
		"title_color": Color(0.90, 0.98, 1.00, 1.0), "shield_color": Color(0.88, 0.96, 1.00, 0.98),
		"trail_color": Color(0.72, 0.96, 1.00, 0.82), "divider_color": Color(0.86, 0.96, 0.98, 0.88),
		"phase_fills": [Color("#26C8C8"), Color("#3B82F6"), Color("#7AF5FF")],
		"phase_badges": [Color("#6CEBE8"), Color("#82B4FF"), Color("#B8FBFF")],
		"phase_labels": ["列阵", "聚骨", "镇魂"],
	},
	"bone_lord": {
		"plaque_bg": Color(0.14, 0.10, 0.07, 0.96), "plaque_border": Color(0.84, 0.64, 0.30, 0.98),
		"medallion_bg": Color(0.20, 0.13, 0.08, 0.99), "medallion_border": Color(0.95, 0.76, 0.34, 1.0), "medallion_radius": 10,
		"trough_bg": Color(0.06, 0.04, 0.03, 0.98), "trough_border": Color(0.68, 0.50, 0.24, 0.96),
		"title_color": Color(1.00, 0.92, 0.68, 1.0), "shield_color": Color(0.98, 0.84, 0.44, 0.96),
		"trail_color": Color(1.00, 0.88, 0.54, 0.85), "divider_color": Color(1.00, 0.84, 0.42, 0.92),
		"phase_fills": [Color("#D99B26"), Color("#F06418"), Color("#E62020")],
		"phase_badges": [Color("#FFD166"), Color("#FF9955"), Color("#FF5E5E")],
		"phase_labels": ["蓄刃", "破阵", "绝斩"],
	},
	"red_eye_tyrant": {
		"plaque_bg": Color(0.12, 0.05, 0.05, 0.97), "plaque_border": Color(0.88, 0.26, 0.16, 0.98),
		"medallion_bg": Color(0.18, 0.06, 0.06, 0.99), "medallion_border": Color(1.00, 0.36, 0.20, 1.0), "medallion_radius": 14,
		"trough_bg": Color(0.05, 0.02, 0.02, 0.98), "trough_border": Color(0.66, 0.22, 0.14, 0.96),
		"title_color": Color(1.00, 0.86, 0.72, 1.0), "shield_color": Color(1.00, 0.62, 0.26, 0.96),
		"trail_color": Color(1.00, 0.76, 0.36, 0.88), "divider_color": Color(1.00, 0.56, 0.24, 0.92),
		"phase_fills": [Color("#C82820"), Color("#F2541B"), Color("#FF2818")],
		"phase_badges": [Color("#FF7A6B"), Color("#FF9E57"), Color("#FFD0B8")],
		"phase_labels": ["震怒", "狂锤", "焚天"],
	},
	"zomboss_mech": {
		"plaque_bg": Color(0.11, 0.12, 0.15, 0.97), "plaque_border": Color(0.64, 0.68, 0.76, 0.98),
		"medallion_bg": Color(0.16, 0.14, 0.22, 0.99), "medallion_border": Color(0.76, 0.52, 1.00, 1.0), "medallion_radius": 10,
		"trough_bg": Color(0.05, 0.05, 0.08, 0.98), "trough_border": Color(0.46, 0.50, 0.60, 0.98),
		"title_color": Color(0.92, 0.94, 1.00, 1.0), "shield_color": Color(0.68, 0.84, 1.00, 0.98),
		"trail_color": Color(0.92, 0.72, 1.00, 0.85), "divider_color": Color(0.98, 0.82, 0.24, 0.94),
		"phase_fills": [Color("#8C4BE8"), Color("#F58220"), Color("#FF2A2A")],
		"phase_badges": [Color("#C39BFF"), Color("#FFB15E"), Color("#FF6A6A")],
		"phase_labels": ["巡航", "过载", "熔毁"],
	},
	"frost_warden": {
		"plaque_bg": Color(0.06, 0.10, 0.17, 0.96), "plaque_border": Color(0.64, 0.86, 1.00, 0.98),
		"medallion_bg": Color(0.09, 0.15, 0.26, 0.99), "medallion_border": Color(0.72, 0.92, 1.00, 1.0), "medallion_radius": 14,
		"trough_bg": Color(0.03, 0.05, 0.10, 0.98), "trough_border": Color(0.42, 0.66, 0.88, 0.96),
		"title_color": Color(0.90, 0.96, 1.00, 1.0), "shield_color": Color(0.78, 0.95, 1.00, 0.98),
		"trail_color": Color(0.84, 0.94, 1.00, 0.85), "divider_color": Color(0.80, 0.95, 1.00, 0.92),
		"phase_fills": [Color("#38B6FF"), Color("#5C7CFF"), Color("#A855F7")],
		"phase_badges": [Color("#8ED6FF"), Color("#9CB2FF"), Color("#D8A6FF")],
		"phase_labels": ["凝霜", "凛寒", "极冻"],
	},
	"classic_iron": {
		"plaque_bg": Color(0.16, 0.11, 0.08, 0.96), "plaque_border": Color(0.76, 0.56, 0.24, 0.98),
		"medallion_bg": Color(0.22, 0.13, 0.09, 0.99), "medallion_border": Color(0.92, 0.72, 0.30, 1.0), "medallion_radius": 40,
		"trough_bg": Color(0.07, 0.04, 0.04, 0.98), "trough_border": Color(0.54, 0.42, 0.26, 0.98),
		"title_color": Color(1.00, 0.94, 0.72, 1.0), "shield_color": Color(0.56, 0.92, 1.00, 0.96),
		"trail_color": Color(1.00, 0.90, 0.56, 0.86), "divider_color": Color(1.00, 0.86, 0.44, 0.88),
		"phase_fills": [Color("#D48824"), Color("#EB5E1A"), Color("#E62222")],
		"phase_badges": [Color("#FCDA70"), Color("#FFAD38"), Color("#FF5C42")],
		"phase_labels": ["阶段", "激斗", "狂暴"],
	},
}


static func resolve_theme_id(boss: Node, cfg: Resource) -> String:
	var pid := str(cfg.get("profile_id")) if cfg != null else ""
	var crown := str(cfg.get("crown_style")) if cfg != null else ""
	var elem := str(cfg.get("element_mode")) if cfg != null else ""
	var zid := ""
	if boss != null and is_instance_valid(boss):
		var zd := boss.get("zombie_data") as Resource
		if zd != null:
			zid = str(zd.get("zombie_id"))
	if pid in ["spider_queen", "spider_queen_ending"] or crown == "silk_tiara" or zid == "pansidong_queen":
		return "spider_silk"
	if pid in ["baiguling_marshal", "baiguling_ending"] or crown == "bone_horn" or zid == "baiguling_banner":
		return "bone_marshal"
	if pid in ["baiguling_lord", "scorch_overlord"] or crown == "bone_lord" or zid == "baiguling_lord":
		return "bone_lord"
	if pid == "red_eye_tyrant" or crown == "tyrant" or zid == "red_eye_tyrant":
		return "red_eye_tyrant"
	if pid == "dr_zomboss" or crown == "zomboss_mech" or zid == "dr_zomboss":
		return "zomboss_mech"
	if pid.begins_with("frost_") or elem == "ice" or zid in ["frost_rime_guard", "frost_ice_roller"]:
		return "frost_warden"
	return "classic_iron"


static func resolve_theme_id_from_wave_mod(wave_mod: Dictionary) -> String:
	var bid := str(wave_mod.get("boss_id", wave_mod.get("early_boss_id", "")))
	var vid := str(wave_mod.get("boss_variant_id", ""))
	if "spider" in bid or "spider" in vid: return "spider_silk"
	if "baiguling_lord" in bid or "baiguling_lord" in vid or "scorch_overlord" in vid: return "bone_lord"
	if "baiguling_banner" in bid or "baiguling_marshal" in vid: return "bone_marshal"
	if "red_eye_tyrant" in bid or "red_eye_tyrant" in vid: return "red_eye_tyrant"
	if "dr_zomboss" in bid or "zomboss" in vid: return "zomboss_mech"
	if bid.begins_with("frost_") or "frost_" in vid: return "frost_warden"
	return "classic_iron"


static func get_theme(theme_id: String) -> Dictionary:
	return THEMES.get(theme_id, THEMES["classic_iron"]) as Dictionary


static func get_phase_fill_color(theme_id: String, phase: int) -> Color:
	var arr := get_theme(theme_id)["phase_fills"] as Array
	return arr[clampi(phase - 1, 0, arr.size() - 1)] as Color


static func get_phase_badge_color(theme_id: String, phase: int) -> Color:
	var arr := get_theme(theme_id)["phase_badges"] as Array
	return arr[clampi(phase - 1, 0, arr.size() - 1)] as Color


static func get_phase_label(theme_id: String, phase: int) -> String:
	var arr := get_theme(theme_id)["phase_labels"] as Array
	var p := clampi(phase, 1, arr.size())
	return "P%d %s" % [p, str(arr[p - 1])]


static func clear_children(host: Control) -> void:
	if host == null or not is_instance_valid(host): return
	for ch in host.get_children():
		host.remove_child(ch)
		ch.queue_free()


static func _add_line(host: Control, pts: Array, col: Color, width: float) -> void:
	var ln := Line2D.new(); ln.width = width; ln.default_color = col
	for p_v: Variant in pts: ln.add_point(p_v as Vector2)
	host.add_child(ln)


static func _add_poly(host: Control, pts: Array, col: Color) -> void:
	var poly := Polygon2D.new(); var arr := PackedVector2Array()
	for p_v: Variant in pts: arr.append(p_v as Vector2)
	poly.polygon = arr; poly.color = col; host.add_child(poly)


static func _add_rect(host: Control, pos: Vector2, sz: Vector2, col: Color) -> void:
	var r := ColorRect.new(); r.position = pos; r.size = sz; r.color = col
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE; host.add_child(r)


static func _add_stud(host: Control, pos: Vector2, sz: float, bg: Color, border: Color, rad: int = 4) -> void:
	var p := Panel.new(); p.position = pos; p.size = Vector2(sz, sz); p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new(); sb.bg_color = bg; sb.border_color = border
	sb.set_border_width_all(1); sb.set_corner_radius_all(rad)
	p.add_theme_stylebox_override("panel", sb); host.add_child(p)


static func build_theme_decorations(decor_host: Control, theme_id: String, panel_w: float, panel_h: float, track_left: float) -> void:
	clear_children(decor_host)
	if decor_host == null or not is_instance_valid(decor_host): return
	var inner := Panel.new(); inner.name = "InnerBevel"
	inner.position = Vector2(5.0, 4.0); inner.size = Vector2(panel_w - 10.0, panel_h - 10.0)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var isb := StyleBoxFlat.new(); isb.bg_color = Color(0, 0, 0, 0); isb.border_color = Color(1, 1, 1, 0.14)
	isb.set_border_width_all(1); isb.set_corner_radius_all(9)
	inner.add_theme_stylebox_override("panel", isb); decor_host.add_child(inner)
	match theme_id:
		"spider_silk":
			var silk := Color(0.86, 0.72, 1.0, 0.44)
			_add_line(decor_host, [Vector2(panel_w - 42.0, 4.0), Vector2(panel_w - 4.0, 28.0)], silk, 1.4)
			_add_line(decor_host, [Vector2(panel_w - 26.0, 4.0), Vector2(panel_w - 4.0, 18.0)], silk, 1.2)
			_add_line(decor_host, [Vector2(panel_w - 4.0, panel_h - 28.0), Vector2(panel_w - 36.0, panel_h - 4.0)], silk, 1.3)
			_add_line(decor_host, [Vector2(track_left - 8.0, 4.0), Vector2(track_left + 28.0, 4.0), Vector2(track_left + 4.0, 20.0)], silk, 1.2)
			_add_rect(decor_host, Vector2(track_left - 4.0, 3.0), Vector2(panel_w - track_left - 12.0, 2.0), Color(0.86, 0.68, 1.0, 0.36))
		"bone_marshal":
			var bone := Color(0.86, 0.94, 0.96, 0.85); var cyan := Color(0.28, 0.92, 0.96, 0.72)
			for i: int in range(3):
				var bx := track_left + 32.0 + float(i) * 44.0
				_add_stud(decor_host, Vector2(bx, 3.0), 5.0, bone, Color(0.14, 0.24, 0.28), 2)
				_add_stud(decor_host, Vector2(bx, panel_h - 9.0), 5.0, bone, Color(0.14, 0.24, 0.28), 2)
			_add_rect(decor_host, Vector2(panel_w - 9.0, 10.0), Vector2(4.0, panel_h - 20.0), cyan)
			_add_rect(decor_host, Vector2(track_left - 10.0, 10.0), Vector2(3.0, panel_h - 20.0), cyan)
		"bone_lord":
			_add_poly(decor_host, [Vector2(panel_w - 14.0, 3.0), Vector2(panel_w - 1.0, panel_h * 0.5), Vector2(panel_w - 14.0, panel_h - 3.0), Vector2(panel_w - 8.0, panel_h * 0.5)], Color(0.95, 0.76, 0.34, 0.90))
			_add_rect(decor_host, Vector2(track_left - 4.0, 3.0), Vector2(panel_w - track_left - 14.0, 2.0), Color(1.0, 0.86, 0.44, 0.44))
			_add_rect(decor_host, Vector2(track_left - 4.0, 7.0), Vector2(panel_w - track_left - 28.0, 1.0), Color(1.0, 0.78, 0.30, 0.28))
		"red_eye_tyrant":
			var lava := Color(1.0, 0.42, 0.16, 0.82)
			_add_line(decor_host, [Vector2(panel_w - 40.0, 4.0), Vector2(panel_w - 26.0, 14.0), Vector2(panel_w - 16.0, 8.0), Vector2(panel_w - 6.0, 22.0)], lava, 1.8)
			_add_line(decor_host, [Vector2(panel_w - 34.0, panel_h - 4.0), Vector2(panel_w - 20.0, panel_h - 14.0), Vector2(panel_w - 6.0, panel_h - 10.0)], lava, 1.6)
			_add_rect(decor_host, Vector2(track_left, panel_h - 5.0), Vector2(panel_w - track_left - 18.0, 2.0), Color(1.0, 0.34, 0.12, 0.58))
			for pt: Vector2 in [Vector2(panel_w - 13.0, 7.0), Vector2(panel_w - 13.0, panel_h - 15.0)]:
				_add_stud(decor_host, pt, 7.0, Color(0.56, 0.20, 0.14, 0.98), Color(1.0, 0.48, 0.22, 0.9), 2)
		"zomboss_mech":
			var ex := panel_w - 15.0
			_add_rect(decor_host, Vector2(ex, 8.0), Vector2(9.0, panel_h - 16.0), Color(0.08, 0.08, 0.10, 0.92))
			for i: int in range(3):
				var sy := 10.0 + float(i) * 16.0
				_add_poly(decor_host, [Vector2(ex, sy + 6.0), Vector2(ex + 9.0, sy), Vector2(ex + 9.0, sy + 7.0), Vector2(ex, sy + 13.0)], Color(0.96, 0.80, 0.18, 0.88))
			for pt: Vector2 in [Vector2(track_left - 9.0, 7.0), Vector2(track_left - 9.0, panel_h - 14.0)]:
				_add_stud(decor_host, pt, 6.0, Color(0.72, 0.76, 0.84, 0.95), Color(0.20, 0.22, 0.28, 0.95), 2)
			_add_rect(decor_host, Vector2(track_left - 4.0, 3.0), Vector2(panel_w - track_left - 18.0, 2.0), Color(0.74, 0.48, 1.0, 0.56))
		"frost_warden":
			_add_poly(decor_host, [Vector2(panel_w - 22.0, 3.0), Vector2(panel_w - 3.0, 3.0), Vector2(panel_w - 3.0, 22.0)], Color(0.78, 0.94, 1.0, 0.76))
			_add_poly(decor_host, [Vector2(panel_w - 18.0, panel_h - 3.0), Vector2(panel_w - 3.0, panel_h - 3.0), Vector2(panel_w - 3.0, panel_h - 18.0)], Color(0.56, 0.84, 1.0, 0.65))
			_add_rect(decor_host, Vector2(track_left - 4.0, 3.0), Vector2(panel_w - track_left - 24.0, 2.0), Color(0.86, 0.96, 1.0, 0.52))
		_:
			for pt: Vector2 in [Vector2(panel_w - 14.0, 8.0), Vector2(panel_w - 14.0, panel_h - 16.0), Vector2(track_left - 8.0, 8.0), Vector2(track_left - 8.0, panel_h - 16.0)]:
				_add_stud(decor_host, pt, 7.0, Color(0.82, 0.62, 0.26, 0.96), Color(0.24, 0.14, 0.05, 0.95), 4)
			_add_rect(decor_host, Vector2(track_left - 4.0, 3.0), Vector2(panel_w - track_left - 16.0, 2.0), Color(1.0, 0.90, 0.60, 0.34))
