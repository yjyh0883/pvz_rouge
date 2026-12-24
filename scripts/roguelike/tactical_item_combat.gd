extends RefCounted
class_name TacticalItemCombat

## 战斗战术饰品辅助（抛物测距仪 / 草坪引擎徽章 / 磁暴裂甲芯；零 Autoload / ZombieBase 静态引用）

const RF_ID := "parabolic_rangefinder"
const ENGINE_ID := "lawn_engine_badge"
const EMP_ID := "emp_armor_core"
const RF_MIN_TRAVEL_PX := 400.0
const RF_DMG_MULT := 1.14
const RF_RIGHT_HALF_X := 560.0
const RF_SPLASH_MULT := 1.25
const RF_ARMOR_PIERCE := 0.35
const RF_INTERRUPT_TRAITS: Array[String] = ["catapult_siege", "dance_summon", "disco_groove", "gargantuar_smash", "jack_boom", "bone_acolyte"]
const ENGINE_BACKFIRE_CD_MS := 24000
const ENGINE_TRIGGER_MAX_X := 360.0
const ENGINE_HIT_MAX_X := 460.0
const ENGINE_STUN_SEC := 1.25
const ENGINE_KB_PX := 80.0
const ENGINE_BURN_DMG := 25.0
const ENGINE_CHAIN_CAP := 2
const ENGINE_CHAIN_MAX_X := 560.0
const EMP_RADIUS_PX := 135.0
const EMP_VULN_MS := 3500
const EMP_VULN_MULT := 1.15
const EMP_ICD_MS := 1000
const EMP_METAL_IDS: Array[String] = ["bucket", "frost_bucket", "screendoor", "football", "ladder", "jackinthebox", "zomboni", "catapult", "digger", "pogo", "canal_sailor"]
const EMP_METAL_TRAITS: Array[String] = ["ice_crusher", "catapult_siege", "jack_boom", "pogo_bounce", "digger_tunnel", "lightning_rod", "cleanser_monk", "mirror_shield"]
const ZCH_PATH := "res://scripts/zombies/zombie_control_helper.gd"

static var _mower_backfire_cd_ms: Dictionary = {}
static var _mower_chain_procs: int = 0
static var _zch_script: Script = null


static func _tree() -> SceneTree: return Engine.get_main_loop() as SceneTree
static func _has(item_id: String, rd: Node = null) -> bool: return ItemRelicBonusHelper.has_item(item_id, rd)
static func _zch() -> Script:
	if _zch_script == null: _zch_script = load(ZCH_PATH) as Script
	return _zch_script
static func _is_underground(zb: Node) -> bool:
	var st: Variant = zb.get("trait_state") if zb != null else null
	return st is Dictionary and str((st as Dictionary).get("digger_phase", "")) == "tunnel"
static func _is_mower_node(n: Node) -> bool:
	return n != null and is_instance_valid(n) and n.has_method("_sweep_row_zombies") and n.has_method("_activate")
static func _eff_max_hp(zb: Node) -> float:
	if zb == null: return 0.0
	if zb.has_meta("affix_max_hp"): return float(zb.get_meta("affix_max_hp"))
	var zd: Resource = zb.get("zombie_data") as Resource
	return float(zd.get("max_health")) * float(zb.get("custom_hp_mult")) if zd != null else 0.0


static func reset_wave_counters() -> void:
	_mower_backfire_cd_ms.clear()
	_mower_chain_procs = 0


static func get_rangefinder_dmg_mult(proj: Node, rd: Node = null) -> float:
	return RF_DMG_MULT if (proj != null and _has(RF_ID, rd) and float(proj.get("_traveled")) > RF_MIN_TRAVEL_PX) else 1.0


