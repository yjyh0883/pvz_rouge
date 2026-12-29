extends CanvasLayer
class_name PauseMenu



signal resume_requested
signal restart_requested
signal quit_to_menu_requested
signal keybind_updated

const DEFAULT_PANEL_POS: = Vector2(410.0, 132.0)

@onready var panel: Panel = $Panel
@onready var title_label: Label = $Panel / VBox / TitleLabel
@onready var status_label: Label = $Panel / VBox / StatusLabel
@onready var hint_label: Label = $Panel / VBox / HintLabel
@onready var resume_button: Button = $Panel / ResumeButton

var is_draggable: bool = true
var _dragging: bool = false
var _drag_offset: Vector2 = Vector2.ZERO


static func make_compact_stone_style(
	path: String, 
	cl: int, 
	ct: int, 
	cr: int, 
	cb: int, 
	mod_color: Color = Color.WHITE
) -> StyleBoxTexture:
	var sb: = VisualAssets.make_style_texture(path, 12, 10, 16, 10, cl, ct, cr, cb)
	sb.modulate_color = mod_color
	return sb


static func apply_pvz_stone_button(
	btn: Button, 
	font_col: Color = Color(0.88, 1.0, 0.72), 
	hover_col: Color = Color(1.0, 0.99, 0.74), 
	compact: bool = false
) -> void :
	if btn == null:
		return
	var cl: = 6 if compact else 14
	var cr: = 8 if compact else 16
	var normal: = make_compact_stone_style("res://assets/ui/stone_btn_normal.png", cl, 5, cr, 7)
	var hover: = make_compact_stone_style("res://assets/ui/stone_btn_hover.png", cl, 5, cr, 7, Color(1.12, 1.15, 1.06))
	var pressed: = make_compact_stone_style("res://assets/ui/stone_btn_pressed.png", cl, 7, cr, 5, Color(0.95, 0.96, 0.96))
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", normal)
	btn.add_theme_color_override("font_color", font_col)
	btn.add_theme_color_override("font_hover_color", hover_col)
	btn.add_theme_color_override("font_pressed_color", font_col.darkened(0.14))
	btn.add_theme_color_override("font_outline_color", Color(0.08, 0.12, 0.05))
	btn.add_theme_constant_override("outline_size", 4)
	FontStyles.apply_title(btn)


static func apply_back_to_game_style(btn: Button) -> void :
	PvzOptionsStyleHelper.apply_slab_action_button(btn, Color(0.24, 0.92, 0.16), Color(0.56, 1.0, 0.36))


func _ready() -> void :
	process_mode = Node.PROCESS_MODE_ALWAYS
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	panel.gui_input.connect(_on_panel_gui_input)
	FontStyles.apply_title(title_label)
	FontStyles.apply_title(hint_label)
	apply_back_to_game_style(resume_button)
	resume_button.pressed.connect(_on_resume_pressed)
	MobileViewportHelper.attach_centered_layout(self)
	hide()


func _refresh_status_summary() -> void :
	if status_label == null:
		return
	if RunData == null or RunData.current_map.is_empty():
		status_label.text = ""
		status_label.visible = false
		return
	status_label.visible = true
	status_label.text = "第%d幕 %d/%d" % [
		RunData.current_act, 
		RunData.current_wave, 
		RunData.max_waves, 
	]


func reset_dialog_position() -> void :
	if panel != null:
		panel.set_meta("_mvh_base_pos", DEFAULT_PANEL_POS)
		panel.position = DEFAULT_PANEL_POS + MobileViewportHelper.compute_centered_stage_offset(get_viewport())


func drag_by(delta: Vector2) -> void :
	if not is_draggable or panel == null:
		return
	var vp_size: = get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(1280.0, 720.0)
	var max_pos: = Vector2(maxf(0.0, vp_size.x - panel.size.x), maxf(0.0, vp_size.y - panel.size.y))
	panel.position = (panel.position + delta).clamp(Vector2.ZERO, max_pos)


func _on_panel_gui_input(event: InputEvent) -> void :
	if not is_draggable:
		return
	if event is InputEventMouseButton:
		var mb: = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_dragging = true
				_drag_offset = mb.position
				panel.accept_event()
			else:
				_dragging = false
	elif event is InputEventMouseMotion and _dragging:
		var mm: = event as InputEventMouseMotion
		drag_by(mm.position - _drag_offset)
		panel.accept_event()


func _notification(what: int) -> void :
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and visible:
		hide_menu()


func _unhandled_input(event: InputEvent) -> void :
	if not visible or not (event is InputEventKey and event.pressed and not event.echo):
		return
	var kc: int = (event as InputEventKey).keycode
	if kc == KEY_ESCAPE or kc == SaveService.get_action_keycode("pause"):
		_on_resume_pressed()
		get_viewport().set_input_as_handled()


func show_menu() -> void :
	_dragging = false
	reset_dialog_position()
	_refresh_status_summary()
	Sfx.play("ui_pause", 0.02, -2.0)
	show()
	FactorComposer.set_pause_factor(get_tree(), "pause_menu", true)


func hide_menu() -> void :
	_dragging = false
	FactorComposer.set_pause_factor(get_tree(), "pause_menu", false)
	hide()


func _on_resume_pressed() -> void :
	resume_requested.emit()
	hide_menu()
