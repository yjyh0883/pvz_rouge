extends RefCounted
class_name ChaosShovelHelper

## 赌狗大脑（chaos_seed）盲盒铲子升级辅助（筹码铲 Lv.2 / 改命金铲 Lv.3，零 Autoload 静态引用）

const MAX_CHIPS: int = 3
const CHIP_MIN_ALIVE_MS: int = 8000
const LUCKY_MIN_ALIVE_MS: int = 15000
const LUCKY_DURATION_MS: int = 8000
const CHIP_MIRACLE_LV2: float = 0.12
const CHIP_MIRACLE_LV3: float = 0.18
const LUCKY_MIN_UP: int = 25
const LUCKY_MAX_UP: int = 75
const LUCKY_EXTRA_BUFF_PCT: float = 0.10
const META_LUCKY_BONUS: StringName = &"chaos_lucky_bonus"
const LUCKY_FX_NAME: String = "ChaosLuckyFertileFx"

const CHAOS_SHOVEL_CATALOG: Dictionary = {
	2: {
		"name": "筹码铲",
		"desc": "常规返阳 35%；铲满血或存活≥8s 盲盒攒筹码(上限3)，下次开盒每层奇迹+12%且保底原价",
		"cost": 55,
		"refund": 0.35,
	},
	3: {
		"name": "改命金铲",
		"desc": "常规返阳 55%；筹码每层奇迹+18%(满3层必+1阶)；铲满血且存活≥15s 盲盒留8s幸运沃土(下株+25~+75☀且强化+10%)",
		"cost": 95,
		"refund": 0.55,
	},
}

static var _chips: int = 0
static var _lucky_cells: Dictionary = {}


static func _rd(rd: Node = null) -> Node:
	if rd != null:
		return rd
	var ml: SceneTree = Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("RunData") if (ml != null and ml.root != null) else null


static func reset_battle_state() -> void:
	_chips = 0
	_lucky_cells.clear()


static func is_chaos_brain(rd: Node = null) -> bool:
	return BrainTraitService.get_active_brain_id(_rd(rd)) == "chaos_seed"


static func get_shovel_upgrade_override(next_lv: int, rd: Node = null) -> Dictionary:
	if is_chaos_brain(rd) and CHAOS_SHOVEL_CATALOG.has(next_lv):
		return (CHAOS_SHOVEL_CATALOG[next_lv] as Dictionary).duplicate(true)
	return {}


static func get_chips() -> int:
	return _chips


static func has_lucky_cell(gp: Vector2i) -> bool:
	return int(_lucky_cells.get(gp, -1)) > BattleClock.now_ms()


static func should_show_bet_locked_toast(plant: Node, rd: Node = null) -> bool:
	var r: Node = _rd(rd)
	if ToolUpgradeService.is_shovel_blocked_by_relic(r) or LawnPotionService.is_plant_no_refund(plant):
		return false
	if ToolUpgradeService.get_level("shovel", r) >= 2 or ToolUpgradeService.get_shovel_refund_ratio(r) > 0.0:
		return true
	if ItemRelicBonusHelper.has_item(TacticalItemEffects.TROWEL_ID, r) and TacticalItemEffects.is_qualifying_shovel(plant, true):
		return true
	return false


static func _passes_base_chaos_check(plant: Node) -> bool:
	if plant == null or not is_instance_valid(plant):
		return false
	if not bool(plant.get_meta("chaos_morphed", false)):
		return false
	if EnvAdaptItemEffects.is_temp_carrier(plant) or LawnPotionService.is_plant_no_refund(plant):
		return false
	var pd: Resource = plant.get("plant_data") as Resource
	if pd == null or str(pd.get("plant_type")) == "bomber":
		return false
	return true


static func is_chip_eligible(plant: Node) -> bool:
	if not _passes_base_chaos_check(plant):
		return false
	var max_hp: float = float(plant.get("max_effective_health"))
	var cur_hp: float = float(plant.get("current_health"))
	if max_hp > 0.0 and cur_hp >= max_hp - 0.5:
		return true
	var spawn_ms: int = int(plant.get_meta("spawn_ms", BattleClock.now_ms()))
	return (BattleClock.now_ms() - spawn_ms) >= CHIP_MIN_ALIVE_MS


static func is_lucky_fertile_eligible(plant: Node) -> bool:
	if not _passes_base_chaos_check(plant):
		return false
	var max_hp: float = float(plant.get("max_effective_health"))
	var cur_hp: float = float(plant.get("current_health"))
	if max_hp <= 0.0 or cur_hp < max_hp - 0.5:
		return false
	var spawn_ms: int = int(plant.get_meta("spawn_ms", BattleClock.now_ms()))
	return (BattleClock.now_ms() - spawn_ms) >= LUCKY_MIN_ALIVE_MS


