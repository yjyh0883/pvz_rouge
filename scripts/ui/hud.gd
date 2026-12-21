extends CanvasLayer
class_name HUD



@onready var seed_bank_panel: NinePatchRect = $SeedBankPanel
@onready var sun_label: Label = $SeedBankPanel / SunPanel / SunLabel
@onready var plant_cards_container: HBoxContainer = $SeedBankPanel / PlantCardsContainer
@onready var shovel_button: Button = $ShovelButton
@onready var shovel_border: Panel = $ShovelButton / ShovelBorder
@onready var brain_hud_panel: Panel = $BrainHudPanel
@onready var brain_label: Label = $BrainHudPanel / BrainLabel
@onready var lives_panel: Panel = $LivesPanel
@onready var lives_label: Label = $LivesPanel / LivesLabel
@onready var pause_button: Button = $PauseButton
@onready var menu_button: Button = $MenuButton
var speed_button: Button = null
var selected_slot: int = -1; var plant_cards: Array[PlantCard] = []; var game_manager: GameManager; var pause_menu: PauseMenu = null; var settings_menu: SettingsMenu = null
var total_waves_count: int = 10; var _toast_label: Label = null; var _brain_exp_bar: ProgressBar = null; var _gold_panel: Panel = null; var _gold_label: Label = null
var tactical_bar: TacticalHudBar = null; var top_tools_bar: HBoxContainer = null; var terrain_hint_panel: TerrainHintPanel = null
var wave_meter: PvzWaveMeter = null; var weather_pill: WeatherHudPill = null
var zen_bar: ZenToolHudBar = null; var conveyor_bar: ConveyorBeltBar = null
var left_hint_toast: LeftHintToast = null
var _minimalist_pill: Panel = null; var _minimalist_label: Label = null; var _mini_tick: float = 0.0


func _ready() -> void :
	EventBus.sun_changed.connect(_on_sun_changed)
	EventBus.brain_changed.connect(_on_brain_changed)
	EventBus.gold_changed.connect(_on_gold_changed)
	EventBus.wave_started.connect(_on_wave_started)
	EventBus.wave_cleared.connect(_on_wave_cleared)
	pause_button.pressed.connect(_toggle_pause)
	menu_button.pressed.connect(_toggle_settings)
	shovel_button.pressed.connect(_on_shovel_pressed)
	shovel_button.button_down.connect(_on_shovel_button_down)
	HudWidgetHelper.setup_styles(self)
	pause_button.text = ""
	pause_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_button.tooltip_text = "暂停 [%s]" % SaveService.get_key_label(SaveService.get_action_keycode("pause"))
	menu_button.tooltip_text = "菜单与设置 [Esc]"
	VisualAssets.apply_button_icon(pause_button, "res://assets/ui/ui_pause.png", 28)
	HudWidgetHelper.ensure_feedback_widgets(self)
	_create_plant_cards()
	_refresh_brain_hud()
	GameSpeedHelper.apply_preferred()
	MobileViewportHelper.attach_hud_resize(self)


func _exit_tree() -> void :
	GameSpeedHelper.clear_active_scale()
	if pause_menu != null and is_instance_valid(pause_menu):
		pause_menu.queue_free()
		pause_menu = null
	if settings_menu != null and is_instance_valid(settings_menu):
		settings_menu.queue_free()
		settings_menu = null


func show_toast(msg: String, col: Color = Color(1.0, 0.9, 0.35)) -> void :
	if _toast_label == null:
		return
	_toast_label.text = msg
	_toast_label.add_theme_color_override("font_color", col)
	_toast_label.modulate.a = 1.0;_toast_label.visible = true
	var tw: = _toast_label.create_tween()
	tw.tween_interval(0.8);tw.tween_property(_toast_label, "modulate:a", 0.0, 0.32)
	tw.tween_callback( func() -> void : _toast_label.visible = false)


