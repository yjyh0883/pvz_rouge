extends CanvasLayer
class_name SettingsMenu



signal closed
signal restart_requested
signal quit_to_menu_requested
signal keybind_updated

@onready var panel: Panel = $Panel
@onready var music_label: Label = $Panel / VBox / MusicRow / MusicLabel
@onready var music_slider: HSlider = $Panel / VBox / MusicRow / MusicSlider
@onready var sfx_label: Label = $Panel / VBox / SfxRow / SfxLabel
@onready var sfx_slider: HSlider = $Panel / VBox / SfxRow / SfxSlider
@onready var mute_label: Label = $Panel / VBox / CheckRow / MuteRow / MuteLabel
@onready var mute_check: CheckBox = $Panel / VBox / CheckRow / MuteRow / MuteCheck
@onready var fullscreen_label: Label = $Panel / VBox / CheckRow / FullscreenRow / FullscreenLabel
@onready var fullscreen_check: CheckBox = $Panel / VBox / CheckRow / FullscreenRow / FullscreenCheck
@onready var status_label: Label = $Panel / VBox / StatusLabel
@onready var restart_button: Button = $Panel / VBox / RestartButton
@onready var keybind_button: Button = $Panel / VBox / ActionRow / KeybindButton
@onready var export_bug_button: Button = $Panel / VBox / ActionRow / ExportBugButton
@onready var quit_button: Button = $Panel / VBox / QuitButton
@onready var resume_button: Button = $Panel / ResumeButton
@onready var side_buttons: GridContainer = $SideButtons
@onready var zombie_hp_button: Button = $SideButtons / ZombieHpButton
@onready var plant_hp_button: Button = $SideButtons / PlantHpButton

var is_draggable: bool = false
var _in_battle: bool = true
var _syncing_controls: bool = false
var _keybind_label: Label = null
var _dmg_num_button: Button = null


func _ready() -> void :
	process_mode = Node.PROCESS_MODE_ALWAYS
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	for lbl in [music_label, sfx_label, mute_label, fullscreen_label]:
		FontStyles.apply_title(lbl)

	PvzOptionsStyleHelper.apply_pvz_slider(music_slider)
	PvzOptionsStyleHelper.apply_pvz_slider(sfx_slider)
	PvzOptionsStyleHelper.apply_pvz_checkbox(mute_check)
	PvzOptionsStyleHelper.apply_pvz_checkbox(fullscreen_check)

	var base_green: = Color(0.88, 1.0, 0.72)
	var hover_gold: = Color(1.0, 0.99, 0.74)
	PvzOptionsStyleHelper.apply_slab_action_button(resume_button, Color(0.98, 0.96, 0.86), Color(1.0, 0.99, 0.72))
	PauseMenu.apply_pvz_stone_button(restart_button, base_green, hover_gold)
	PauseMenu.apply_pvz_stone_button(keybind_button, base_green, hover_gold)
	PauseMenu.apply_pvz_stone_button(export_bug_button, base_green, hover_gold)
	PauseMenu.apply_pvz_stone_button(quit_button, Color(0.96, 0.86, 0.68), Color(1.0, 0.95, 0.78))
	_keybind_label = _setup_centered_icon_label(keybind_button, "res://assets/ui/ui_controls.png", "快捷键", 20, 15, base_green, hover_gold)
	_setup_centered_icon_label(export_bug_button, "res://assets/ui/ui_log.png", "快照", 19, 15, base_green, hover_gold)
	_dmg_num_button = PvzOptionsStyleHelper.ensure_damage_num_button(side_buttons, _on_damage_num_toggled)
	_ensure_display_adapt_button()
	SaveManagerOverlay.ensure_settings_button(side_buttons, func() -> void: Sfx.play("ui_click", 0.03); SaveManagerOverlay.open(get_tree().root, _sync_from_saved, _in_battle))
	PvzOptionsStyleHelper.ensure_debug_panel_button(side_buttons, func() -> void:
		Sfx.play("ui_click", 0.03); hide_menu()
		var cp := get_tree().root.get_node_or_null("CheatPanel")
		if cp != null and cp.has_method("open_panel"): cp.call("open_panel")
	)
	_apply_platform_visibility()

	_on_audio_changed_conn()
	fullscreen_check.toggled.connect(_on_fullscreen_toggled)
	zombie_hp_button.toggled.connect(_on_zombie_hp_toggled)
	plant_hp_button.toggled.connect(_on_plant_hp_toggled)
	restart_button.pressed.connect(_on_restart_pressed)
	keybind_button.pressed.connect(_on_keybind_pressed)
	export_bug_button.pressed.connect(_on_export_bug_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	resume_button.pressed.connect(_on_resume_pressed)
	_sync_from_saved()
	MobileViewportHelper.attach_centered_layout(self)
	hide()


func _on_audio_changed_conn() -> void :
	music_slider.value_changed.connect(_on_audio_changed)
	sfx_slider.value_changed.connect(_on_audio_changed)
	sfx_slider.drag_ended.connect(func(_c: bool) -> void: Sfx.play("ui_click", 0.03, -2.0))
	mute_check.toggled.connect(func(_on: bool) -> void: _on_audio_changed(0.0); Sfx.play("ui_click", 0.03, -2.0))


static func _setup_centered_icon_label(
	btn: Button, 
	icon_path: String, 
	label_text: String, 
	icon_size: int, 
	font_size: int, 
	font_col: Color, 
	hover_col: Color
) -> Label:
	btn.text = ""
	btn.icon = null
	var row: = HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_top = -1.0
	row.offset_bottom = -3.0
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 5)
	var ico: = VisualAssets.make_icon(icon_path, float(icon_size))
	var lbl: = Label.new()
	lbl.text = label_text
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", font_col)
	lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.12, 0.05))
	lbl.add_theme_constant_override("outline_size", 4)
	FontStyles.apply_title(lbl)
	row.add_child(ico)
	row.add_child(lbl)
	btn.add_child(row)
	btn.mouse_entered.connect(func() -> void: lbl.add_theme_color_override("font_color", hover_col))
	btn.mouse_exited.connect(func() -> void: lbl.add_theme_color_override("font_color", font_col); row.offset_top = -1.0; row.offset_bottom = -3.0)
	btn.button_down.connect(func() -> void: row.offset_top = 1.0; row.offset_bottom = -1.0)
	btn.button_up.connect(func() -> void: row.offset_top = -1.0; row.offset_bottom = -3.0)
	return lbl


