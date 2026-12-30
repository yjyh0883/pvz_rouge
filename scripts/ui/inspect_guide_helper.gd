extends RefCounted
class_name InspectGuideHelper

## One-time save-scoped long-press onboarding toast for special terrain and lawn potions (zero Autoload static refs).

const GUIDE_HINT_ID: String = "inspect_long_press_guide"
const GUIDE_TOAST_TAG: String = "inspect_guide"
const PENDING_META: StringName = &"_inspect_guide_pending_ms"
const DESKTOP_TEXT: String = "按住鼠标左键，可查看特殊地板和魔药效果"
const MOBILE_TEXT: String = "长按特殊地板或魔药，可查看效果"
const HOLD_SEC: float = 3.0
const START_DELAY_SEC: float = 2.2


static func has_inspectable_objects(grid: GridManager) -> bool:
	if LawnPotionService.count_active() > 0:
		return true
	if grid == null:
		return false
	var frozen_lake: bool = FrozenLakeService.is_active(grid)
	for cell_var: Variant in grid.cells:
		var cell: Cell = cell_var as Cell
		if cell == null:
			continue
		if cell.terrain_type == TerrainRule.TerrainType.GRASS:
			continue
		if cell.terrain_type == TerrainRule.TerrainType.ICE and frozen_lake:
			continue
		return true
	return false


static func get_guide_text() -> String:
	return MOBILE_TEXT if PlatformProfile.is_mobile() else DESKTOP_TEXT


static func try_show_once(hud: Node, grid: GridManager) -> bool:
	if hud == null or not is_instance_valid(hud) or not has_inspectable_objects(grid):
		return false
	if SaveService.has_seen_hint(GUIDE_HINT_ID):
		return false
	SaveService.mark_hint_seen(GUIDE_HINT_ID)
	if DisplayServer.get_name() == "headless" or not hud.is_inside_tree():
		return true
	hud.set_meta(PENDING_META, Time.get_ticks_msec() + int(START_DELAY_SEC * 1000.0))
	return true


static func sync_with_lane(hud: Node, has_right_card: bool, now_ms_override: int = -1) -> void:
	if hud == null or not is_instance_valid(hud):
		return
	if has_right_card:
		BattleToastHelper.dismiss_hud_toast_if_tagged(hud, GUIDE_TOAST_TAG)
		return
	if not hud.has_meta(PENDING_META):
		return
	if not hud.is_inside_tree() or hud.get_tree() == null or hud.get_tree().paused:
		return
	var now_ms: int = now_ms_override if now_ms_override >= 0 else Time.get_ticks_msec()
	if now_ms < int(hud.get_meta(PENDING_META)):
		return
	hud.remove_meta(PENDING_META)
	BattleToastHelper.show_hud_toast(hud, get_guide_text(), Color(0.96, 0.91, 0.62), HOLD_SEC, GUIDE_TOAST_TAG)
