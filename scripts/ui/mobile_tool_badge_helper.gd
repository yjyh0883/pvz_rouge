extends RefCounted
class_name MobileToolBadgeHelper

## 移动端工具栏通用角标辅助器（红 × 取消角标 / 双相「冰/焰」角标 / 栽培篮剩余次数角标，零 Autoload 静态引用）

const CANCEL_BADGE_NAME := "ActiveCancelBadge"
const PLANTER_BADGE_NAME := "PlanterCountBadge"
const STANCE_BADGE_NAME := "StanceBadge"


static func make_badge_lbl(parent: Node, txt: String, fsz: int) -> Label:
	var lbl := Label.new()
	lbl.name = "Lbl"
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.text = txt
	lbl.add_theme_font_size_override("font_size", fsz)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.98, 0.94))
	lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.04, 0.02, 0.96))
	lbl.add_theme_constant_override("outline_size", 2)
	FontStyles.apply_title(lbl)
	parent.add_child(lbl)
	return lbl


static func set_cancel_badge(host: Control, show_badge: bool) -> void:
	if host == null or not is_instance_valid(host):
		return
	var badge := host.get_node_or_null(CANCEL_BADGE_NAME) as Panel
	if not show_badge:
		if badge != null: badge.visible = false
		return
	if badge == null:
		badge = Panel.new()
		badge.name = CANCEL_BADGE_NAME
		badge.size = Vector2(20.0, 20.0)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.z_index = 6
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.86, 0.20, 0.16, 0.98)
		sb.border_color = Color(1.0, 0.96, 0.92, 0.98)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(10)
		badge.add_theme_stylebox_override("panel", sb)
		var lbl := make_badge_lbl(badge, "✕", 13)
		lbl.add_theme_constant_override("outline_size", 0)
		host.add_child(badge)
	badge.position = Vector2(maxf(0.0, host.size.x - 16.0), -4.0)
	badge.visible = true


static func sync_stance_badge(btn: Button, is_red: bool, is_mob: bool) -> void:
	if btn == null or not is_instance_valid(btn):
		return
	var badge := btn.get_node_or_null(STANCE_BADGE_NAME) as Panel
	if not is_mob:
		if badge != null: badge.visible = false
		return
	if badge == null:
		badge = Panel.new()
		badge.name = STANCE_BADGE_NAME
		badge.size = Vector2(26.0, 26.0)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.z_index = 5
		make_badge_lbl(badge, "冰", FontStyles.sz(14, 18, 20))
		btn.add_child(badge)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.84, 0.24, 0.16, 0.96) if is_red else Color(0.16, 0.45, 0.80, 0.96)
	sb.border_color = Color(1.0, 0.86, 0.72, 0.95) if is_red else Color(0.76, 0.92, 1.0, 0.95)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	badge.add_theme_stylebox_override("panel", sb)
	var l := badge.get_node_or_null("Lbl") as Label
	if l != null:
		l.text = "焰" if is_red else "冰"
		l.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 20))
	badge.position = Vector2(maxf(0.0, btn.size.x - 27.0), maxf(0.0, btn.size.y - 27.0))
	badge.visible = true


static func sync_planter_badge(btn: Button, rem: int, is_mob: bool) -> void:
	if btn == null or not is_instance_valid(btn):
		return
	var badge := btn.get_node_or_null(PLANTER_BADGE_NAME) as Panel
	if not is_mob:
		if badge != null: badge.visible = false
		return
	if badge == null:
		badge = Panel.new()
		badge.name = PLANTER_BADGE_NAME
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.z_index = 5
		make_badge_lbl(badge, "×0", FontStyles.sz(14, 18, 20))
		btn.add_child(badge)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.68, 0.16, 0.14, 0.95) if rem <= 0 else Color(0.16, 0.42, 0.18, 0.95)
	sb.border_color = Color(1.0, 0.72, 0.65, 0.92) if rem <= 0 else Color(0.72, 0.94, 0.64, 0.92)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	badge.add_theme_stylebox_override("panel", sb)
	var bw := maxf(38.0, minf(48.0, btn.size.x - 8.0))
	badge.size = Vector2(bw, 24.0)
	badge.position = Vector2(btn.size.x - bw - 2.0, btn.size.y - 26.0)
	var l := badge.get_node_or_null("Lbl") as Label
	if l != null:
		l.text = "×%d" % rem
		l.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 20))
	badge.visible = true
