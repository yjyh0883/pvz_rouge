extends RefCounted
class_name BattleToastHelper


const RECENT_TTL_MS: int = 850
const OVERLAP_TTL_MS: int = 350
const OVERLAP_DIST_PX: float = 48.0
const MAX_ACTIVE_FLOATS: int = 12
const DEDUP_TOAST_MS: int = 500

const SAVE_PATH_CFG: String = "user://pvz_brotato_save.cfg"

static var _recent_floats: Array[Dictionary] = []
static var _dmg_pref_loaded: bool = false
static var _show_normal_dmg_num: bool = false


static func reset_throttle_for_test() -> void:
	_recent_floats.clear()


static func reset_damage_pref_cache() -> void:
	_dmg_pref_loaded = false
	_show_normal_dmg_num = false


static func is_normal_damage_number_visible() -> bool:
	if not _dmg_pref_loaded:
		_dmg_pref_loaded = true
		var cfg: = ConfigFile.new()
		if cfg.load(SAVE_PATH_CFG) == OK:
			_show_normal_dmg_num = bool(cfg.get_value("display", "show_normal_damage_numbers", false))
	return _show_normal_dmg_num


static func set_normal_damage_number_visible(enabled: bool) -> void:
	_dmg_pref_loaded = true
	_show_normal_dmg_num = enabled
	var cfg: = ConfigFile.new()
	cfg.load(SAVE_PATH_CFG)
	cfg.set_value("display", "show_normal_damage_numbers", enabled)
	cfg.save(SAVE_PATH_CFG)


static func ensure_hud_toast(hud: Node) -> Label:
	if hud == null or not is_instance_valid(hud):
		return null
	var existing: = hud.get_node_or_null("HudToastCapsule") as PanelContainer
	if existing != null:
		hud.set_meta("_toast_capsule", existing)
		return existing.get_node_or_null("ToastLabel") as Label
	var capsule: = PanelContainer.new()
	capsule.name = "HudToastCapsule"
	capsule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capsule.visible = false
	capsule.z_index = 95
	var lbl: = Label.new()
	lbl.name = "ToastLabel"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.04, 0.02, 0.96))
	lbl.add_theme_constant_override("outline_size", 3)
	FontStyles.apply_title(lbl)
	capsule.add_child(lbl)
	hud.add_child(capsule)
	hud.set_meta("_toast_capsule", capsule)
	return lbl