static func mark_lucky_cell(gp: Vector2i, grid: Node = null) -> void:
	_lucky_cells[gp] = BattleClock.now_ms() + LUCKY_DURATION_MS
	if grid != null and grid.has_method("get_cell"):
		var cell: Node = grid.call("get_cell", gp.y, gp.x) as Node
		if cell != null and is_instance_valid(cell):
			var old: Node = cell.get_node_or_null(LUCKY_FX_NAME)
			if old != null and is_instance_valid(old):
				old.queue_free()
			var fx: ColorRect = ColorRect.new()
			fx.name = LUCKY_FX_NAME
			fx.position = Vector2(-42.0, -34.0)
			fx.size = Vector2(84.0, 68.0)
			fx.color = Color(0.84, 0.42, 1.0, 0.30)
			fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
			fx.z_index = 1
			cell.add_child(fx)
			var tw: Tween = fx.create_tween()
			tw.tween_property(fx, "color:a", 0.0, float(LUCKY_DURATION_MS) / 1000.0)
			tw.tween_callback(fx.queue_free)


static func _clear_lucky_cell_fx(gp: Vector2i, grid: Node = null) -> void:
	if grid == null or not grid.has_method("get_cell"):
		return
	var cell: Node = grid.call("get_cell", gp.y, gp.x) as Node
	if cell != null and is_instance_valid(cell):
		var old: Node = cell.get_node_or_null(LUCKY_FX_NAME)
		if old != null and is_instance_valid(old):
			old.queue_free()


static func on_chaos_plant_shoveled(gm: Node, plant: Node, gp: Vector2i, rd: Node = null) -> Dictionary:
	var r: Node = _rd(rd)
	var out: Dictionary = {"gained_chip": false, "chips": _chips, "chips_capped": false, "lucky_marked": false}
	if not is_chaos_brain(r) or ToolUpgradeService.is_shovel_blocked_by_relic(r) or EnvAdaptItemEffects.is_temp_carrier(plant) or LawnPotionService.is_plant_no_refund(plant):
		return out
	var lv: int = ToolUpgradeService.get_level("shovel", r)
	if lv >= 2 and is_chip_eligible(plant):
		if _chips < MAX_CHIPS:
			_chips += 1
			out["gained_chip"] = true
			out["chips"] = _chips
		else:
			out["chips_capped"] = true
	if lv >= 3 and is_lucky_fertile_eligible(plant):
		mark_lucky_cell(gp, gm.get("grid_manager") as Node if gm != null else null)
		out["lucky_marked"] = true
	return out


static func format_shovel_toast(chaos_res: Dictionary) -> String:
	var gained: bool = bool(chaos_res.get("gained_chip", false))
	var lucky: bool = bool(chaos_res.get("lucky_marked", false))
	var chips: int = int(chaos_res.get("chips", 0))
	var capped: bool = bool(chaos_res.get("chips_capped", false))
	if gained and lucky:
		return "筹码+1 (%d/%d) · 幸运沃土(8s)" % [chips, MAX_CHIPS]
	if gained:
		return "筹码+1 (%d/%d)" % [chips, MAX_CHIPS]
	if lucky:
		return "赌定离手 · 幸运沃土(8s)"
	if capped:
		return "赌定离手 · 筹码已满(%d/%d)" % [chips, MAX_CHIPS]
	return "赌定离手"


static func consume_for_morph(gp: Vector2i, grid: Node = null, rd: Node = null) -> Dictionary:
	var r: Node = _rd(rd)
	var lv: int = ToolUpgradeService.get_level("shovel", r)
	var chips_used: int = _chips
	_chips = 0
	var miracle_bonus: float = float(chips_used) * (CHIP_MIRACLE_LV3 if lv >= 3 else CHIP_MIRACLE_LV2)
	var floor_protect: bool = chips_used > 0
	var guaranteed_tier_jump: bool = (lv >= 3 and chips_used >= MAX_CHIPS)
	var lucky_tile: bool = has_lucky_cell(gp)
	if lucky_tile:
		_lucky_cells.erase(gp)
		_clear_lucky_cell_fx(gp, grid)
	var extra_buff_pct: float = LUCKY_EXTRA_BUFF_PCT if lucky_tile else 0.0
	return {
		"chips_used": chips_used,
		"miracle_bonus": miracle_bonus,
		"floor_protect": floor_protect,
		"guaranteed_tier_jump": guaranteed_tier_jump,
		"lucky_tile": lucky_tile,
		"extra_buff_pct": extra_buff_pct,
	}


static func format_hud_suffix(rd: Node = null) -> String:
	if is_chaos_brain(rd) and ToolUpgradeService.get_level("shovel", rd) >= 2:
		return " · 筹码 %d/%d" % [_chips, MAX_CHIPS]
	return ""
