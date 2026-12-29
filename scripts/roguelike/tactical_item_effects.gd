extends RefCounted
class_name TacticalItemEffects

## 战术饰品效果辅助（活土移栽铲 / 号角节拍怀表 / 园丁手推车；零 Autoload 静态引用）

const TROWEL_ID := "living_trowel"
const WATCH_ID := "bugle_pocketwatch"
const WHEELBARROW_ID := "zen_wheelbarrow"
const WHEELBARROW_HEAL_RATIO := 0.20
const TROWEL_FERTILE_MS := 8000
const TROWEL_QUAKE_ICD_MS := 4000
const TROWEL_MIN_ALIVE_MS := 10000
const TROWEL_STUN_SEC := 0.65
const TROWEL_STUN_ICD_SEC := 6.0
const TROWEL_KB_PX := 30.0
const TROWEL_REFUND_BONUS := 0.15
const TROWEL_REFUND_CAP := 0.75
const WATCH_TEMPO_MS := 5000
const WATCH_TEMPO_MULT := 1.35
const WATCH_SLOW_AMOUNT := 0.55
const WATCH_SLOW_SEC := 3.0
const WATCH_BITE_CD_MULT := 1.55
const WATCH_CD_REDUCE_SEC := 6.0
const WATCH_EARLY_SUN_BONUS := 15

static var _fertile_cells: Dictionary = {}
static var _trowel_quake_cd_until_ms: int = -1
static var _tempo_boost_until_ms: int = -1


static func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


static func _has(item_id: String, rd: Node = null) -> bool:
	return ItemRelicBonusHelper.has_item(item_id, rd)


static func reset_wave_counters() -> void:
	_fertile_cells.clear()
	_trowel_quake_cd_until_ms = -1
	_tempo_boost_until_ms = -1


static func is_qualifying_shovel(plant: Node, allow_chaos: bool = false) -> bool:
	if plant == null or not is_instance_valid(plant):
		return false
	if not allow_chaos and bool(plant.get_meta("chaos_morphed", false)):
		return false
	var pd: Resource = plant.get("plant_data") as Resource
	if pd == null or str(pd.get("plant_type")) == "bomber":
		return false
	var cur_hp: float = float(plant.get("current_health"))
	var max_hp: float = float(plant.get("max_effective_health"))
	if max_hp > 0.0 and cur_hp >= max_hp - 0.5:
		return true
	var spawn_ms: int = int(plant.get_meta("spawn_ms", BattleClock.now_ms()))
	return (BattleClock.now_ms() - spawn_ms) >= TROWEL_MIN_ALIVE_MS


static func get_shovel_refund_ratio(plant: Node, rd: Node = null) -> float:
	if LawnPotionService.is_plant_no_refund(plant) or ToolUpgradeService.is_shovel_blocked_by_relic(rd):
		return 0.0
	var base: float = BrainTraitService.get_shovel_refund_ratio(rd)
	if _has(TROWEL_ID, rd) and is_qualifying_shovel(plant):
		return minf(TROWEL_REFUND_CAP, base + TROWEL_REFUND_BONUS)
	return base


static func on_plant_shoveled(gm: Node, plant: Node, grid_pos: Vector2i, rd: Node = null) -> bool:
	if gm == null or not _has(TROWEL_ID, rd) or not is_qualifying_shovel(plant, true):
		return false
	_fertile_cells[grid_pos] = BattleClock.now_ms() + TROWEL_FERTILE_MS
	var grid: Node = gm.get("grid_manager") as Node
	if grid != null and grid.has_method("get_cell"):
		var cell: Node = grid.call("get_cell", grid_pos.y, grid_pos.x) as Node
		if cell != null and is_instance_valid(cell):
			_spawn_fertile_marker(cell)
	return true


static func _spawn_fertile_marker(cell: Node) -> void:
	var old: Node = cell.get_node_or_null("FertileMarkFx")
	if old != null and is_instance_valid(old):
		old.queue_free()
	var mark: ColorRect = ColorRect.new()
	mark.name = "FertileMarkFx"
	mark.position = Vector2(-42.0, -34.0)
	mark.size = Vector2(84.0, 68.0)
	mark.color = Color(0.86, 0.68, 0.24, 0.26)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.z_index = 1
	cell.add_child(mark)
	var tw: Tween = mark.create_tween()
	tw.tween_property(mark, "color:a", 0.0, float(TROWEL_FERTILE_MS) / 1000.0)
	tw.tween_callback(mark.queue_free)