func _sync_from_saved() -> void :
	_syncing_controls = true
	music_slider.value = SaveService.get_audio_bgm_volume()
	sfx_slider.value = SaveService.get_audio_sfx_volume()
	mute_check.button_pressed = SaveService.is_audio_muted()
	fullscreen_check.button_pressed = PvzOptionsStyleHelper.is_fullscreen()
	zombie_hp_button.button_pressed = PvzOptionsStyleHelper.is_zombie_hp_bar_visible()
	plant_hp_button.button_pressed = PvzOptionsStyleHelper.is_plant_hp_bar_visible()
	if _dmg_num_button != null:
		_dmg_num_button.button_pressed = PvzOptionsStyleHelper.is_normal_damage_number_visible()
		PvzOptionsStyleHelper.refresh_damage_num_button(_dmg_num_button)
	_refresh_hp_toggle_styles()
	_syncing_controls = false


func _on_audio_changed(_val: float) -> void:
	if not _syncing_controls: Sfx.set_volumes(music_slider.value, sfx_slider.value, mute_check.button_pressed)

func _on_fullscreen_toggled(on: bool) -> void:
	if not _syncing_controls: PvzOptionsStyleHelper.set_fullscreen(on); Sfx.play("ui_click", 0.03, -2.0)

func _on_zombie_hp_toggled(on: bool) -> void:
	if not _syncing_controls: PvzOptionsStyleHelper.set_zombie_hp_bar_visible(on, get_tree()); _refresh_hp_toggle_styles(); Sfx.play("ui_click", 0.03, -2.0)

func _on_plant_hp_toggled(on: bool) -> void:
	if not _syncing_controls: PvzOptionsStyleHelper.set_plant_hp_bar_visible(on, get_tree()); _refresh_hp_toggle_styles(); Sfx.play("ui_click", 0.03, -2.0)

func _on_damage_num_toggled(on: bool) -> void:
	if not _syncing_controls: PvzOptionsStyleHelper.set_normal_damage_number_visible(on); PvzOptionsStyleHelper.refresh_damage_num_button(_dmg_num_button); Sfx.play("ui_click", 0.03, -2.0)