func show_env_banner(_hazard: Dictionary) -> void :
	pass


func show_wave_banner(kind: String = "huge") -> void :
	WaveBannerFX.show_banner(self, kind)
	Sfx.play("final_wave" if kind == "final" else "huge_wave", 0.02, -1.0);Sfx.set_bgm_intensity(2 if kind == "final" else 1)


func _unhandled_input(event: InputEvent) -> void :
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var kc: int = (event as InputEventKey).keycode
	if kc == KEY_ESCAPE:
		var has_tac: = game_manager != null and game_manager.tactical_controller != null and (game_manager.tactical_controller.glove_mode or game_manager.tactical_controller.focus_mode)
		var has_zen: = game_manager != null and game_manager.zen_tool_controller != null and game_manager.zen_tool_controller.active_tool != ""
		var has_conv: = is_conveyor_active() and conveyor_bar.selected_index >= 0
		if selected_slot >= 0 or shovel_border.visible or has_tac or has_zen or has_conv:
			if game_manager: game_manager.cancel_active_tool()
		else:
			_toggle_settings()
		get_viewport().set_input_as_handled()
	elif kc == SaveService.get_action_keycode("pause"):
		_toggle_pause();get_viewport().set_input_as_handled()
	elif kc == SaveService.get_action_keycode("speed_toggle"):
		_toggle_speed();get_viewport().set_input_as_handled()
	elif tactical_bar and tactical_bar.handle_shortcut_key(kc):
		get_viewport().set_input_as_handled()
	elif zen_bar and zen_bar.handle_shortcut_key(kc):
		get_viewport().set_input_as_handled()
	elif kc == SaveService.get_action_keycode("shovel"):
		_on_shovel_pressed();get_viewport().set_input_as_handled()
	else:
		var idx: = _match_card_hotkey(kc)
		if is_conveyor_active() and idx >= 0 and idx < conveyor_bar.cards.size():
			conveyor_bar.select_index(idx);get_viewport().set_input_as_handled()
		elif idx >= 0 and idx < plant_cards.size():
			var c: = plant_cards[idx]
			if c.is_on_cooldown:
				c.play_reject_shake();show_toast("%s 冷却中..." % (c.plant_data.plant_name if c.plant_data else "植物"), Color(1.0, 0.68, 0.35))
			else:
				_on_plant_card_pressed(idx)
			get_viewport().set_input_as_handled()


func _match_card_hotkey(kc: int) -> int:
	for i in range(12):
		if kc == SaveService.get_action_keycode("card_%d" % (i + 1)): return i
	return (kc - KEY_KP_1) if (kc >= KEY_KP_1 and kc <= KEY_KP_9) else -1


func shake_card(slot_idx: int) -> void :
	if slot_idx >= 0 and slot_idx < plant_cards.size():
		plant_cards[slot_idx].play_reject_shake()


func initialize(gm: GameManager) -> void :
	game_manager = gm;_create_plant_cards()
	if tactical_bar and gm.tactical_controller: tactical_bar.bind_tactical(gm.tactical_controller)
	if wave_meter and gm and gm.zombie_spawner: wave_meter.bind_spawner(gm.zombie_spawner, gm.wave_director)
	if weather_pill and gm and gm.environment_controller: weather_pill.bind_env(gm.environment_controller)
	if zen_bar and gm and gm.zen_tool_controller: zen_bar.bind_zen(gm.zen_tool_controller)
	_refresh_brain_hud();HudWidgetHelper.refresh_minimalist_counter(self);show_new_terrain_hints(gm.grid_manager if gm else null)
	if left_hint_toast and gm and gm.environment_controller:
		left_hint_toast.notify_weather_seen(gm.environment_controller.current_primary)
		if gm.environment_controller.current_overlay != "none":
			left_hint_toast.notify_weather_seen(gm.environment_controller.current_overlay)
