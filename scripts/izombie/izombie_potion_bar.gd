extends CanvasLayer
class_name IZombiePotionBar

const SHORTCUTS: Array[Key] = [KEY_Z, KEY_X, KEY_C, KEY_V]
const KEY_LABELS: Array[String] = ["Z", "X", "C", "V"]

var _panel: PanelContainer
var _status: Label
var _slots: Array[Button] = []
var _aim: AimPreview
var _slot: int = -1
var _horizontal: bool = false
var _ui_state: Array = []


func _ready() -> void :
	layer = 19
	_panel = PanelContainer.new()
	_panel.position = Vector2(1090, 110)
	_panel.custom_minimum_size = Vector2(176, 0)
	var panel_style: = StyleBoxFlat.new()
	panel_style.bg_color = Color(0.13, 0.1, 0.19, 0.94)
	panel_style.border_color = Color("8e78af")
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(8)
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		panel_style.set_content_margin(side, 8.0)
	_panel.add_theme_stylebox_override("panel", panel_style)
	add_child(_panel)
	var stack: = VBoxContainer.new()
	stack.add_theme_constant_override("separation", 5)
	_panel.add_child(stack)
	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 14)
	stack.add_child(_status)
	for slot: int in range(4):
		var button: = Button.new()
		button.name = "PotionSlot%d" % (slot + 1)
		button.custom_minimum_size.y = 36
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 14)
		button.toggle_mode = true
		button.expand_icon = true
		VisualAssets.apply_stone_button_style(button)
		button.pressed.connect(_arm.bind(slot))
		stack.add_child(button)
		_slots.append(button)
	_panel.hide()


func _process(_delta: float) -> void :
	var mgr: IZombieGameManager = IZombieMode.get_manager() as IZombieGameManager
	var playing: bool = is_instance_valid(mgr) and mgr.stage_state == IZombieGameManager.StageState.PLAYING
	_panel.visible = playing
	if not playing or not mgr.selected_zombie_id.is_empty() or not IZombiePotionRuntime.can_cast(_slot):
		_slot = -1
	_refresh_slots()
	if _slot < 0:
		if is_instance_valid(_aim): _aim.hide()
		return
	if not is_instance_valid(_aim):
		_aim = AimPreview.new()
		_aim.z_index = 9
		mgr.add_child(_aim)
	_aim.show()
	_aim.update_target(mgr, IZombiePotionRuntime.slot_id(_slot), _horizontal)


func _refresh_slots() -> void :
	var cooldown: int = ceili(IZombiePotionRuntime.remaining_cd)
	var cap: int = IZombiePotionRuntime.get_belt_size()
	var state: Array = [IZombiePotionRuntime.belt.duplicate(), IZombiePotionRuntime.uses, cooldown, _slot, IZombieLabRuntime.potion_limit(), cap]
	if state == _ui_state:
		return
	_ui_state = state
	_status.text = "药剂 %d/%d%s" % [IZombiePotionRuntime.uses, IZombieLabRuntime.potion_limit(), " %ds" % cooldown if cooldown > 0 else ""]
	for slot: int in range(_slots.size()):
		var id: String = IZombiePotionRuntime.slot_id(slot)
		var info: Dictionary = IZombiePotionCatalog.get_offer(id)
		var button: Button = _slots[slot]
		button.visible = slot < cap
		button.text = "%s  [%s]" % [str(info.get("short", "—")), KEY_LABELS[slot]]
		button.icon = LawnPotionVisual.get_bottle_texture(id)
		button.tooltip_text = ""
		button.disabled = not IZombiePotionRuntime.can_cast(slot)
		button.set_pressed_no_signal(slot == _slot)
		button.add_theme_color_override("font_color", info.get("color", Color.WHITE))


func _arm(slot: int) -> void :
	var mgr: IZombieGameManager = IZombieMode.get_manager() as IZombieGameManager
	if not is_instance_valid(mgr) or mgr.stage_state != IZombieGameManager.StageState.PLAYING or not IZombiePotionRuntime.can_cast(slot):
		return
	_slot = -1 if _slot == slot else slot
	_horizontal = false
	mgr.select_card("")
	_refresh_slots()


func _unhandled_input(event: InputEvent) -> void :
	var mgr: IZombieGameManager = IZombieMode.get_manager() as IZombieGameManager
	if not is_instance_valid(mgr) or mgr.stage_state != IZombieGameManager.StageState.PLAYING:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var index: int = SHORTCUTS.find(event.keycode)
		if index >= 0:
			_arm(index)
		elif _slot >= 0 and event.keycode == KEY_ESCAPE:
			_slot = -1
		elif _slot >= 0 and event.keycode == KEY_TAB and IZombiePotionRuntime.slot_id(_slot) == IZombiePotionCatalog.ACID:
			_horizontal = not _horizontal
		else:
			return
	elif event is InputEventMouseButton and event.pressed and _slot >= 0 and mgr.selected_zombie_id.is_empty():
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_slot = -1
		elif event.button_index == MOUSE_BUTTON_LEFT:
			var world_point: Vector2 = mgr.get_canvas_transform().affine_inverse() * event.position
			if IZombiePotionField.cast(mgr, _slot, world_point, _horizontal):
				_slot = -1
		else:
			return
	else:
		return
	_refresh_slots()
	get_viewport().set_input_as_handled()


class AimPreview extends Node2D:
	var _grid: GridManager
	var _cells: Array[Vector2i] = []
	var _targets: Array[Node2D] = []
	var _color: Color = Color.WHITE

	func update_target(mgr: IZombieGameManager, id: String, horizontal: bool) -> void :
		_grid = mgr.grid_manager
		var point: Vector2 = mgr.get_global_mouse_position()
		_cells = IZombiePotionField.area_cells(_grid.world_to_grid(point), id, horizontal) if IZombiePotionField.board_rect(id).has_point(point) else []
		_targets = IZombiePotionField.find_targets(mgr, id, point, horizontal)
		_color = IZombiePotionCatalog.get_offer(id).get("color", Color.WHITE) if not _targets.is_empty() else Color("bd8088")
		queue_redraw()

	func _draw() -> void :
		if not is_instance_valid(_grid):
			return
		for cell: Vector2i in _cells:
			if _grid.get_cell(cell.y, cell.x) == null:
				continue
			var rect: = Rect2(_grid.grid_to_world(cell.y, cell.x) - GridManager.CELL_SIZE * 0.5, GridManager.CELL_SIZE).grow(-3.0)
			draw_rect(rect, Color(_color, 0.19))
			draw_rect(rect, Color(_color, 0.83), false, 2.0)
		for target: Node2D in _targets:
			if is_instance_valid(target):
				draw_arc(target.position, 33.0, 0.0, TAU, 24, _color, 3.0, true)
