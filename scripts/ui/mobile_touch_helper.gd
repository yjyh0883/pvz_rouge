extends RefCounted
class_name MobileTouchHelper



const DRAG_MIN_PX: = 28.0

static var _drag_kind: String = ""
static var _drag_slot: int = -1
static var _drag_origin_px: Vector2 = Vector2.ZERO
static var _drag_active: bool = false


static func reset_drag() -> void :
	_drag_kind = ""
	_drag_slot = -1
	_drag_origin_px = Vector2.ZERO
	_drag_active = false


static func is_dragging() -> bool:
	return _drag_active and _drag_kind != ""


static func begin_card_drag(slot_idx: int, screen_pos: Vector2) -> void :
	_drag_kind = "card"
	_drag_slot = slot_idx
	_drag_origin_px = screen_pos
	_drag_active = true


static func begin_shovel_drag(screen_pos: Vector2) -> void :
	_drag_kind = "shovel"
	_drag_slot = -1
	_drag_origin_px = screen_pos
	_drag_active = true


static func adjust_pointer_pos(raw_pos: Vector2, preview: Node) -> Vector2:
	if PlatformProfile.is_mobile() and preview != null and (is_dragging() or bool(preview.get("_glove_pressed_to_pick"))):
		return raw_pos + PlatformProfile.get_drag_finger_offset()
	return raw_pos


static func handle_input_release(preview: Node2D, event: InputEvent) -> bool:
	if not _drag_active or preview == null:
		return false
	var is_mouse_rel: = (event is InputEventMouseButton and not (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT)
	var is_touch_rel: = (event is InputEventScreenTouch and not (event as InputEventScreenTouch).pressed and (event as InputEventScreenTouch).index == 0)
	if not is_mouse_rel and not is_touch_rel:
		return false
	var gm: = preview.get("game_manager") as GameManager
	var screen_pos: Vector2 = (event as InputEventScreenTouch).position if is_touch_rel else preview.get_viewport().get_mouse_position()
	var world_pos: Vector2 = (preview.get_canvas_transform().affine_inverse() * screen_pos) if is_touch_rel else preview.get_global_mouse_position()
	if handle_release(gm, world_pos, Callable(preview, "_is_in_lawn"), screen_pos):
		preview.get_viewport().set_input_as_handled()
		return true
	return false


static func handle_release(gm: GameManager, raw_pos: Vector2, is_in_lawn_fn: Callable, release_vp_pos: Vector2 = Vector2(INF, INF)) -> bool:
	if not _drag_active:
		return false
	var kind: = _drag_kind
	var slot: = _drag_slot
	var origin: = _drag_origin_px
	reset_drag()
	if gm == null or gm.grid_manager == null:
		return false
	var eff_pos: = raw_pos + (PlatformProfile.get_drag_finger_offset() if PlatformProfile.is_mobile() else Vector2.ZERO)
	var cmp_pos: = release_vp_pos if release_vp_pos.is_finite() else raw_pos
	if cmp_pos.distance_to(origin) <= DRAG_MIN_PX or not bool(is_in_lawn_fn.call(eff_pos)):
		return false
	var gpos: Vector2i = gm.grid_manager.world_to_grid(eff_pos)
	if kind == "card" and slot >= 0:
		gm.try_place_selected_at(gpos, slot)
		return true
	if kind == "shovel":
		gm.shovel_plant_at(gpos)
		return true
	return false


static func has_active_tool(hud: HUD) -> bool:
	if hud == null:
		return false
	var gm: = hud.game_manager
	var has_tac: = gm != null and gm.tactical_controller != null and (gm.tactical_controller.glove_mode or gm.tactical_controller.focus_mode)
	var has_zen: = gm != null and gm.zen_tool_controller != null and gm.zen_tool_controller.active_tool != ""
	var has_conv: = hud.is_conveyor_active() and hud.conveyor_bar != null and hud.conveyor_bar.selected_index >= 0
	var sh_on: = hud.shovel_border != null and hud.shovel_border.visible
	return hud.selected_slot >= 0 or sh_on or has_tac or has_zen or has_conv


static func handle_hud_back(hud: HUD) -> bool:
	if hud == null:
		return false
	if MobileViewportHelper.is_back_consumed_this_frame():
		return true
	var root: = hud.get_tree().root if hud.get_tree() != null else null
	if root != null:
		var da: = root.get_node_or_null("DisplayAdaptOverlay") as CanvasLayer
		if da != null and is_instance_valid(da) and not da.is_queued_for_deletion():
			MobileViewportHelper.mark_back_consumed()
			da.queue_free()
			return true
	if hud.settings_menu != null and is_instance_valid(hud.settings_menu) and hud.settings_menu.visible:
		MobileViewportHelper.mark_back_consumed()
		hud.settings_menu.hide_menu()
		return true
	if hud.pause_menu != null and is_instance_valid(hud.pause_menu) and hud.pause_menu.visible:
		MobileViewportHelper.mark_back_consumed()
		hud.pause_menu.hide_menu()
		return true
	if has_active_tool(hud):
		MobileViewportHelper.mark_back_consumed()
		if hud.game_manager:
			hud.game_manager.cancel_active_tool()
		return true
	MobileViewportHelper.mark_back_consumed()
	hud._toggle_settings()
	return true


static func sync_mobile_cancel_btn(hud: HUD) -> void :
	if hud == null:
		return
	var btn: = hud.get_node_or_null("MobileCancelBtn") as Button
	if btn == null:
		return
	btn.visible = PlatformProfile.is_mobile() and has_active_tool(hud)