static func _clear_fertile_marker(gm: Node, grid_pos: Vector2i) -> void:
	_fertile_cells.erase(grid_pos)
	if gm == null:
		return
	var grid: Node = gm.get("grid_manager") as Node
	if grid != null and grid.has_method("get_cell"):
		var cell: Node = grid.call("get_cell", grid_pos.y, grid_pos.x) as Node
		if cell != null and is_instance_valid(cell):
			var mark: Node = cell.get_node_or_null("FertileMarkFx")
			if mark != null and is_instance_valid(mark):
				mark.queue_free()


static func has_fertile_mark(grid_pos: Vector2i) -> bool:
	return int(_fertile_cells.get(grid_pos, -1)) > BattleClock.now_ms()


static func on_plant_placed(gm: Node, _plant: Node, _plant_pd: Resource, anchor: Vector2i, rd: Node = null) -> int:
	if not _has(TROWEL_ID, rd) or not has_fertile_mark(anchor):
		return 0
	_clear_fertile_marker(gm, anchor)
	return _trigger_root_quake(gm, anchor, false)


static func on_glove_drop(gm: Node, moved_plant: Node, grid_pos: Vector2i, rd: Node = null) -> int:
	_apply_wheelbarrow_drop(gm, moved_plant, rd)
	if not _has(TROWEL_ID, rd):
		return 0
	if has_fertile_mark(grid_pos):
		_clear_fertile_marker(gm, grid_pos)
	return _trigger_root_quake(gm, grid_pos, true)


static func _apply_wheelbarrow_drop(gm: Node, plant: Node, rd: Node = null) -> void:
	if not _has(WHEELBARROW_ID, rd):
		return
	if plant == null or not is_instance_valid(plant) or not bool(plant.get("is_active")):
		return
	if plant.has_method("heal_eco"):
		plant.call("heal_eco", float(plant.get("max_effective_health")) * WHEELBARROW_HEAL_RATIO)
	if gm != null and is_instance_valid(gm):
		FeedbackFX.spawn_floating_text(gm, (plant as Node2D).position + Vector2(0.0, -36.0), "推车护送 +20%", Color(0.62, 1.0, 0.62), 14)


static func _is_underground(zb: Node) -> bool:
	if zb == null:
		return false
	var st: Variant = zb.get("trait_state")
	return st is Dictionary and str((st as Dictionary).get("digger_phase", "")) == "tunnel"


static func _trigger_root_quake(gm: Node, grid_pos: Vector2i, from_glove: bool) -> int:
	var now_ms: int = BattleClock.now_ms()
	if now_ms < _trowel_quake_cd_until_ms:
		return 0
	var tree: SceneTree = _tree()
	if tree == null:
		return 0
	var grid: Node = (gm.get("grid_manager") as Node) if (gm != null and gm.get("grid_manager") != null) else tree.get_first_node_in_group("grid_manager")
	if grid == null or not grid.has_method("grid_to_world"):
		return 0
	_trowel_quake_cd_until_ms = now_ms + TROWEL_QUAKE_ICD_MS
	var wpos: Vector2 = grid.call("grid_to_world", grid_pos.y, grid_pos.x) as Vector2
	var skip_kb: bool = from_glove and BrainTraitService.get_active_brain_id() == "tactician"
	var hit_cnt: int = 0
	for zv in tree.get_nodes_in_group("zombies"):
		var z: Node2D = zv as Node2D
		if z == null or not is_instance_valid(z) or not bool(z.get("is_active")):
			continue
		if _is_underground(z):
			continue
		if not z.has_method("get_row") or int(z.call("get_row")) != grid_pos.y:
			continue
		if z.position.x < wpos.x - 60.0 or z.position.x > wpos.x + 150.0:
			continue
		var zch: Script = load("res://scripts/zombies/zombie_control_helper.gd") as Script
		zch.call("apply_trinket_stun", z, TROWEL_STUN_SEC, "trowel_quake", TROWEL_STUN_ICD_SEC, true)
		if not skip_kb:
			zch.call("apply_controlled_knockback", z, TROWEL_KB_PX)
		hit_cnt += 1
	if gm != null and is_instance_valid(gm):
		FeedbackFX.spawn_ring_burst(gm, wpos, Color(0.86, 0.68, 0.34, 0.9), 88.0, 0.28)
		FeedbackFX.spawn_floating_text(gm, wpos + Vector2(0.0, -42.0), "落根震地!", Color(0.95, 0.80, 0.42), 15)
	Sfx.play("stamp_hit", 0.08, -3.0)
	return hit_cnt


