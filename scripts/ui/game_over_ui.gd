extends Control
class_name GameOverUI

## 终局结算界面主控 v2.0（居中开放骨架、统一快照、继续旅行防误触、顶层解锁队列、0.45s 淡入点击跳过）

var victory: bool = false
var survival_ending: bool = false
var _survival_info: Dictionary = {}
var _snapshot: Dictionary = {}
var _backdrop: GameOverBackdrop = null
var _report_btn: Button = null
var _continue_btn: Button = null
var _rating_pill: PanelContainer = null
var _intro_tw: Tween = null
var _intro_blocker: Control = null

@onready var background: TextureRect = $Background
@onready var dim_overlay: ColorRect = $DimOverlay
@onready var banner_icon: TextureRect = $BannerIcon
@onready var title_label: Label = $TitleLabel
@onready var stats_panel: Panel = $StatsPanel
@onready var stats_label: Label = $StatsPanel / StatsLabel
@onready var restart_button: Button = $RestartButton
@onready var main_menu_button: Button = $MainMenuButton


func _ready() -> void:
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
	var hist_rec: Dictionary = RunHistoryService.record_from_run_data(RunData, victory)
	_snapshot = hist_rec if not hist_rec.is_empty() else RunSettlementSnapshot.build_from_run_data(RunData, victory, _survival_info)

	stats_panel.visible = false
	stats_label.visible = false
	restart_button.pressed.connect(_on_restart_pressed)
	main_menu_button.pressed.connect(_on_main_menu_pressed)
	_display_results()


func _display_results() -> void:
	var outcome: String = str(_snapshot.get("outcome", "victory" if victory else "defeat"))
	var bg_p: String = str(_snapshot.get("bg_path", "res://assets/backgrounds/lawn_day.jpg" if victory else "res://assets/backgrounds/lawn_night.jpg"))
	background.texture = VisualAssets.get_texture(bg_p)
	dim_overlay.color = Color(0, 0, 0, 0)

	_backdrop = GameOverBackdrop.new(); _backdrop.name = "Vignette"
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.configure(outcome, str(_snapshot.get("ending_route", "")))
	add_child(_backdrop); move_child(_backdrop, dim_overlay.get_index() + 1)
	banner_icon.texture = VisualAssets.get_texture("res://assets/ui/icon_trophy.png" if victory else "res://assets/ui/grave.png")
	banner_icon.size = Vector2(46.0, 46.0)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	FontStyles.apply_title(title_label); title_label.add_theme_constant_override("outline_size", 4)
	match outcome:
		"victory":
			var is_sp: bool = bool(_snapshot.get("is_special_ending", false))
			title_label.text = str(_snapshot.get("ending_title", "胜利")) if is_sp else "胜 利"
			title_label.add_theme_font_size_override("font_size", FontStyles.sz(34 if is_sp else 40, 34 if is_sp else 38, 44))
			title_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.36))
		"survival":
			title_label.text = "绝境脱身"; title_label.add_theme_font_size_override("font_size", FontStyles.sz(38, 36, 42))
			title_label.add_theme_color_override("font_color", Color(1.0, 0.76, 0.32))
		"travel_end":
			title_label.text = "旅行终结"; title_label.add_theme_font_size_override("font_size", mini(28, FontStyles.sz(28, 28, 28)))
			title_label.add_theme_color_override("font_color", Color(0.74, 0.84, 1.0))
		_:
			title_label.text = "防线失守"; title_label.add_theme_font_size_override("font_size", FontStyles.sz(38, 36, 42))
			title_label.add_theme_color_override("font_color", Color(0.66, 0.98, 0.42))

	_layout_header_cluster()
	GameOverRenderer.build_summary(self, _snapshot, {"on_open_report": func(sec_name: String) -> void: open_report_modal(sec_name)})
	_layout_action_buttons()

	# MUST run AFTER dynamic nodes are created so SummaryRoot & buttons center symmetrically on mobile
	MobileViewportHelper.attach_centered_layout(self)
	_start_intro_fade()

	var unlocked_ach: Array[String] = MetaProgressionService.consume_pending_unlocks(RunData)
	var custom_slips: Array[Dictionary] = UnlockService.consume_pending_slips()
	if not unlocked_ach.is_empty() or not custom_slips.is_empty():
		UnlockSlipHelper.show_queued_slips(self, unlocked_ach, custom_slips)

	_maybe_play_jingle(outcome == "victory")