static func prepare_rangefinder_hit(proj: Node, zombie: Node, rd: Node = null) -> bool:
	if proj == null or zombie == null or not is_instance_valid(zombie) or not bool(proj.get("is_lobbed")) or not _has(RF_ID, rd):
		return false
	var z2d: Node2D = zombie as Node2D
	if z2d == null or z2d.position.x < RF_RIGHT_HALF_X:
		return false
	if not bool(proj.get_meta("_rf_splash_scaled", false)) and float(proj.get("splash_radius")) > 0.0:
		proj.set_meta("_rf_splash_scaled", true)
		proj.set("splash_radius", float(proj.get("splash_radius")) * RF_SPLASH_MULT)
	var zd: Resource = zombie.get("zombie_data") as Resource
	var tr: String = str(zd.get("trait_id")) if zd != null else ""
	if float(zombie.get("current_armor_health")) > 0.0 and not (tr in ["shield_front", "ladder_place", "mirror_shield"]):
		zombie.set_meta("_pierce_armor_ratio", maxf(float(zombie.get_meta("_pierce_armor_ratio", 0.0)), RF_ARMOR_PIERCE))
	if (tr in RF_INTERRUPT_TRAITS) or bool(zombie.get("is_boss")):
		_zch().call("apply_trinket_stun", zombie, 0.35, "rangefinder_slam", 4.5, true)
	var parent: Node = proj.get_parent()
	if parent != null and not (zombie.has_method("is_hidden_in_fog") and bool(zombie.call("is_hidden_in_fog"))):
		FeedbackFX.spawn_ring_burst(parent, z2d.position, Color(1.0, 0.84, 0.36, 0.8), 48.0, 0.22)
	return true


static func apply_armor_pierce(zb: Node, res: Dictionary) -> Dictionary:
	if zb == null or not zb.has_meta("_pierce_armor_ratio"): return res
	var ratio: float = float(zb.get_meta("_pierce_armor_ratio", 0.0))
	zb.remove_meta("_pierce_armor_ratio")
	if ratio <= 0.0: return res
	var ad: float = float(res.get("armor_dmg", 0.0))
	var hp: float = float(res.get("hp_dmg", 0.0))
	var pierce: float = ad * clampf(ratio, 0.0, 1.0)
	return {"armor_dmg": ad - pierce, "hp_dmg": hp + pierce}


static func tick_mower_backfire(mower: Node, rd: Node = null) -> bool:
	if mower == null or not is_instance_valid(mower) or bool(mower.get("is_running")) or not _has(ENGINE_ID, rd): return false
	var tree: SceneTree = _tree()
	if tree == null: return false
	var row: int = int(mower.get("row")); var now_ms: int = BattleClock.now_ms()
	if now_ms < int(_mower_backfire_cd_ms.get(row, -1)): return false
	var triggered: bool = false
	for zv in tree.get_nodes_in_group("zombies"):
		var z: Node2D = zv as Node2D
		if z != null and is_instance_valid(z) and bool(z.get("is_active")) and not _is_underground(z) and z.has_method("get_row") and int(z.call("get_row")) == row and z.position.x > 156.0 and z.position.x <= ENGINE_TRIGGER_MAX_X:
			triggered = true; break
	if not triggered: return false
	_mower_backfire_cd_ms[row] = now_ms + ENGINE_BACKFIRE_CD_MS
	var zch: Script = _zch()
	for zv in tree.get_nodes_in_group("zombies"):
		var z2: Node2D = zv as Node2D
		if z2 == null or not is_instance_valid(z2) or not bool(z2.get("is_active")) or _is_underground(z2): continue
		if z2.has_method("get_row") and int(z2.call("get_row")) == row and z2.position.x <= ENGINE_HIT_MAX_X:
			zch.call("apply_trinket_stun", z2, ENGINE_STUN_SEC, "mower_backfire", 5.0, true)
			zch.call("apply_controlled_knockback", z2, ENGINE_KB_PX, false)
			if is_instance_valid(z2) and bool(z2.get("is_active")) and z2.has_method("take_damage"):
				z2.call("take_damage", ENGINE_BURN_DMG, "burn")
	_melt_row_left_ice(tree, row)
	var parent: Node = mower.get_parent()
	if parent != null and mower is Node2D:
		var mpos: Vector2 = (mower as Node2D).position
		FeedbackFX.spawn_ring_burst(parent, mpos + Vector2(36.0, 0.0), Color(1.0, 0.45, 0.14, 0.92), 96.0, 0.28)
		FeedbackFX.spawn_floating_text(parent, mpos + Vector2(28.0, -34.0), "引擎回火!", Color(1.0, 0.56, 0.20), 15)
		FeedbackFX.shake_node(parent as Node2D, 3.8, 0.18)
	Sfx.play("mower_start", 0.12, -4.0)
	return true


