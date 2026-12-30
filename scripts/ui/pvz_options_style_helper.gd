extends RefCounted
class_name PvzOptionsStyleHelper

## PvZ1 风格暂停/设置弹窗样式与显示设置持久化工具（零 Autoload 静态引用）

const SLIDER_SLOT_PATH := "res://assets/ui/options_slider_slot.png"
const SLIDER_KNOB_PATH := "res://assets/ui/options_slider_knob.png"
const CHECKBOX_OFF_PATH := "res://assets/ui/options_checkbox_off.png"
const CHECKBOX_ON_PATH := "res://assets/ui/options_checkbox_on.png"
const BTN_NORMAL_PATH := "res://assets/ui/options_btn_normal.png"
const BTN_PRESSED_PATH := "res://assets/ui/options_btn_pressed.png"

static var _hp_cache_loaded: bool = false
static var _show_plant_hp: bool = true
static var _show_zombie_hp: bool = true


static func apply_pvz_slider(sl: HSlider) -> void:
	if sl == null:
		return
	var slot_tex := VisualAssets.get_texture(SLIDER_SLOT_PATH)
	var knob_tex := VisualAssets.get_texture(SLIDER_KNOB_PATH)
	if knob_tex != null:
		sl.add_theme_icon_override("grabber", knob_tex)
		sl.add_theme_icon_override("grabber_highlight", knob_tex)
		sl.add_theme_icon_override("grabber_disabled", knob_tex)
	if slot_tex != null:
		var track := StyleBoxTexture.new()
		track.texture = slot_tex
		track.texture_margin_left = 4.0
		track.texture_margin_right = 4.0
		track.texture_margin_top = 3.0
		track.texture_margin_bottom = 3.0
		track.content_margin_top = 7.0
		track.content_margin_bottom = 7.0
		sl.add_theme_stylebox_override("slider", track)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.32, 0.80, 0.24, 0.96)
	fill.border_color = Color(0.14, 0.42, 0.10, 0.95)
	fill.set_border_width_all(1)
	fill.set_corner_radius_all(4)
	fill.content_margin_top = 5.0
	fill.content_margin_bottom = 5.0
	sl.add_theme_stylebox_override("grabber_area", fill)
	sl.add_theme_stylebox_override("grabber_area_highlight", fill)
	sl.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func apply_pvz_checkbox(cb: CheckBox) -> void:
	if cb == null:
		return
	var off_tex := VisualAssets.get_texture(CHECKBOX_OFF_PATH)
	var on_tex := VisualAssets.get_texture(CHECKBOX_ON_PATH)
	if off_tex != null:
		cb.add_theme_icon_override("unchecked", off_tex)
		cb.add_theme_icon_override("unchecked_disabled", off_tex)
	if on_tex != null:
		cb.add_theme_icon_override("checked", on_tex)
		cb.add_theme_icon_override("checked_disabled", on_tex)
	var empty := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
		cb.add_theme_stylebox_override(st, empty)
	cb.text = ""
	cb.flat = true
	cb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func apply_slab_action_button(btn: Button, font_col: Color = Color(0.24, 0.92, 0.16), hover_col: Color = Color(0.56, 1.0, 0.36)) -> void:
	if btn == null:
		return
	var normal := VisualAssets.make_style_texture(BTN_NORMAL_PATH, 0, 0, 0, 0, 20, 6, 20, 8)
	var hover := VisualAssets.make_style_texture(BTN_NORMAL_PATH, 0, 0, 0, 0, 20, 6, 20, 8)
	hover.modulate_color = Color(1.12, 1.15, 1.06)
	var pressed := VisualAssets.make_style_texture(BTN_PRESSED_PATH, 0, 0, 0, 0, 20, 9, 20, 5)
	pressed.modulate_color = Color(0.92, 0.94, 0.94)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", normal)
	btn.add_theme_color_override("font_color", font_col)
	btn.add_theme_color_override("font_hover_color", hover_col)
	btn.add_theme_color_override("font_pressed_color", font_col.darkened(0.16))
	btn.add_theme_color_override("font_outline_color", Color(0.05, 0.14, 0.04))
	btn.add_theme_constant_override("outline_size", 6)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	FontStyles.apply_title(btn)


