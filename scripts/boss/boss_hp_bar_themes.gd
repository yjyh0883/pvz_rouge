extends RefCounted
class_name BossHpBarThemes

## 首领细血槽复古低眩光主题目录与轻量铁木包边装饰（零 Autoload 静态引用）
## 采用 PvZ1 僵王博士风格：深炭灰铁槽 (#23262E) + 低纯度暗绯/暗紫晶色阶，避免高饱和霓虹抢焦。

const TROUGH_BG := Color("#23262E")
const TROUGH_BORDER := Color("#4A4640")
const TRAIL_CREAM := Color(0.95, 0.91, 0.78, 0.80)

const THEMES: Dictionary = {
	"spider_silk": {
		"plaque_bg": Color(0.0, 0.0, 0.0, 0.0), "plaque_border": Color(0.46, 0.36, 0.54, 0.95),
		"medallion_bg": Color(0.16, 0.11, 0.20, 0.98), "medallion_border": Color(0.68, 0.56, 0.78, 1.0), "medallion_radius": 20,
		"trough_bg": TROUGH_BG, "trough_border": Color(0.38, 0.32, 0.44, 0.98),
		"title_color": Color(0.94, 0.90, 0.96, 1.0), "shield_color": Color(0.76, 0.64, 0.88, 0.94),
		"trail_color": TRAIL_CREAM, "divider_color": Color(0.86, 0.80, 0.90, 0.78),
		"phase_fills": [Color("#6B4682"), Color("#8A4570"), Color("#9E3B56")],
		"phase_badges": [Color("#D6C2E6"), Color("#E6B8D0"), Color("#F0B4C2")],
		"phase_labels": ["织网", "毒丝", "狂茧"],
	},
	"bone_marshal": {
		"plaque_bg": Color(0.0, 0.0, 0.0, 0.0), "plaque_border": Color(0.40, 0.54, 0.56, 0.95),
		"medallion_bg": Color(0.11, 0.16, 0.18, 0.98), "medallion_border": Color(0.60, 0.74, 0.76, 1.0), "medallion_radius": 20,
		"trough_bg": TROUGH_BG, "trough_border": Color(0.32, 0.42, 0.46, 0.98),
		"title_color": Color(0.90, 0.95, 0.96, 1.0), "shield_color": Color(0.72, 0.86, 0.90, 0.95),
		"trail_color": TRAIL_CREAM, "divider_color": Color(0.82, 0.90, 0.92, 0.78),
		"phase_fills": [Color("#3E7E82"), Color("#3A5F8A"), Color("#5498A3")],
		"phase_badges": [Color("#B8DCDE"), Color("#B8CCE8"), Color("#CAEBF0")],
		"phase_labels": ["列阵", "聚骨", "镇魂"],
	},
	"bone_lord": {
		"plaque_bg": Color(0.0, 0.0, 0.0, 0.0), "plaque_border": Color(0.56, 0.44, 0.28, 0.95),
		"medallion_bg": Color(0.18, 0.13, 0.09, 0.98), "medallion_border": Color(0.78, 0.64, 0.36, 1.0), "medallion_radius": 20,
		"trough_bg": TROUGH_BG, "trough_border": Color(0.44, 0.36, 0.24, 0.98),
		"title_color": Color(0.96, 0.90, 0.74, 1.0), "shield_color": Color(0.88, 0.76, 0.48, 0.95),
		"trail_color": TRAIL_CREAM, "divider_color": Color(0.92, 0.82, 0.56, 0.82),
		"phase_fills": [Color("#9E7232"), Color("#A8562E"), Color("#993434")],
		"phase_badges": [Color("#E8CE9C"), Color("#EABEA4"), Color("#E8B0AC")],
		"phase_labels": ["蓄刃", "破阵", "绝斩"],
	},
	"red_eye_tyrant": {
		"plaque_bg": Color(0.0, 0.0, 0.0, 0.0), "plaque_border": Color(0.58, 0.28, 0.24, 0.95),
		"medallion_bg": Color(0.18, 0.09, 0.09, 0.98), "medallion_border": Color(0.80, 0.42, 0.34, 1.0), "medallion_radius": 20,
		"trough_bg": TROUGH_BG, "trough_border": Color(0.44, 0.24, 0.22, 0.98),
		"title_color": Color(0.96, 0.88, 0.80, 1.0), "shield_color": Color(0.90, 0.64, 0.38, 0.95),
		"trail_color": TRAIL_CREAM, "divider_color": Color(0.92, 0.74, 0.52, 0.82),
		"phase_fills": [Color("#B53830"), Color("#B8532A"), Color("#8F2222")],
		"phase_badges": [Color("#EEB8B2"), Color("#F0C2A8"), Color("#E6AAAA")],
		"phase_labels": ["震怒", "狂锤", "焚天"],
	},
	"zomboss_mech": {
		"plaque_bg": Color(0.0, 0.0, 0.0, 0.0), "plaque_border": Color(0.46, 0.48, 0.54, 0.95),
		"medallion_bg": Color(0.16, 0.16, 0.20, 0.98), "medallion_border": Color(0.68, 0.62, 0.76, 1.0), "medallion_radius": 20,
		"trough_bg": TROUGH_BG, "trough_border": Color(0.38, 0.40, 0.46, 0.98),
		"title_color": Color(0.92, 0.93, 0.96, 1.0), "shield_color": Color(0.66, 0.78, 0.90, 0.95),
		"trail_color": TRAIL_CREAM, "divider_color": Color(0.88, 0.80, 0.46, 0.84),
		"phase_fills": [Color("#5D4B82"), Color("#9A6230"), Color("#A63232")],
		"phase_badges": [Color("#CDC2E0"), Color("#E6C6A4"), Color("#E8B0B0")],
		"phase_labels": ["巡航", "过载", "熔毁"],
	},
	"frost_warden": {
		"plaque_bg": Color(0.0, 0.0, 0.0, 0.0), "plaque_border": Color(0.40, 0.54, 0.66, 0.95),
		"medallion_bg": Color(0.11, 0.16, 0.22, 0.98), "medallion_border": Color(0.62, 0.76, 0.88, 1.0), "medallion_radius": 20,
		"trough_bg": TROUGH_BG, "trough_border": Color(0.32, 0.44, 0.56, 0.98),
		"title_color": Color(0.90, 0.94, 0.98, 1.0), "shield_color": Color(0.72, 0.86, 0.96, 0.95),
		"trail_color": TRAIL_CREAM, "divider_color": Color(0.78, 0.88, 0.96, 0.82),
		"phase_fills": [Color("#3E7499"), Color("#4B5D96"), Color("#6B4E8A")],
		"phase_badges": [Color("#BCD6E8"), Color("#C2CBE8"), Color("#D2C2E4")],
		"phase_labels": ["凝霜", "凛寒", "极冻"],
	},
	"classic_iron": {
		"plaque_bg": Color(0.0, 0.0, 0.0, 0.0), "plaque_border": Color(0.54, 0.44, 0.30, 0.95),
		"medallion_bg": Color(0.19, 0.14, 0.10, 0.98), "medallion_border": Color(0.76, 0.62, 0.38, 1.0), "medallion_radius": 20,
		"trough_bg": TROUGH_BG, "trough_border": TROUGH_BORDER,
		"title_color": Color(0.96, 0.92, 0.80, 1.0), "shield_color": Color(0.62, 0.82, 0.88, 0.95),
		"trail_color": TRAIL_CREAM, "divider_color": Color(0.90, 0.82, 0.58, 0.82),
		"phase_fills": [Color("#966034"), Color("#A04C2E"), Color("#9C3434")],
		"phase_badges": [Color("#E8C8A4"), Color("#EAB8A6"), Color("#E8B0B0")],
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


static func get_short_phase_label(phase: int) -> String:
	return "P%d" % clampi(phase, 1, 3)


static func clear_children(host: Control) -> void:
	if host == null or not is_instance_valid(host): return
	for ch in host.get_children():
		host.remove_child(ch)
		ch.queue_free()


static func _add_stud(host: Control, pos: Vector2, sz: float, bg: Color, border: Color) -> void:
	var p := Panel.new(); p.position = pos; p.size = Vector2(sz, sz); p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new(); sb.bg_color = bg; sb.border_color = border
	sb.set_border_width_all(1); sb.set_corner_radius_all(2)
	p.add_theme_stylebox_override("panel", sb); host.add_child(p)


static func build_theme_decorations(decor_host: Control, theme_id: String, panel_w: float, panel_h: float, track_left: float) -> void:
	clear_children(decor_host)
	if decor_host == null or not is_instance_valid(decor_host): return
	var th := get_theme(theme_id)
	var border_col := (th["trough_border"] as Color).lightened(0.18)
	var rivet_bg := Color(0.56, 0.50, 0.40, 0.92)
	var rivet_bd := Color(0.16, 0.14, 0.12, 0.96)
	if panel_h > panel_w * 2.0:
		# Vertical stone pillar endcaps & rivets
		var cap_t := ColorRect.new(); cap_t.position = Vector2(6.0, 44.0); cap_t.size = Vector2(panel_w - 12.0, 3.0)
		cap_t.color = border_col; cap_t.mouse_filter = Control.MOUSE_FILTER_IGNORE; decor_host.add_child(cap_t)
		var cap_b := ColorRect.new(); cap_b.position = Vector2(6.0, 198.0); cap_b.size = Vector2(panel_w - 12.0, 3.0)
		cap_b.color = border_col; cap_b.mouse_filter = Control.MOUSE_FILTER_IGNORE; decor_host.add_child(cap_b)
		_add_stud(decor_host, Vector2(panel_w * 0.5 - 2.0, 40.0), 4.0, rivet_bg, rivet_bd)
		_add_stud(decor_host, Vector2(panel_w * 0.5 - 2.0, 200.0), 4.0, rivet_bg, rivet_bd)
		return
	# Frameless horizontal retro iron-wood endcaps right on the track edges
	var cap_r := ColorRect.new()
	cap_r.position = Vector2(maxf(track_left, panel_w - 4.0), 19.0)
	cap_r.size = Vector2(3.0, 18.0)
	cap_r.color = border_col
	cap_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	decor_host.add_child(cap_r)
	_add_stud(decor_host, Vector2(maxf(track_left, panel_w - 5.0), 18.0), 4.0, rivet_bg, rivet_bd)
	_add_stud(decor_host, Vector2(maxf(track_left, panel_w - 5.0), 34.0), 4.0, rivet_bg, rivet_bd)
