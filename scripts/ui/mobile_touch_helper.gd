extends RefCounted
class_name MobileTouchHelper

## 移动端触控交互助手（拖拽种植 / 拖拽铲除 / 手指上偏防遮挡 / 返回键路由 / 取消浮标同步）

const DRAG_MIN_PX := 28.0

static var _drag_kind: String = ""
static var _drag_slot: int = -1
static var _drag_origin_px: Vector2 = Vector2.ZERO
static var _drag_active: bool = false


static func reset_drag() -> void:
	_drag_kind = ""
	_drag_slot = -1
	_drag_origin_px = Vector2.ZERO
	_drag_active = false


static func is_dragging() -> bool:
	return _drag_active and _drag_kind != ""


static func begin_card_drag(slot_idx: int, screen_pos: Vector2) -> void:
	_drag_kind = "card"
	_drag_slot = slot_idx
	_drag_origin_px = screen_pos
	_drag_active = true


static func begin_shovel_drag(screen_pos: Vector2) -> void:
	_drag_kind = "shovel"
	_drag_slot = -1
	_drag_origin_px = screen_pos
	_drag_active = true


static func adjust_pointer_pos(raw_pos: Vector2, preview: Node) -> Vector2:
	if PlatformProfile.is_mobile() and preview != null and (is_dragging() or bool(preview.get("_glove_pressed_to_pick"))):
		return raw_pos + PlatformProfile.get_drag_finger_offset()
	return raw_pos


static func handle_release(gm: GameManager, raw_pos: Vector2, is_in_lawn_fn: Callable) -> bool:
	if not _drag_active:
		return false
	var kind := _drag_kind
	var slot := _drag_slot
	var origin := _drag_origin_px
	reset_drag()
	if gm == null or gm.grid_manager == null:
		return false
	var eff_pos := raw_pos + (PlatformProfile.get_drag_finger_offset() if PlatformProfile.is_mobile() else Vector2.ZERO)
	if raw_pos.distance_to(origin) <= DRAG_MIN_PX or not bool(is_in_lawn_fn.call(eff_pos)):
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
	var gm := hud.game_manager
	var has_tac := gm != null and gm.tactical_controller != null and (gm.tactical_controller.glove_mode or gm.tactical_controller.focus_mode)
	var has_zen := gm != null and gm.zen_tool_controller != null and gm.zen_tool_controller.active_tool != ""
	var has_conv := hud.is_conveyor_active() and hud.conveyor_bar != null and hud.conveyor_bar.selected_index >= 0
	var sh_on := hud.shovel_border != null and hud.shovel_border.visible
	return hud.selected_slot >= 0 or sh_on or has_tac or has_zen or has_conv


static func handle_hud_back(hud: HUD) -> bool:
	if hud == null:
		return false
	if has_active_tool(hud):
		if hud.game_manager:
			hud.game_manager.cancel_active_tool()
		return true
	hud._toggle_settings()
	return true


static func sync_mobile_cancel_btn(hud: HUD) -> void:
	if hud == null:
		return
	var btn := hud.get_node_or_null("MobileCancelBtn") as Button
	if btn == null:
		return
	btn.visible = PlatformProfile.is_mobile() and has_active_tool(hud)