static func _melt_row_left_ice(tree: SceneTree, row: int) -> void:
	var grid: Node = tree.get_first_node_in_group("grid_manager")
	if grid == null: return
	for c in range(3):
		var cell: Node = grid.call("get_cell", row, c) as Node if grid.has_method("get_cell") else null
		if cell != null and int(cell.get("terrain_type")) == TerrainRule.TerrainType.ICE:
			cell.call("set_terrain_type", TerrainRule.TerrainType.GRASS)
	var layer: Node = grid.get("ice_trail_layer") as Node
	if layer != null:
		var left_arr: Array = layer.get("row_trail_left_x") as Array
		var right_arr: Array = layer.get("row_trail_right_x") as Array
		if row >= 0 and row < left_arr.size() and float(left_arr[row]) >= 0.0 and float(left_arr[row]) < ENGINE_HIT_MAX_X:
			if ENGINE_HIT_MAX_X < float(right_arr[row]) - 1.0: left_arr[row] = ENGINE_HIT_MAX_X
			else: layer.call("clear_row_trail", row)
			layer.call("mark_dirty")


static func on_mower_launched(gm: Node, launched_row: int, rd: Node = null) -> int:
	if gm == null or not _has(ENGINE_ID, rd) or _mower_chain_procs >= ENGINE_CHAIN_CAP: return 0
	var intact_rows: Dictionary = {}; var intact_mowers: Array[Node2D] = []
	for child in gm.get_children():
		if _is_mower_node(child) and not bool(child.get("is_running")):
			var r: int = int(child.get("row"))
			if r != launched_row: intact_rows[r] = true; intact_mowers.append(child as Node2D)
	if intact_rows.is_empty(): return 0
	_mower_chain_procs += 1
	var tree: SceneTree = _tree()
	if tree != null:
		var grid: Node = tree.get_first_node_in_group("grid_manager")
		if grid != null and grid.has_method("get_all_plants"):
			for pv in (grid.call("get_all_plants") as Array):
				var p: Node = pv as Node
				if p != null and is_instance_valid(p) and bool(p.get("is_active")) and p.get("grid_pos") is Vector2i and intact_rows.has((p.get("grid_pos") as Vector2i).y) and p.has_method("heal_eco"):
					p.call("heal_eco", float(p.get("max_effective_health")) * 0.15)
		var zch: Script = _zch()
		for zv in tree.get_nodes_in_group("zombies"):
			var z: Node2D = zv as Node2D
			if z != null and is_instance_valid(z) and bool(z.get("is_active")) and not _is_underground(z) and z.has_method("get_row") and intact_rows.has(int(z.call("get_row"))) and z.position.x <= ENGINE_CHAIN_MAX_X:
				zch.call("apply_trinket_stun", z, 0.90, "mower_roar", 5.0, true)
	for m in intact_mowers:
		FeedbackFX.spawn_ring_burst(gm, m.position + Vector2(24.0, 0.0), Color(1.0, 0.68, 0.22, 0.85), 68.0, 0.24)
	var hud: Node = gm.get("hud") as Node
	if hud != null and hud.has_method("show_toast"): hud.call("show_toast", "引擎连锁轰鸣！他行植物回血15%", Color(1.0, 0.72, 0.28))
	return intact_rows.size()


static func record_initial_armor(zb: Node) -> void:
	if zb == null or not is_instance_valid(zb): return
	var cur: float = float(zb.get("current_armor_health"))
	if cur > float(zb.get_meta("_emp_orig_armor", 0.0)): zb.set_meta("_emp_orig_armor", cur)


static func get_emp_vuln_mult(zb: Node) -> float:
	return EMP_VULN_MULT if (zb != null and is_instance_valid(zb) and int(zb.get_meta("emp_vuln_until_ms", 0)) > BattleClock.now_ms()) else 1.0


static func is_metal_or_mechanical(zb: Node) -> bool:
	if zb == null or not is_instance_valid(zb): return false
	if float(zb.get("current_armor_health")) > 0.0: return true
	var zd: Resource = zb.get("zombie_data") as Resource
	return zd != null and ((str(zd.get("zombie_id")) in EMP_METAL_IDS) or (str(zd.get("trait_id")) in EMP_METAL_TRAITS))


static func on_armor_broken(zb: Node, rd: Node = null) -> bool:
	if zb == null or not _has(EMP_ID, rd): return false
	var orig: float = maxf(float(zb.get_meta("_emp_orig_armor", 0.0)), float(zb.get_meta("affix_max_armor", 0.0)))
	if orig <= 0.0 and zb.get("zombie_data") != null:
		var zd: Resource = zb.get("zombie_data") as Resource
		orig = float(zd.get("armor_health")) * float(zb.get("custom_hp_mult"))
	return _fire_emp_pulse(zb, orig, false)