func _layout_header_cluster() -> void:
	var show_rat: bool = bool(_snapshot.get("show_rating", false))
	var f_obj: Font = title_label.get_theme_font("font")
	var fsz: int = title_label.get_theme_font_size("font_size")
	var tw: float = maxf(120.0, f_obj.get_string_size(title_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x) if f_obj != null else 180.0
	var pill_w: float = 0.0
	if show_rat:
		var grade_s: String = str(_snapshot.get("grade", "S"))
		_rating_pill = PanelContainer.new()
		_rating_pill.name = "RatingBadge"
		_rating_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.24, 0.16, 0.06, 0.90); sb.border_color = Color(1.0, 0.84, 0.28, 0.95)
		sb.set_border_width_all(2); sb.set_corner_radius_all(8)
		sb.content_margin_left = 10; sb.content_margin_right = 10; sb.content_margin_top = 2; sb.content_margin_bottom = 2
		_rating_pill.add_theme_stylebox_override("panel", sb)
		var rl := Label.new(); rl.text = grade_s
		FontStyles.apply_title(rl)
		rl.add_theme_font_size_override("font_size", FontStyles.sz(22, 22, 26))
		rl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.30))
		rl.add_theme_constant_override("outline_size", 2)
		_rating_pill.add_child(rl)
		add_child(_rating_pill)
		pill_w = maxf(54.0, _rating_pill.get_combined_minimum_size().x)

	var total_w: float = 46.0 + 12.0 + tw + ((12.0 + pill_w) if show_rat else 0.0)
	var start_x: float = (1280.0 - total_w) * 0.5
	banner_icon.position = Vector2(start_x, 22.0)
	title_label.position = Vector2(start_x + 58.0, 18.0)
	title_label.size = Vector2(tw + 8.0, 52.0)
	if _rating_pill != null:
		_rating_pill.position = Vector2(start_x + 58.0 + tw + 12.0, 26.0)
		_rating_pill.size = Vector2(pill_w, 36.0)


func _layout_action_buttons() -> void:
	_report_btn = Button.new(); _report_btn.name = "ViewReportButton"; _report_btn.text = "查看战报"
	_report_btn.process_mode = Node.PROCESS_MODE_ALWAYS; _report_btn.focus_mode = Control.FOCUS_NONE
	_report_btn.add_theme_font_size_override("font_size", FontStyles.sz(19, 20, 24)); _report_btn.add_theme_constant_override("outline_size", 2)
	VisualAssets.apply_stone_button_style(_report_btn); VisualAssets.add_hover_pop(_report_btn, 1.04)
	_report_btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); open_report_modal(""))
	add_child(_report_btn)
	var can_travel: bool = victory and TravelRunService.can_continue_from_victory(RunData)
	var btn_y: float = 626.0; var btn_h: float = 58.0
	if can_travel:
		_continue_btn = Button.new(); _continue_btn.name = "ContinueTravelButton"; _continue_btn.text = "继续旅行"
		_continue_btn.process_mode = Node.PROCESS_MODE_ALWAYS; _continue_btn.focus_mode = Control.FOCUS_NONE
		_continue_btn.add_theme_font_size_override("font_size", FontStyles.sz(21, 22, 26)); _continue_btn.add_theme_constant_override("outline_size", 3)
		VisualAssets.apply_cta_button_style(_continue_btn); VisualAssets.add_hover_pop(_continue_btn, 1.05)
		_continue_btn.pressed.connect(_on_continue_travel_pressed); add_child(_continue_btn)
		VisualAssets.apply_stone_button_style(restart_button); VisualAssets.apply_stone_button_style(main_menu_button)
		restart_button.text = "再来一局"; main_menu_button.text = "主菜单"
		restart_button.add_theme_font_size_override("font_size", FontStyles.sz(18, 20, 22)); main_menu_button.add_theme_font_size_override("font_size", FontStyles.sz(18, 20, 22))
		var gap: float = 18.0; var x0: float = (1280.0 - (172.0 + 212.0 + 172.0 + 160.0 + gap * 3.0)) * 0.5
		_report_btn.position = Vector2(x0, btn_y); _report_btn.size = Vector2(172.0, btn_h)
		_continue_btn.position = Vector2(x0 + 172.0 + gap, btn_y); _continue_btn.size = Vector2(212.0, btn_h)
		restart_button.position = Vector2(x0 + 384.0 + gap * 2.0, btn_y); restart_button.size = Vector2(172.0, btn_h)
		main_menu_button.position = Vector2(x0 + 556.0 + gap * 3.0, btn_y); main_menu_button.size = Vector2(160.0, btn_h)
	else:
		VisualAssets.apply_cta_button_style(restart_button); VisualAssets.apply_stone_button_style(main_menu_button)
		restart_button.text = "再来一局"; main_menu_button.text = "返回主菜单"
		restart_button.add_theme_font_size_override("font_size", FontStyles.sz(21, 22, 26)); main_menu_button.add_theme_font_size_override("font_size", FontStyles.sz(19, 20, 24))
		var gap2: float = 24.0; var x1: float = (1280.0 - (200.0 + 232.0 + 200.0 + gap2 * 2.0)) * 0.5
		_report_btn.position = Vector2(x1, btn_y); _report_btn.size = Vector2(200.0, btn_h)
		restart_button.position = Vector2(x1 + 200.0 + gap2, btn_y); restart_button.size = Vector2(232.0, btn_h)
		main_menu_button.position = Vector2(x1 + 432.0 + gap2 * 2.0, btn_y); main_menu_button.size = Vector2(200.0, btn_h)
	VisualAssets.add_hover_pop(restart_button, 1.04); VisualAssets.add_hover_pop(main_menu_button, 1.04)


