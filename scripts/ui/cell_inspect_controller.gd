extends RefCounted
class_name CellInspectController

## 统一格子查看与工具目标高亮控制器（零 Autoload 静态引用）
## - PC 空手停留 0.20s 显示统一详情卡；移动端严禁响应模拟鼠标 hover
## - 双端空手长按 0.35s（普通草地植物亦可启动）；松手移动端保留 2.5s
## - 任何时刻 PlantDetailCard / PotionLabNote / TerrainHintPanel 严格单卡互斥
## - 铲子 / 手套悬停时通过 TintCompositor 高亮实际操作目标层并提亮其血条

const PC_HOVER_DWELL_SEC := 0.20
const MOBILE_RELEASE_KEEP_SEC := 2.5
const TOOL_TINT_KEY := "tool_target"
const SHOVEL_HL_COLOR := Color(1.38, 0.80, 0.72, 1.0)
const GLOVE_HL_COLOR := Color(0.76, 1.32, 1.34, 1.0)

var _hover_cell: Node = null
var _hover_timer: float = 0.0
var _hover_opened_card: bool = false
var _tool_plant: Node = null
var _tool_cell: Node = null
var _lp_was_plant: bool = false


static func dismiss_plant_card_in_hud(hud: Node) -> void:
	var card := CellPlantDetailCard.find_in_hud(hud)
	if card != null and card.visible:
		card.hide_immediate()


static func _dismiss_right_lane_inspect(hud: Node) -> void:
	if hud == null or not is_instance_valid(hud):
		return
	LawnPotionUiHelper.dismiss_potion_note(hud)
	var thp := hud.get("terrain_hint_panel") as Node
	if thp != null and thp.has_method("has_inspect_card") and bool(thp.call("has_inspect_card")):
		thp.call("hide_inspect_card")


func begin_empty_press(lp: Dictionary, gm: Node, gpos: Vector2i, world_pos: Vector2, screen_pos: Vector2) -> void:
	if gm == null:
		return
	var grid := gm.get("grid_manager") as Node
	var hud := gm.get("hud") as Node
	if grid == null or not grid.has_method("get_cell"):
		return
	var cell := grid.call("get_cell", gpos.y, gpos.x) as Node
	var has_plant := CellStackLayoutHelper.has_any_active_plant(cell)
	if has_plant:
		_lp_was_plant = true
		lp["active"] = true
		lp["triggered"] = false
		lp["timer"] = 0.0
		lp["grid_pos"] = gpos
		lp["world"] = grid.call("grid_to_world", gpos.y, gpos.x) as Vector2
		lp["press_px"] = world_pos
		lp["press_scr"] = screen_pos
		lp["is_plant"] = true
		lp["terrain"] = int(cell.get("terrain_type")) if cell != null else 0
		lp["potion_id"] = ""
		lp["potion_puddle"] = false
		# PC 若已因悬停打开同格卡片，按下时直接延长持有，不重复创建/闪烁
		var card := CellPlantDetailCard.find_in_hud(hud)
		if card != null and card.visible and card.get_target_cell() == cell:
			lp["triggered"] = true
			card.extend_hold(true)
		return

	_lp_was_plant = false
	lp["is_plant"] = false
	dismiss_plant_card_in_hud(hud)
	PreviewDrawHelper.begin_long_press(lp, gm, gpos, world_pos)


func cancel_press(lp: Dictionary, gm: Node) -> void:
	var hud := gm.get("hud") as Node if gm != null else null
	if bool(lp.get("is_plant", false)):
		if bool(lp.get("triggered", false)):
			var card := CellPlantDetailCard.find_in_hud(hud)
			if card != null and card.visible:
				if PlatformProfile.is_mobile():
					card.release_after(MOBILE_RELEASE_KEEP_SEC)
				else:
					card.extend_hold(false)
		lp["active"] = false
		lp["triggered"] = false
		lp["timer"] = 0.0
		lp["grid_pos"] = Vector2i(-1, -1)
		lp["is_plant"] = false
		return
	PreviewDrawHelper.cancel_long_press(lp, gm)


