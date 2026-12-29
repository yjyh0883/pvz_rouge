extends Control
class_name GameOverUI



var victory: bool = false
var survival_ending: bool = false
var _survival_info: Dictionary = {}

@onready var background: TextureRect = $Background
@onready var dim_overlay: ColorRect = $DimOverlay
@onready var banner_icon: TextureRect = $BannerIcon
@onready var title_label: Label = $TitleLabel
@onready var stats_panel: Panel = $StatsPanel
@onready var stats_label: Label = $StatsPanel / StatsLabel
@onready var restart_button: Button = $RestartButton
@onready var main_menu_button: Button = $MainMenuButton


func _ready() -> void :
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	dim_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	if RunData.last_run_victory:
		victory = true
		RunData.last_run_victory = false
	if not victory and BossEscapeSettlementHelper.is_survival_ending(RunData):
		survival_ending = true
		_survival_info = BossEscapeSettlementHelper.consume_survival_ending(RunData)
		RunData.set_meta("_ui_survival_ending_info", _survival_info)
	elif RunData.has_meta("_ui_survival_ending_info"):
		RunData.remove_meta("_ui_survival_ending_info")
	RunTelemetryService.finish(RunData, victory)
	RunHistoryService.record_from_run_data(RunData, victory)
	stats_panel.visible = false
	stats_label.visible = false
	_layout_header_and_buttons()
	VisualAssets.apply_cta_button_style(restart_button)
	VisualAssets.apply_stone_button_style(main_menu_button)
	VisualAssets.add_hover_pop(restart_button, 1.05)
	VisualAssets.add_hover_pop(main_menu_button, 1.05)

	restart_button.pressed.connect(_on_restart_pressed)
	main_menu_button.pressed.connect(_on_main_menu_pressed)
	MobileViewportHelper.attach_centered_layout(self)
	_display_results()


func _layout_header_and_buttons() -> void :
	banner_icon.position = Vector2(236, 16);banner_icon.size = Vector2(88, 88)
	title_label.position = Vector2(336, 22);title_label.size = Vector2(720, 76)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	FontStyles.apply_title(title_label)
	title_label.add_theme_font_size_override("font_size", FontStyles.sz(42, 42, 48))
	title_label.add_theme_constant_override("outline_size", 4)
	restart_button.position = Vector2(372, 638);restart_button.size = Vector2(248, 62)
	restart_button.add_theme_font_size_override("font_size", FontStyles.sz(22, 24, 26))
	restart_button.add_theme_constant_override("outline_size", 3)
	main_menu_button.position = Vector2(660, 638);main_menu_button.size = Vector2(248, 62)
	main_menu_button.add_theme_font_size_override("font_size", FontStyles.sz(20, 22, 26))
	main_menu_button.add_theme_constant_override("outline_size", 3)


