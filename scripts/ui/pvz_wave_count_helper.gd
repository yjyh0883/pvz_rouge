extends RefCounted
class_name PvzWaveCountHelper

## 在波次进度条左侧附着紧凑的「1/4波」角标（不修改 _wave_label.visible 以兼容 BOSSBAR-D）

const BADGE_NAME: String = "WaveCountBadge"


static func ensure_badge(bar_holder: Control) -> Label:
	if bar_holder == null:
		return null
	var existing := bar_holder.get_node_or_null(BADGE_NAME) as Label
	if existing != null:
		return existing
	var lbl := Label.new()
	lbl.name = BADGE_NAME
	lbl.position = Vector2(-114.0, 1.0)
	lbl.size = Vector2(52.0, 24.0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	FontStyles.apply_title(lbl)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.22, 0.13, 0.07, 0.92)
	sb.border_color = Color(0.76, 0.56, 0.24, 0.92)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(5)
	lbl.add_theme_stylebox_override("normal", sb)
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.62))
	lbl.add_theme_color_override("font_outline_color", Color(0.10, 0.05, 0.02, 0.96))
	lbl.add_theme_constant_override("outline_size", 2)
	lbl.text = "1/1波"
	bar_holder.add_child(lbl)
	apply_layout(bar_holder, PlatformProfile.is_mobile())
	return lbl


static func apply_layout(bar_holder: Control, mobile: bool) -> void:
	var lbl := bar_holder.get_node_or_null(BADGE_NAME) as Label if bar_holder != null else null
	if lbl == null:
		return
	# Mobile players use the flags and progress track, not the redundant left-side count plaque.
	lbl.set_meta("_mobile_hidden", mobile)
	lbl.visible = not mobile


static func set_count(bar_holder: Control, wave_num: int, max_waves: int, cleared: bool = false) -> void:
	var lbl := ensure_badge(bar_holder)
	if lbl == null:
		return
	var mw := maxi(1, max_waves)
	var wn := clampi(wave_num, 1, mw)
	lbl.text = ("%d/%d!" % [wn, mw]) if cleared else ("%d/%d波" % [wn, mw])
	lbl.visible = not bool(lbl.get_meta("_mobile_hidden", PlatformProfile.is_mobile()))