func show_new_terrain_hints(gm_grid: GridManager) -> Array[String]: return terrain_hint_panel.show_first_time_hints(gm_grid) if (terrain_hint_panel and gm_grid) else []
func show_terrain_brief_info(terrain_type: int) -> bool: return terrain_hint_panel.show_inspect_card(terrain_type) if terrain_hint_panel else false
func release_terrain_brief_info() -> void :
	if terrain_hint_panel: terrain_hint_panel.release_inspect_card(2.8)


func is_conveyor_active() -> bool:
	return conveyor_bar != null and conveyor_bar.visible

func update_wave_hud(wave_num: int, max_w: int, _theme: ThemeData, wave_mod: Dictionary, _env_hazard: Dictionary = {}) -> void :
	total_waves_count = maxi(1, max_w)
	if wave_meter: wave_meter.set_wave_info(wave_num, total_waves_count)
	var mod_id: = str(wave_mod.get("id", ""))
	var is_conv: = mod_id in ["conveyor", "wallnut_bowling"]
	if seed_bank_panel: seed_bank_panel.visible = not is_conv
	if conveyor_bar:
		if is_conv and ( not conveyor_bar.visible or conveyor_bar.belt_mode != mod_id): conveyor_bar.activate_for_battle(mod_id)
		elif not is_conv and conveyor_bar.visible: conveyor_bar.deactivate()
	HudLayoutHelper.apply_top_bar_layout(self)


func _create_plant_cards() -> void :
	HudWidgetHelper.create_plant_cards(self, _on_plant_card_pressed)


func _on_plant_card_pressed(slot_idx: int) -> void :
	if game_manager and game_manager.tactical_controller:
		game_manager.tactical_controller.cancel_modes()
	set_shovel_active(false)
	if game_manager:
		game_manager.set_shovel_mode(false)
	if slot_idx >= 0 and slot_idx < plant_cards.size():
		var card: = plant_cards[slot_idx]
		if card.is_on_cooldown:
			card.play_reject_shake();return
		if not card.is_affordable:
			card.play_reject_shake()
			show_toast("阳光不足（需要 %d）" % card.get_effective_sun_cost(), Color(1.0, 0.42, 0.36))
			return
	if selected_slot == slot_idx:
		clear_selection();return
	selected_slot = slot_idx
	_update_card_highlights()


func _notification(what: int) -> void :
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		MobileTouchHelper.handle_hud_back(self)


func _on_shovel_button_down() -> void :
	if not PlatformProfile.is_touch_ui():
		return
	MobileTouchHelper.begin_shovel_drag(get_viewport().get_mouse_position())
	if not shovel_border.visible:
		set_meta("_shovel_touch_down", true)
		_on_shovel_pressed()


func _on_shovel_pressed() -> void :
	if bool(get_meta("_shovel_touch_down", false)):
		set_meta("_shovel_touch_down", false)
		return
	if game_manager and game_manager.tactical_controller: game_manager.tactical_controller.cancel_modes()
	if game_manager and game_manager.zen_tool_controller: game_manager.zen_tool_controller.cancel_tool()
	var next_state: = not shovel_border.visible
	clear_selection()
	set_shovel_active(next_state)
	if game_manager:
		game_manager.set_shovel_mode(next_state)


func set_shovel_active(active: bool) -> void :
	shovel_border.visible = active
	MobileTouchHelper.sync_mobile_cancel_btn(self)


func _update_card_highlights() -> void :
	for i in range(plant_cards.size()): plant_cards[i].set_selected(i == selected_slot)
	MobileTouchHelper.sync_mobile_cancel_btn(self)


func start_card_cooldown(slot_idx: int, cd_time: float) -> void :
	if slot_idx >= 0 and slot_idx < plant_cards.size(): plant_cards[slot_idx].set_cooldown(cd_time)