func _refresh_hp_toggle_styles() -> void :
	var z_on: = zombie_hp_button.button_pressed
	var p_on: = plant_hp_button.button_pressed
	zombie_hp_button.text = "僵尸显血：开" if z_on else "僵尸显血：关"
	plant_hp_button.text = "植物显血：开" if p_on else "植物显血：关"
	var on_col: = Color(0.76, 1.0, 0.56)
	var on_hov: = Color(1.0, 0.99, 0.74)
	var off_col: = Color(0.90, 0.88, 0.82)
	var off_hov: = Color(1.0, 0.99, 0.92)
	PauseMenu.apply_pvz_stone_button(zombie_hp_button, on_col if z_on else off_col, on_hov if z_on else off_hov)
	PauseMenu.apply_pvz_stone_button(plant_hp_button, on_col if p_on else off_col, on_hov if p_on else off_hov)


func _apply_platform_visibility() -> void :
	var mob: = PlatformProfile.is_mobile()
	if keybind_button != null:
		keybind_button.visible = not mob
	if fullscreen_label != null and fullscreen_label.get_parent() is Control:
		(fullscreen_label.get_parent() as Control).visible = not mob


func show_menu(in_battle: bool = true) -> void :
	_in_battle = in_battle
	_sync_from_saved()
	_apply_platform_visibility()
	restart_button.visible = in_battle
	export_bug_button.visible = in_battle
	quit_button.visible = in_battle
	status_label.visible = in_battle
	var act_row := keybind_button.get_parent() as Control
	if act_row != null:
		act_row.visible = in_battle or (not PlatformProfile.is_mobile())
	resume_button.text = "返回游戏" if in_battle else "确定"
	if _keybind_label != null:
		_keybind_label.text = "快捷键" if in_battle else "快捷键配置"
	status_label.text = ""
	Sfx.play("ui_pause" if in_battle else "ui_click", 0.02, -2.0)
	show()
	PvzOptionsStyleHelper.layout_side_buttons_for_mode(side_buttons, in_battle)
	if in_battle:
		FactorComposer.set_pause_factor(get_tree(), "settings_menu", true)


func hide_menu() -> void :
	if _in_battle:
		FactorComposer.set_pause_factor(get_tree(), "settings_menu", false)
	hide()


func _ensure_display_adapt_button() -> void :
	if side_buttons == null or side_buttons.get_node_or_null("DisplayAdaptButton") != null:
		return
	var btn: = Button.new()
	btn.name = "DisplayAdaptButton"
	btn.text = "画面适配"
	btn.custom_minimum_size = Vector2(182.0, 44.0)
	btn.add_theme_font_size_override("font_size", 18)
	btn.focus_mode = Control.FOCUS_NONE
	PauseMenu.apply_pvz_stone_button(btn, Color(0.88, 1.0, 0.72), Color(1.0, 0.99, 0.74))
	btn.pressed.connect( func() -> void :
		Sfx.play("ui_click", 0.03)
		DisplayAdaptOverlay.open(get_tree().root)
	)
	side_buttons.add_child(btn)


func _notification(what: int) -> void :
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and visible:
		if MobileViewportHelper.is_back_consumed_this_frame():
			return
		if get_tree() != null and get_tree().root != null and (get_tree().root.get_node_or_null("DisplayAdaptOverlay") != null or get_tree().root.get_node_or_null("SaveManagerOverlay") != null):
			return
		MobileViewportHelper.mark_back_consumed()
		_on_resume_pressed()


func _unhandled_input(event: InputEvent) -> void :
	if not visible or not (event is InputEventKey and event.pressed and not event.echo):
		return
	if (event as InputEventKey).keycode == KEY_ESCAPE:
		_on_resume_pressed()
		get_viewport().set_input_as_handled()


func _on_keybind_pressed() -> void :
	var ov: = KeybindSettingsOverlay.new()
	ov.keybinds_changed.connect( func() -> void : keybind_updated.emit())
	get_tree().root.add_child(ov)


func _on_export_bug_pressed() -> void :
	var res: = BugReportExporter.export_and_notify(get_tree())
	if status_label != null and bool(res.get("ok", false)):
		status_label.text = "已导出: " + str(res.get("json_path", "")).get_file()


func _on_resume_pressed() -> void :
	closed.emit()
	hide_menu()


func _on_restart_pressed() -> void :
	restart_requested.emit()
	FactorComposer.clear_all_time_scale_factors()
	FactorComposer.clear_all_pause_factors(get_tree())
	get_tree().reload_current_scene()


func _on_quit_pressed() -> void :
	quit_to_menu_requested.emit()
	FactorComposer.clear_all_time_scale_factors()
	FactorComposer.clear_all_pause_factors(get_tree())
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