static func on_magnet_strip(magnet: Node, target: Node, was_tool_or_jib: bool, rd: Node = null) -> bool:
	if target == null or not _has(EMP_ID, rd): return false
	if magnet != null and is_instance_valid(magnet):
		var dt: float = float(magnet.get("digest_timer"))
		if dt > 0.0: magnet.set("digest_timer", dt * 0.75)
		else: magnet.set_meta("_emp_digest_mult", 0.75)
	return _fire_emp_pulse(target, 250.0 if was_tool_or_jib else maxf(250.0, float(target.get_meta("_emp_orig_armor", 0.0))), false)


static func consume_magnet_cd_mult(magnet: Node) -> float:
	if magnet != null and is_instance_valid(magnet) and magnet.has_meta("_emp_digest_mult"):
		var m: float = float(magnet.get_meta("_emp_digest_mult", 1.0)); magnet.remove_meta("_emp_digest_mult"); return m
	return 1.0


static func on_zombie_hp_damaged(zb: Node, rd: Node = null) -> bool:
	if zb == null or not is_instance_valid(zb) or not bool(zb.get("is_active")) or not _has(EMP_ID, rd) or bool(zb.get_meta("_emp_hp60_done", false)): return false
	if float(zb.get_meta("_emp_orig_armor", 0.0)) > 0.0 or float(zb.get("current_armor_health")) > 0.0 or bool(zb.get("armor_broken")): return false
	var zd: Resource = zb.get("zombie_data") as Resource
	if zd == null: return false
	var max_hp: float = _eff_max_hp(zb)
	if not bool(zb.get("is_boss")) and max_hp < 600.0 and int(zd.get("threat_cost")) < 45: return false
	var cur_hp: float = float(zb.get("current_health"))
	if cur_hp <= 0.0 or cur_hp > max_hp * 0.60: return false
	zb.set_meta("_emp_hp60_done", true)
	return _fire_emp_pulse(zb, 600.0, true)


static func _fire_emp_pulse(epicenter: Node, orig_armor: float, is_fallback: bool) -> bool:
	var e2d: Node2D = epicenter as Node2D; var tree: SceneTree = _tree()
	if e2d == null or tree == null: return false
	var now_ms: int = BattleClock.now_ms()
	if now_ms < int(epicenter.get_meta("_emp_trigger_icd_ms", -99999)): return false
	epicenter.set_meta("_emp_trigger_icd_ms", now_ms + EMP_ICD_MS)
	var base_d: float = 60.0 if is_fallback else minf(110.0, 35.0 + maxf(0.0, orig_armor) * 0.05)
	var final_d: float = base_d * (1.0 + float(StatPipeline.get_total_stats().get("damage_pct", 0.0)))
	var is_low_armor: bool = (not is_fallback) and orig_armor > 0.0 and orig_armor < 200.0
	var epos: Vector2 = e2d.position; var zch: Script = _zch()
	for zv in tree.get_nodes_in_group("zombies"):
		var other: Node2D = zv as Node2D
		if other == null or not is_instance_valid(other) or not bool(other.get("is_active")) or _is_underground(other) or other.position.distance_to(epos) > EMP_RADIUS_PX: continue
		other.set_meta("emp_vuln_until_ms", now_ms + EMP_VULN_MS)
		zch.call("apply_trinket_stun", other, 0.35 if is_low_armor else (1.25 if is_metal_or_mechanical(other) else 0.80), "emp_shock", 6.0, true)
		if is_instance_valid(other) and bool(other.get("is_active")) and other.has_method("take_damage"):
			other.set_meta("_pierce_armor_ratio", 1.0); other.call("take_damage", final_d, "electric")
	var parent: Node = e2d.get_parent()
	if parent != null and not (epicenter.has_method("is_hidden_in_fog") and bool(epicenter.call("is_hidden_in_fog"))):
		FeedbackFX.spawn_ring_burst(parent, epos, Color(0.28, 0.86, 1.0, 0.92), EMP_RADIUS_PX, 0.28)
		FeedbackFX.spawn_floating_text(parent, epos + Vector2(0.0, -56.0), "磁暴EMP!", Color(0.45, 0.92, 1.0), 15)
	Sfx.play("magnet_pull", 0.12, -2.0)
	return true