func _on_sun_changed(current_sun: int, delta: int) -> void :
	sun_label.text = str(current_sun)
	for card in plant_cards:
		if card.plant_data: card.set_affordable(current_sun >= card.get_effective_sun_cost())
	if selected_slot >= 0 and selected_slot < plant_cards.size() and not plant_cards[selected_slot].is_affordable:
		clear_selection()
	if delta > 0: FeedbackFX.pulse_control(sun_label, 1.16)
	if _minimalist_pill != null and _minimalist_pill.visible and BrainTraitService.get_active_brain_id() == "warlord":
		HudWidgetHelper.refresh_minimalist_counter(self)
func _on_brain_changed(_cur: int, delta: int) -> void :
	_refresh_brain_hud()
	if delta > 0 and brain_hud_panel.visible: FeedbackFX.pulse_control(brain_hud_panel, 1.08)
func _on_gold_changed(cur: int, delta: int) -> void :
	if _gold_label: _gold_label.text = str(cur)
	if _gold_panel and delta > 0: FeedbackFX.pulse_control(_gold_panel, 1.12)
func _refresh_brain_hud() -> void :
	var need: = RunData.get_xp_for_next_level()
	brain_label.text = "大脑 Lv.%d" % RunData.player_level
	if _brain_exp_bar:
		_brain_exp_bar.max_value = need;_brain_exp_bar.value = clampi(RunData.brain_cells, 0, need)
func _on_wave_started(wave_index: int) -> void :
	if wave_meter: wave_meter.set_wave_info(wave_index, total_waves_count)
func _on_wave_cleared(wave_index: int) -> void :
	if wave_meter: wave_meter.mark_wave_cleared(wave_index, total_waves_count)
func update_lives(lives: int) -> void : lives_label.text = str(lives);FeedbackFX.pulse_control(lives_panel, 1.12)
func get_selected_slot() -> int: return selected_slot
func clear_selection() -> void :
	selected_slot = -1
	_update_card_highlights()
	if conveyor_bar: conveyor_bar.clear_selection()


func _toggle_speed() -> void : GameSpeedHelper.toggle_speed(self)

func _toggle_pause() -> void :
	if settings_menu != null and settings_menu.visible: settings_menu.hide_menu()
	if pause_menu == null:
		var scene: PackedScene = load("res://scenes/ui/pause_menu.tscn")
		if scene == null: return
		pause_menu = scene.instantiate() as PauseMenu;get_tree().root.add_child(pause_menu)
		pause_menu.keybind_updated.connect(_on_keybind_updated)
	if pause_menu.visible: pause_menu.hide_menu()
	else: pause_menu.show_menu()

func _toggle_settings() -> void :
	if pause_menu != null and pause_menu.visible: pause_menu.hide_menu()
	if settings_menu == null:
		var scene: PackedScene = load("res://scenes/ui/settings_menu.tscn")
		if scene == null: return
		settings_menu = scene.instantiate() as SettingsMenu;get_tree().root.add_child(settings_menu)
		settings_menu.keybind_updated.connect(_on_keybind_updated)
	if settings_menu.visible: settings_menu.hide_menu()
	else: settings_menu.show_menu(true)

func _process(delta: float) -> void :
	if PlatformProfile.is_mobile(): MobileTouchHelper.sync_mobile_cancel_btn(self)
	if _minimalist_pill != null and _minimalist_pill.visible:
		_mini_tick += delta
		if _mini_tick >= 0.2: _mini_tick = 0.0;HudWidgetHelper.refresh_minimalist_counter(self)


func _on_keybind_updated() -> void :
	if pause_button:
		pause_button.tooltip_text = "暂停 [%s]" % SaveService.get_key_label(SaveService.get_action_keycode("pause"))
	GameSpeedHelper.refresh_button(self)
	if tactical_bar: tactical_bar.refresh_hotkey_labels()
	if zen_bar: zen_bar.refresh_hotkey_labels()
	for c in plant_cards: c.refresh_hotkey()