func _start_intro_fade() -> void:
	var targets: Array[CanvasItem] = [banner_icon, title_label, restart_button, main_menu_button]
	if _rating_pill != null: targets.append(_rating_pill)
	if _report_btn != null: targets.append(_report_btn)
	if _continue_btn != null: targets.append(_continue_btn)
	var sum_root: CanvasItem = get_node_or_null("SummaryRoot") as CanvasItem
	if sum_root != null: targets.append(sum_root)
	for ci: CanvasItem in targets: ci.modulate.a = 0.0

	_intro_blocker = Control.new()
	_intro_blocker.name = "IntroSkipBlocker"
	_intro_blocker.set_anchors_preset(Control.PRESET_FULL_RECT)
	_intro_blocker.mouse_filter = Control.MOUSE_FILTER_STOP
	_intro_blocker.z_index = 90
	_intro_blocker.process_mode = Node.PROCESS_MODE_ALWAYS
	_intro_blocker.gui_input.connect(func(ev: InputEvent) -> void:
		if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed):
			_intro_blocker.accept_event()
			finish_intro_immediately()
	)
	add_child(_intro_blocker)

	_intro_tw = create_tween()
	_intro_tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_intro_tw.set_ignore_time_scale(true)
	for ci: CanvasItem in targets:
		_intro_tw.parallel().tween_property(ci, "modulate:a", 1.0, 0.45)
	_intro_tw.finished.connect(finish_intro_immediately)


func finish_intro_immediately() -> void:
	if _intro_tw != null and is_instance_valid(_intro_tw):
		_intro_tw.kill(); _intro_tw = null
	var sum_root: CanvasItem = get_node_or_null("SummaryRoot") as CanvasItem
	for ci: CanvasItem in [banner_icon, title_label, _rating_pill, sum_root, _report_btn, _continue_btn, restart_button, main_menu_button]:
		if ci != null and is_instance_valid(ci): ci.modulate.a = 1.0
	if _intro_blocker != null and is_instance_valid(_intro_blocker):
		_intro_blocker.queue_free(); _intro_blocker = null


func open_report_modal(scroll_target: String = "") -> Control:
	return GameOverReportModal.open(self, _snapshot, scroll_target)


func _maybe_play_jingle(is_win: bool) -> void:
	var skip: bool = false
	if RunData.has_meta("_go_jingle_played_ms"):
		var last_ms: int = int(RunData.get_meta("_go_jingle_played_ms", 0))
		RunData.remove_meta("_go_jingle_played_ms")
		if Time.get_ticks_msec() - last_ms <= 6000:
			skip = true
	if not skip:
		Sfx.jingle("final_victory" if is_win else "defeat")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_handle_back_action()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _handle_back_action():
			get_viewport().set_input_as_handled()


func _handle_back_action() -> bool:
	for n_name: String in ["UnlockSlipLayer", "LeaveTravelConfirmModal", "GameOverReportModal", "GameOverPopover"]:
		var n: Node = get_node_or_null(n_name)
		if n != null and is_instance_valid(n) and not n.is_queued_for_deletion():
			MobileViewportHelper.mark_back_consumed()
			n.queue_free()
			return true
	return false


func _on_continue_travel_pressed() -> void:
	Sfx.play("ui_click", 0.04)
	FactorComposer.clear_all_time_scale_factors(); FactorComposer.clear_all_pause_factors(get_tree())
	if TravelRunService.enter_from_victory(RunData):
		get_tree().change_scene_to_file("res://scenes/ui/travel_hub.tscn")
		_dismiss_overlay()


func _dismiss_overlay() -> void:
	var p: Node = get_parent()
	if p is CanvasLayer and p.name == "GameOverLayer": p.queue_free()
	else: queue_free()


func _execute_restart() -> void:
	FactorComposer.clear_all_time_scale_factors(); FactorComposer.clear_all_pause_factors(get_tree())
	RunData.reset_run()
	get_tree().change_scene_to_file("res://scenes/hero_select.tscn")
	_dismiss_overlay()


func _execute_main_menu() -> void:
	FactorComposer.clear_all_time_scale_factors(); FactorComposer.clear_all_pause_factors(get_tree())
	RunData.reset_run()
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	_dismiss_overlay()


func _on_restart_pressed() -> void:
	Sfx.play("ui_click", 0.04)
	if victory and TravelRunService.can_continue_from_victory(RunData):
		GameOverPopoverHelper.open_leave_travel_confirm(self, _execute_restart)
	else:
		_execute_restart()


func _on_main_menu_pressed() -> void:
	Sfx.play("ui_click", 0.04)
	if victory and TravelRunService.can_continue_from_victory(RunData):
		GameOverPopoverHelper.open_leave_travel_confirm(self, _execute_main_menu)
	else:
		_execute_main_menu()