static func show_hud_toast(hud: Node, msg: String, col: Color = Color(1.0, 0.9, 0.35), hold_sec: float = 1.35, tag_meta: String = "") -> void:
	if hud == null or not is_instance_valid(hud) or msg.strip_edges() == "":
		return
	var lbl: = ensure_hud_toast(hud)
	var capsule: = hud.get_meta("_toast_capsule", null) as PanelContainer
	if lbl == null or capsule == null:
		return
	var now_ms: = Time.get_ticks_msec()
	var prev_msg: = str(capsule.get_meta("_last_msg", ""))
	var prev_ms: = int(capsule.get_meta("_last_ms", 0))
	var same_fresh: = (prev_msg == msg and capsule.visible and (now_ms - prev_ms) <= DEDUP_TOAST_MS)
	if capsule.has_meta("_toast_tween"):
		var old_tw: Variant = capsule.get_meta("_toast_tween")
		if old_tw is Tween and (old_tw as Tween).is_valid():
			(old_tw as Tween).kill()
	if tag_meta != "":
		capsule.set_meta("_toast_tag", tag_meta)
	elif capsule.has_meta("_toast_tag"):
		capsule.remove_meta("_toast_tag")

	var is_mob: = PlatformProfile.is_touch_ui()
	var sb: = StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.08, 0.07, 0.90)
	sb.border_color = Color(col.r, col.g, col.b, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 18.0
	sb.content_margin_right = 18.0
	sb.content_margin_top = 7.0
	sb.content_margin_bottom = 7.0
	capsule.add_theme_stylebox_override("panel", sb)

	lbl.autowrap_mode = TextServer.AUTOWRAP_OFF;lbl.custom_minimum_size = Vector2.ZERO
	lbl.text = msg
	lbl.add_theme_font_size_override("font_size", FontStyles.sz(18, 24, 29))
	lbl.add_theme_color_override("font_color", col)
	capsule.visible = true
	capsule.custom_minimum_size = Vector2.ZERO
	capsule.size = Vector2.ZERO
	var vp: = hud.get_viewport()
	var vsz: = vp.get_visible_rect().size if vp != null else Vector2(1280.0, 720.0)
	var sm: = PlatformProfile.get_safe_margins_viewport(vp)
	var left_pad := float(sm["left"]) + (142.0 if is_mob else 16.0)
	var right_pad := float(sm["right"]) + (316.0 if is_mob else 16.0)
	var max_w := maxf(160.0, vsz.x - left_pad - right_pad)
	var natural_w := lbl.get_theme_font("font").get_string_size(msg, HORIZONTAL_ALIGNMENT_LEFT, -1, lbl.get_theme_font_size("font_size")).x + 36.0
	var min_w := minf(max_w, maxf(120.0, natural_w))
	var font := lbl.get_theme_font("font")
	var font_sz := lbl.get_theme_font_size("font_size")
	var content_w := maxf(80.0, min_w - 36.0)
	if natural_w > max_w:
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.max_lines_visible = 3
		lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	else:
		lbl.max_lines_visible = -1
		lbl.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	var content_h := minf(font.get_height(font_sz) * 3.0 + 8.0, font.get_multiline_string_size(msg, HORIZONTAL_ALIGNMENT_CENTER, content_w, font_sz).y + 4.0)
	lbl.size = Vector2(content_w, content_h)
	lbl.custom_minimum_size = Vector2(content_w, content_h)
	capsule.size = Vector2(min_w, content_h + 14.0)
	var top_y: = (float(sm["top"]) + 90.0) if is_mob else (float(sm["top"]) + 100.0)
	capsule.position = Vector2(roundf(left_pad + (vsz.x - left_pad - right_pad - min_w) * 0.5), top_y)
	capsule.set_meta("_last_msg", msg)
	capsule.set_meta("_last_ms", now_ms)

	if capsule.is_inside_tree():
		var tw: = capsule.create_tween()
		tw.set_ignore_time_scale(true)
		if not same_fresh:
			capsule.modulate.a = 0.0
			tw.tween_property(capsule, "modulate:a", 1.0, 0.10)
		else:
			capsule.modulate.a = 1.0
		tw.tween_interval(maxf(0.2, hold_sec))
		tw.tween_property(capsule, "modulate:a", 0.0, 0.30)
		tw.tween_callback( func() -> void:
			if is_instance_valid(capsule):
				capsule.visible = false
				if capsule.has_meta("_toast_tag"):
					capsule.remove_meta("_toast_tag")
		)
		capsule.set_meta("_toast_tween", tw)
	else:
		capsule.modulate.a = 1.0


static func dismiss_hud_toast_if_tagged(hud: Node, tag_meta: String) -> bool:
	if hud == null or not is_instance_valid(hud) or tag_meta == "" or not hud.has_meta("_toast_capsule"):
		return false
	var capsule: PanelContainer = hud.get_meta("_toast_capsule", null) as PanelContainer
	if capsule == null or not is_instance_valid(capsule) or not capsule.visible:
		return false
	if str(capsule.get_meta("_toast_tag", "")) != tag_meta:
		return false
	if capsule.has_meta("_toast_tween"):
		var old_tw: Variant = capsule.get_meta("_toast_tween")
		if old_tw is Tween and (old_tw as Tween).is_valid():
			(old_tw as Tween).kill()
	capsule.visible = false
	capsule.remove_meta("_toast_tag")
	return true


static func spawn_floating_text(parent: Node, pos: Vector2, text: String, col: Color, font_size: int = 16, z: int = 55) -> Label:
	if parent == null or not is_instance_valid(parent) or text.strip_edges() == "":
		return null
	var now_ms: = Time.get_ticks_msec()
	var pid: = parent.get_instance_id()
	var kept: Array[Dictionary] = []
	var active_cnt: = 0
	var near_cnt: = 0
	for entry in _recent_floats:
		var age: = now_ms - int(entry.get("ms", 0))
		if age >= 0 and age <= RECENT_TTL_MS:
			kept.append(entry)
			if int(entry.get("pid", 0)) == pid:
				active_cnt += 1
				if age <= OVERLAP_TTL_MS and Vector2(float(entry.get("x", 0.0)), float(entry.get("y", 0.0))).distance_to(pos) < OVERLAP_DIST_PX:
					near_cnt += 1
	_recent_floats = kept
	if active_cnt >= MAX_ACTIVE_FLOATS and font_size < 17:
		return null
	_recent_floats.append({"ms": now_ms, "x": pos.x, "y": pos.y, "pid": pid})

	var is_mob: = PlatformProfile.is_touch_ui()
	var eff_sz: = FontStyles.sz(maxi(font_size, 15), 18, 28)
	var lbl: = Label.new()
	lbl.text = text
	lbl.z_index = z
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	FontStyles.apply_title(lbl)
	lbl.add_theme_font_size_override("font_size", eff_sz)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.04, 0.02, 0.96))
	lbl.add_theme_constant_override("outline_size", 4)
	parent.add_child(lbl)
	lbl.reset_size()
	var min_sz: = lbl.get_combined_minimum_size()
	var w: = maxf(48.0, min_sz.x)
	var h: = maxf(24.0, min_sz.y)
	lbl.size = Vector2(w, h)
	lbl.pivot_offset = lbl.size * 0.5
	var y_shift: = -22.0 * float(mini(near_cnt, 3))
	var start_pos: = pos + Vector2(-w * 0.5, -h * 0.5 + (-18.0 if is_mob else 0.0) + y_shift)
	lbl.position = start_pos

	if lbl.is_inside_tree():
		lbl.scale = Vector2(0.86, 0.86)
		lbl.modulate.a = 0.0
		var tw: = lbl.create_tween()
		tw.set_ignore_time_scale(true)
		tw.tween_property(lbl, "modulate:a", 1.0, 0.10)
		tw.parallel().tween_property(lbl, "scale", Vector2.ONE, 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(lbl, "position:y", start_pos.y - 10.0, 0.10)
		tw.tween_property(lbl, "position:y", start_pos.y - 28.0, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(lbl, "position:y", start_pos.y - 38.0, 0.32)
		tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.32)
		tw.tween_callback(lbl.queue_free)
	return lbl


static func spawn_damage_popup(parent: Node, pos: Vector2, dmg_val: int, is_crit: bool, is_super_crit: bool = false) -> Label:
	if not is_crit and not is_super_crit and not is_normal_damage_number_visible():
		return null
	if parent == null or not is_instance_valid(parent):
		return null
	var is_mob: = PlatformProfile.is_touch_ui()
	var lbl: = Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.z_index = 52 if (is_crit or is_super_crit) else 48
	lbl.text = ("超级红暴 %d!" % dmg_val) if is_super_crit else ("%d!" % dmg_val if is_crit else str(dmg_val))
	FontStyles.apply_title(lbl)
	var fsz: = FontStyles.sz(24, 26, 30) if is_super_crit else (FontStyles.sz(20, 22, 26) if is_crit else FontStyles.sz(14, 18, 20))
	lbl.add_theme_font_size_override("font_size", fsz)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.42, 0.24) if is_super_crit else (Color(1.0, 0.94, 0.28) if is_crit else Color(0.99, 0.99, 0.99)))
	lbl.add_theme_color_override("font_outline_color", Color(0.12, 0.04, 0.02))
	lbl.add_theme_constant_override("outline_size", 4 if is_super_crit else 3)
	lbl.position = pos + Vector2(randf_range(-10.0, 10.0), -10.0 if is_mob else 0.0)
	parent.add_child(lbl)
	if lbl.is_inside_tree():
		var tw: = lbl.create_tween()
		tw.set_ignore_time_scale(true)
		var hold: = 0.24 if (is_crit or is_super_crit) else 0.14
		var fade: = 0.26 if (is_crit or is_super_crit) else 0.24
		tw.tween_property(lbl, "position:y", lbl.position.y - 16.0, hold).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(lbl, "position:y", lbl.position.y - 28.0, fade)
		tw.parallel().tween_property(lbl, "modulate:a", 0.0, fade)
		tw.tween_callback(lbl.queue_free)
	return lbl
