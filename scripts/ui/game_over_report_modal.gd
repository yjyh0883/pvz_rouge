extends Control
class_name GameOverReportModal

## 终局结算独立战报弹窗（直接复用 RunHistoryDetailHelper，支持触控滚动与返回键优先关闭）

var _scroll: ScrollContainer = null
var _content_vb: VBoxContainer = null
var _board: Panel = null


static func open(host: Control, snapshot: Dictionary, scroll_target: String = "", on_copy_seed: Callable = Callable()) -> GameOverReportModal:
	if host == null or not is_instance_valid(host):
		return null
	var old: Node = host.get_node_or_null("GameOverReportModal")
	if old != null and is_instance_valid(old):
		old.queue_free()
	var modal := GameOverReportModal.new()
	modal.name = "GameOverReportModal"
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.add_child(modal)
	modal.setup(snapshot, scroll_target, on_copy_seed)
	return modal


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	Pvz1UiStyle.mark_dismissible_modal(self)

	var dim := ColorRect.new()
	dim.name = "DimOverlay"
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.02, 0.02, 0.78)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(ev: InputEvent) -> void:
		if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed):
			dim.accept_event()
			close_modal()
	)
	add_child(dim)

	_board = Panel.new()
	_board.name = "ReportBoard"
	_board.position = Vector2(96, 30)
	_board.size = Vector2(1088, 660)
	_board.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_board(Pvz1UiStyle.WOOD_BG, Pvz1UiStyle.WOOD_RIM, 10))
	add_child(_board)

	var title := Pvz1UiStyle.make_wood_label("完整战报", 22, 24, Pvz1UiStyle.GOLD_TEXT, true, false, HORIZONTAL_ALIGNMENT_LEFT)
	title.position = Vector2(22, 10); title.size = Vector2(400, 38)
	_board.add_child(title)

	var close_btn := Pvz1UiStyle.make_close_button(_board, Vector2(1028, 8), close_modal, 46.0)
	close_btn.name = "CloseReportButton"

	var paper := Panel.new()
	paper.position = Vector2(16, 58); paper.size = Vector2(1056, 530)
	paper.add_theme_stylebox_override("panel", Pvz1UiStyle.make_paper_panel())
	_board.add_child(paper)

	_scroll = ScrollContainer.new()
	_scroll.name = "ReportScroll"
	_scroll.position = Vector2(10, 10); _scroll.size = Vector2(1036, 510)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	paper.add_child(_scroll)
	TouchScrollGestureController.attach(_scroll)

	_content_vb = VBoxContainer.new()
	_content_vb.name = "ReportContent"
	_content_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_vb.add_theme_constant_override("separation", 12)
	_scroll.add_child(_content_vb)

	var back_btn := Button.new()
	back_btn.name = "ReturnSettlementButton"
	back_btn.text = "返回结算"
	back_btn.position = Vector2((1088 - 220) * 0.5, 598); back_btn.size = Vector2(220, 48)
	back_btn.process_mode = Node.PROCESS_MODE_ALWAYS
	back_btn.focus_mode = Control.FOCUS_NONE
	back_btn.add_theme_font_size_override("font_size", FontStyles.sz(16, 19, 22))
	VisualAssets.apply_stone_button_style(back_btn)
	back_btn.pressed.connect(func() -> void:
		Sfx.play("ui_click", 0.04)
		close_modal()
	)
	_board.add_child(back_btn)
	MobileViewportHelper.attach_centered_layout(self)


func setup(snapshot: Dictionary, scroll_target: String = "", on_copy_seed: Callable = Callable()) -> void:
	if _content_vb == null:
		return
	var cb := {"is_settlement_report": true}
	if on_copy_seed.is_valid():
		cb["on_copy_seed"] = on_copy_seed
	RunHistoryDetailHelper.render_detail(_content_vb, snapshot, cb)
	if scroll_target != "":
		call_deferred("_scroll_to_node_deferred", scroll_target)


func _scroll_to_node_deferred(target_name: String) -> void:
	if not is_instance_valid(self) or _content_vb == null or _scroll == null:
		return
	await get_tree().process_frame
	if not is_instance_valid(self) or _content_vb == null or _scroll == null:
		return
	var target: Node = _content_vb.find_child(target_name, true, false)
	if target is Control:
		var ctrl := target as Control
		var rel_y: float = ctrl.global_position.y - _content_vb.global_position.y
		_scroll.scroll_vertical = maxi(0, int(rel_y - 8.0))


func close_modal() -> void:
	queue_free()