func _display_results() -> void :
	if victory:
		var end_info: = EndingRouteService.resolve_victory_ending(RunData)
		background.texture = VisualAssets.get_texture(str(end_info.get("bg_path", "res://assets/backgrounds/lawn_day.jpg")))
		dim_overlay.color = Color(0.05, 0.04, 0.01, 0.56)
		banner_icon.texture = VisualAssets.get_texture("res://assets/ui/icon_trophy.png")
		title_label.text = str(end_info.get("title", "胜利"))
		title_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.3))
		_maybe_add_continue_travel_button()
	elif survival_ending:
		background.texture = VisualAssets.get_texture("res://assets/backgrounds/lawn_night.jpg")
		dim_overlay.color = Color(0.09, 0.05, 0.02, 0.72)
		banner_icon.texture = VisualAssets.get_texture("res://assets/ui/grave.png")
		title_label.text = "幸存结局 · 绝境脱身"
		title_label.add_theme_color_override("font_color", Color(1.0, 0.74, 0.30))
	elif TravelRunService.is_active(RunData):
		var st: = TravelRunService.get_state(RunData)
		var r: = maxi(1, int(st.get("round", 1)))
		var best_r: = maxi(int(st.get("max_cleared_round", 0)), TravelRecordService.get_best_round())
		background.texture = VisualAssets.get_texture("res://assets/backgrounds/lawn_night.jpg")
		dim_overlay.color = Color(0.06, 0.02, 0.02, 0.72)
		banner_icon.texture = VisualAssets.get_texture("res://assets/ui/grave.png")
		title_label.text = "旅行终结 R%d/%d" % [r, best_r]
		title_label.add_theme_font_size_override("font_size", FontStyles.sz(28, 30, 34))
		title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		title_label.add_theme_color_override("font_color", Color(0.62, 0.98, 0.36))
	else:
		background.texture = VisualAssets.get_texture("res://assets/backgrounds/lawn_night.jpg")
		dim_overlay.color = Color(0.06, 0.02, 0.02, 0.72)
		banner_icon.texture = VisualAssets.get_texture("res://assets/ui/grave.png")
		title_label.text = "防线失守"
		title_label.add_theme_color_override("font_color", Color(0.62, 0.98, 0.36))

	var float_tw: = create_tween().set_loops()
	float_tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS);float_tw.set_ignore_time_scale(true)
	float_tw.tween_property(banner_icon, "position:y", 22.0, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	float_tw.tween_property(banner_icon, "position:y", 14.0, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	GameOverRenderer.build_summary(self, victory, RunData)
	var unlocked: = MetaProgressionService.consume_pending_unlocks(RunData)
	if not unlocked.is_empty():
		UnlockSlipHelper.show_slips(self, unlocked)
	var u_slips: = UnlockService.consume_pending_slips()
	if not u_slips.is_empty():
		UnlockSlipHelper.show_custom_slips(self, u_slips)
	Sfx.jingle("final_victory" if victory else "defeat")


func _maybe_add_continue_travel_button() -> void :
	if not TravelRunService.can_continue_from_victory(RunData): return
	restart_button.position = Vector2(250, 640);main_menu_button.position = Vector2(800, 640)
	var tb: = Button.new();tb.name = "ContinueTravelButton"
	tb.position = Vector2(525, 640);tb.size = Vector2(230, 58)
	tb.text = "继续旅行";tb.process_mode = Node.PROCESS_MODE_ALWAYS
	tb.add_theme_font_size_override("font_size", FontStyles.sz(20, 22, 26))
	tb.add_theme_constant_override("outline_size", 2)
	VisualAssets.apply_cta_button_style(tb);VisualAssets.add_hover_pop(tb, 1.05)
	tb.pressed.connect(_on_continue_travel_pressed)
	add_child(tb)

func _on_continue_travel_pressed() -> void :
	Sfx.play("ui_click", 0.04)
	FactorComposer.clear_all_time_scale_factors();FactorComposer.clear_all_pause_factors(get_tree())
	if TravelRunService.enter_from_victory(RunData):
		get_tree().change_scene_to_file("res://scenes/ui/travel_hub.tscn")
		_dismiss_overlay()

func _dismiss_overlay() -> void :
	var p: = get_parent()
	if p is CanvasLayer and p.name == "GameOverLayer":
		p.queue_free()
	else:
		queue_free()


func _on_restart_pressed() -> void :
	Sfx.play("ui_click", 0.04)
	FactorComposer.clear_all_time_scale_factors()
	FactorComposer.clear_all_pause_factors(get_tree())
	RunData.reset_run()
	get_tree().change_scene_to_file("res://scenes/hero_select.tscn")
	_dismiss_overlay()


func _on_main_menu_pressed() -> void :
	Sfx.play("ui_click", 0.04)
	FactorComposer.clear_all_time_scale_factors()
	FactorComposer.clear_all_pause_factors(get_tree())
	RunData.reset_run()
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	_dismiss_overlay()