static func is_fullscreen() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(SaveService.SAVE_PATH) == OK and cfg.has_section_key("display", "fullscreen"):
		return bool(cfg.get_value("display", "fullscreen", false))
	if DisplayServer.get_name() == "headless":
		return false
	var mode := DisplayServer.window_get_mode()
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


static func set_fullscreen(enabled: bool) -> void:
	var cfg := ConfigFile.new()
	cfg.load(SaveService.SAVE_PATH)
	cfg.set_value("display", "fullscreen", enabled)
	cfg.save(SaveService.SAVE_PATH)
	if DisplayServer.get_name() == "headless":
		return
	var target := DisplayServer.WINDOW_MODE_FULLSCREEN if enabled else DisplayServer.WINDOW_MODE_WINDOWED
	DisplayServer.window_set_mode(target)


static func _ensure_hp_bar_cache() -> void:
	if _hp_cache_loaded:
		return
	_hp_cache_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(SaveService.SAVE_PATH) == OK:
		_show_plant_hp = bool(cfg.get_value("display", "show_plant_hp_bar", true))
		_show_zombie_hp = bool(cfg.get_value("display", "show_zombie_hp_bar", true))


static func reset_display_cache_for_test() -> void:
	_hp_cache_loaded = false
	_show_plant_hp = true
	_show_zombie_hp = true
	BattleToastHelper.reset_damage_pref_cache()


static func is_normal_damage_number_visible() -> bool:
	return BattleToastHelper.is_normal_damage_number_visible()


static func set_normal_damage_number_visible(enabled: bool) -> void:
	BattleToastHelper.set_normal_damage_number_visible(enabled)


static func ensure_damage_num_button(side_buttons: Container, on_toggled: Callable) -> Button:
	if side_buttons == null:
		return null
	var existing := side_buttons.get_node_or_null("DamageNumButton") as Button
	if existing != null:
		return existing
	var btn := Button.new()
	btn.name = "DamageNumButton"
	btn.toggle_mode = true
	btn.custom_minimum_size = Vector2(182.0, 44.0)
	btn.add_theme_font_size_override("font_size", 18)
	btn.focus_mode = Control.FOCUS_NONE
	btn.button_pressed = is_normal_damage_number_visible()
	refresh_damage_num_button(btn)
	btn.toggled.connect(on_toggled)
	side_buttons.add_child(btn)
	var adapt := side_buttons.get_node_or_null("DisplayAdaptButton")
	if adapt != null:
		side_buttons.move_child(btn, adapt.get_index())
	return btn


static func refresh_damage_num_button(btn: Button) -> void:
	if btn == null:
		return
	var on := btn.button_pressed
	btn.text = "伤害跳字：全部" if on else "伤害跳字：仅暴击"
	PauseMenu.apply_pvz_stone_button(btn, Color(0.76, 1.0, 0.56) if on else Color(1.0, 0.88, 0.48), Color(1.0, 0.99, 0.74))


static func is_plant_hp_bar_visible() -> bool:
	_ensure_hp_bar_cache()
	return _show_plant_hp


static func is_zombie_hp_bar_visible() -> bool:
	_ensure_hp_bar_cache()
	return _show_zombie_hp


static func set_plant_hp_bar_visible(enabled: bool, tree: SceneTree = null) -> void:
	_ensure_hp_bar_cache()
	_show_plant_hp = enabled
	var cfg := ConfigFile.new()
	cfg.load(SaveService.SAVE_PATH)
	cfg.set_value("display", "show_plant_hp_bar", enabled)
	cfg.save(SaveService.SAVE_PATH)
	refresh_live_hp_bars(tree)