static func on_major_wave_banner(gm: Node, _is_final: bool, rd: Node = null) -> bool:
	if not _has(WATCH_ID, rd):
		return false
	_tempo_boost_until_ms = BattleClock.now_ms() + WATCH_TEMPO_MS
	if gm != null and gm.get("hud") != null:
		var hud: Node = gm.get("hud") as Node
		if hud != null and hud.has_method("show_toast"):
			hud.call("show_toast", "号角节拍！5s内冷却与产阳×1.35", Color(1.0, 0.88, 0.38))
	return true


static func get_tempo_speed_mult(rd: Node = null) -> float:
	if BattleClock.now_ms() < _tempo_boost_until_ms and _has(WATCH_ID, rd):
		return WATCH_TEMPO_MULT
	return 1.0


static func get_bite_cd_mult(zb: Node) -> float:
	if zb != null and is_instance_valid(zb) and int(zb.get_meta("bugle_slow_until_ms", 0)) > BattleClock.now_ms():
		return WATCH_BITE_CD_MULT
	return 1.0


static func on_early_call(gm: Node, _spawner: Node, rd: Node = null) -> Dictionary:
	if not _has(WATCH_ID, rd):
		return {}
	BattleSunService.grant_refund(WATCH_EARLY_SUN_BONUS)
	var tree: SceneTree = _tree()
	var slowed: int = 0
	var slow_until: int = BattleClock.now_ms() + int(round(WATCH_SLOW_SEC * 1000.0))
	if tree != null:
		for zv in tree.get_nodes_in_group("zombies"):
			var z: Node = zv as Node
			if z == null or not is_instance_valid(z) or not bool(z.get("is_active")):
				continue
			if z.has_method("apply_slow"):
				z.call("apply_slow", WATCH_SLOW_AMOUNT, WATCH_SLOW_SEC, "tactical")
			z.set_meta("bugle_slow_until_ms", slow_until)
			slowed += 1
	var reduced_card: Node = _reduce_longest_cooling_card(gm)
	if gm != null and gm.get("hud") != null:
		var hud: Node = gm.get("hud") as Node
		if hud != null and hud.has_method("show_toast"):
			hud.call("show_toast", "号角抢拍！残怪迟缓3s · 卡槽-6s · +15☀", Color(1.0, 0.88, 0.38))
	Sfx.play("card_ready", 0.04, -3.0)
	return {"sun": WATCH_EARLY_SUN_BONUS, "slowed": slowed, "reduced_card": reduced_card}


static func _reduce_longest_cooling_card(gm: Node) -> Node:
	if gm == null:
		return null
	var hud: Node = gm.get("hud") as Node
	var cards_v: Variant = hud.get("plant_cards") if hud != null else null
	if not (cards_v is Array):
		return null
	var best_ge4: Node = null
	var best_ge4_rem: float = -1.0
	var best_any: Node = null
	var best_any_rem: float = -1.0
	for cv in (cards_v as Array):
		var c: Node = cv as Node
		if c == null or not is_instance_valid(c) or not bool(c.get("is_on_cooldown")):
			continue
		var rem: float = float(c.get("cooldown_remaining"))
		if rem >= 4.0 and rem > best_ge4_rem:
			best_ge4_rem = rem
			best_ge4 = c
		if rem > 0.0 and rem > best_any_rem:
			best_any_rem = rem
			best_any = c
	var target: Node = best_ge4 if best_ge4 != null else best_any
	if target != null:
		var new_rem: float = maxf(0.01, float(target.get("cooldown_remaining")) - WATCH_CD_REDUCE_SEC)
		target.set("cooldown_remaining", new_rem)
	return target