func tick_empty_hand(lp: Dictionary, gm: Node, real_dt: float, cur_world: Vector2, hold_dur: float, pressed_override: int = -1) -> void:
	if gm == null:
		return
	var hud := gm.get("hud") as Node
	var card := CellPlantDetailCard.find_in_hud(hud)
	if card != null and card.visible:
		card.tick(real_dt)

	if bool(lp.get("active", false)) and bool(lp.get("is_plant", false)):
		var press_px: Vector2 = lp.get("press_px", Vector2.ZERO)
		var is_held := (pressed_override == 1) if pressed_override >= 0 else Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		var grid := gm.get("grid_manager") as Node
		var left_cell := grid == null or (not RoofLayoutHelper.is_in_lawn_for(grid, cur_world)) or (grid.call("world_to_grid", cur_world) as Vector2i != (lp.get("grid_pos", Vector2i(-1, -1)) as Vector2i))
		if _is_menu_blocking(gm) or (not is_held) or cur_world.distance_to(press_px) > 46.0 or left_cell:
			cancel_press(lp, gm)
			return
		if not bool(lp.get("triggered", false)):
			var t := float(lp.get("timer", 0.0)) + real_dt
			lp["timer"] = t
			if t >= hold_dur:
				lp["triggered"] = true
				var gp := lp.get("grid_pos", Vector2i(-1, -1)) as Vector2i
				var cell := grid.call("get_cell", gp.y, gp.x) as Node
				if CellStackLayoutHelper.has_any_active_plant(cell):
					_dismiss_right_lane_inspect(hud)
					var dc := CellPlantDetailCard.get_or_create(hud, gm)
					if dc != null:
						dc.show_for_cell(gm, cell, true, lp.get("press_scr", Vector2(-1.0, -1.0)) as Vector2)
	else:
		PreviewDrawHelper.tick_long_press(lp, gm, real_dt, cur_world, hold_dur, pressed_override)

	# 移动端严禁响应模拟鼠标 hover
	if PlatformProfile.is_mobile():
		return
	var left_pressed := (pressed_override == 1) if pressed_override >= 0 else Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if left_pressed or _is_menu_blocking(gm):
		_hover_timer = 0.0
		return
	var grid_h := gm.get("grid_manager") as Node
	if grid_h == null or not RoofLayoutHelper.is_in_lawn_for(grid_h, cur_world):
		_reset_hover(hud)
		return
	var hgp := grid_h.call("world_to_grid", cur_world) as Vector2i
	var hcell := grid_h.call("get_cell", hgp.y, hgp.x) as Node
	if not CellStackLayoutHelper.has_any_active_plant(hcell):
		_reset_hover(hud)
		return
	if hcell != _hover_cell:
		_hover_cell = hcell
		_hover_timer = 0.0
		_hover_opened_card = false
		if card != null and card.visible and card.get_target_cell() != hcell:
			card.fade_out(0.12)
	else:
		_hover_timer += real_dt
		if not _hover_opened_card and _hover_timer >= PC_HOVER_DWELL_SEC:
			_hover_opened_card = true
			_dismiss_right_lane_inspect(hud)
			var dc := CellPlantDetailCard.get_or_create(hud, gm)
			if dc != null:
				dc.show_for_cell(gm, hcell, false, Vector2(-1.0, -1.0))


func _reset_hover(hud: Node) -> void:
	_hover_cell = null
	_hover_timer = 0.0
	if _hover_opened_card:
		_hover_opened_card = false
		var card := CellPlantDetailCard.find_in_hud(hud)
		if card != null and card.visible:
			card.fade_out(0.12)


func on_tool_active(gm: Node) -> void:
	var hud := gm.get("hud") as Node if gm != null else null
	_hover_cell = null
	_hover_timer = 0.0
	_hover_opened_card = false
	dismiss_plant_card_in_hud(hud)


func sync_tool_highlight(gm: Node, is_shovel: bool, is_glove: bool, has_picked: bool, hover_in_grid: bool, hover_grid: Vector2i) -> String:
	var target: Node = null
	var target_cell: Node = null
	if gm != null and hover_in_grid and (is_shovel or (is_glove and not has_picked)):
		var grid := gm.get("grid_manager") as Node
		if grid != null and grid.has_method("get_cell"):
			target_cell = grid.call("get_cell", hover_grid.y, hover_grid.x) as Node
			if target_cell != null:
				var cand := CellSlotHelper.get_shovel_target(target_cell)
				if cand != null and is_instance_valid(cand) and bool(cand.get("is_active")):
					if is_shovel or (cand is PlantBase and bool(GloveSwapHelper.can_pick_plant(cand as PlantBase)["ok"])):
						target = cand
	if target != _tool_plant or target_cell != _tool_cell:
		clear_tool_highlight()
		_tool_plant = target
		_tool_cell = target_cell
		if target != null and target.has_method("set_tint_factor"):
			target.call("set_tint_factor", TOOL_TINT_KEY, SHOVEL_HL_COLOR if is_shovel else GLOVE_HL_COLOR)
		if target_cell != null and target != null:
			target_cell.set_meta("_tool_target_plant_id", target.get_instance_id())
			CellStackPlate.sync_cell(target_cell)
	if target == null:
		return ""
	var pd := target.get("plant_data") as PlantData
	return pd.plant_name if pd != null else ""


func clear_tool_highlight() -> void:
	if _tool_plant != null and is_instance_valid(_tool_plant) and _tool_plant.has_method("clear_tint_factor"):
		_tool_plant.call("clear_tint_factor", TOOL_TINT_KEY)
	if _tool_cell != null and is_instance_valid(_tool_cell):
		_tool_cell.remove_meta("_tool_target_plant_id")
		CellStackPlate.sync_cell(_tool_cell)
	_tool_plant = null
	_tool_cell = null


func dispose(gm: Node = null) -> void:
	clear_tool_highlight()
	if gm != null:
		dismiss_plant_card_in_hud(gm.get("hud") as Node)
	_hover_cell = null
	_hover_timer = 0.0
	_hover_opened_card = false


func _is_menu_blocking(gm: Node) -> bool:
	if gm == null or int(gm.get("game_state")) != 1:
		return true
	var tree := gm.get_tree() if gm.is_inside_tree() else null
	if tree != null and tree.paused:
		return true
	var hud := gm.get("hud") as Node
	if hud != null:
		var pm := hud.get("pause_menu") as Control
		if pm != null and is_instance_valid(pm) and pm.visible:
			return true
		var sm := hud.get("settings_menu") as Control
		if sm != null and is_instance_valid(sm) and sm.visible:
			return true
	return false