static func set_zombie_hp_bar_visible(enabled: bool, tree: SceneTree = null) -> void:
	_ensure_hp_bar_cache()
	_show_zombie_hp = enabled
	var cfg := ConfigFile.new()
	cfg.load(SaveService.SAVE_PATH)
	cfg.set_value("display", "show_zombie_hp_bar", enabled)
	cfg.save(SaveService.SAVE_PATH)
	refresh_live_hp_bars(tree)


static func refresh_live_hp_bars(tree: SceneTree) -> void:
	if tree == null:
		return
	var grid: Node = tree.get_first_node_in_group("grid_manager")
	if grid != null and grid.has_method("get_all_plants"):
		for p in (grid.call("get_all_plants") as Array):
			if p is Node and is_instance_valid(p) and (p as Node).has_method("_update_health_bar"):
				(p as Node).call("_update_health_bar")
		CellStackPlate.refresh_all_cells(grid)
	for p in tree.get_nodes_in_group("plants"):
		if is_instance_valid(p) and p.has_method("_update_health_bar"):
			p.call("_update_health_bar")
	for z in tree.get_nodes_in_group("zombies"):
		if is_instance_valid(z) and z.has_method("_update_health_bar"):
			z.call("_update_health_bar")


static func layout_side_buttons_for_mode(side_buttons: GridContainer, in_battle: bool) -> void:
	if side_buttons == null:
		return
	var mob := PlatformProfile.is_mobile()
	var dbg := side_buttons.get_node_or_null("DebugPanelButton") as Control
	if dbg != null:
		dbg.visible = not mob
	var compact := not in_battle
	var compact_w := 340.0 if mob else 396.0
	var base_pos := Vector2(640.0 - compact_w * 0.5, 362.0) if compact else Vector2(916.0, 228.0)
	side_buttons.columns = 2 if compact else 1
	side_buttons.add_theme_constant_override("h_separation", 8 if compact and mob else (10 if compact else 0))
	side_buttons.add_theme_constant_override("v_separation", 8)
	for ch in side_buttons.get_children():
		if ch is Button:
			var b := ch as Button
			b.custom_minimum_size = Vector2(166.0 if mob else 193.0, 42.0) if compact else Vector2(198.0, 44.0)
			b.add_theme_font_size_override("font_size", FontStyles.sz(16, 18, 20) if compact else FontStyles.sz(17, 19, 21))
	# Mode changes happen after the centered layout is attached. Update its design-space
	# cache and apply the current safe-area offset exactly once, including after resize.
	side_buttons.set_meta("_mvh_base_pos", base_pos)
	side_buttons.position = base_pos + MobileViewportHelper.compute_centered_stage_offset(side_buttons.get_viewport())
	side_buttons.size = Vector2(compact_w, 146.0) if compact else Vector2(198.0, 312.0)


static func ensure_debug_panel_button(side_buttons: Container, on_pressed: Callable) -> Button:
	if side_buttons == null:
		return null
	var enabled := (bool(ProjectSettings.get_setting("application/config/enable_debug_panel", true)) or OS.is_debug_build()) and not PlatformProfile.is_mobile()
	if not enabled:
		return null
	var existing := side_buttons.get_node_or_null("DebugPanelButton") as Button
	if existing != null:
		return existing
	var btn := Button.new()
	btn.name = "DebugPanelButton"
	btn.text = "调试面板"
	btn.custom_minimum_size = Vector2(193.0, 42.0)
	btn.add_theme_font_size_override("font_size", 17)
	btn.focus_mode = Control.FOCUS_NONE
	PauseMenu.apply_pvz_stone_button(btn, Color(0.58, 0.90, 1.0), Color(1.0, 0.99, 0.74))
	btn.pressed.connect(on_pressed)
	side_buttons.add_child(btn)
	return btn
