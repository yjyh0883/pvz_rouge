extends RefCounted
class_name TriggerItemCombat

## Batch 4 触发器饰品战斗结算与视觉反馈（零 Autoload 静态引用）

const NOZZLE_BASE_DMG := 65.0
const NOZZLE_SLOW := 0.30
const NOZZLE_SLOW_SEC := 1.8
const NOZZLE_KB_PX := 24.0

const CLOVER_SUN := 40
const CLOVER_GOLD := 6
const CLOVER_FINAL_CD_REDUCE := 2.0

const TOOLBOX_ID := "dave_toolbox"
const TOOLBOX_HEAL_RATIO := 0.22
const TOOLBOX_CARD_CD_REDUCE := 2.0
const TOOLBOX_TACTICAL_CD_REDUCE := 2.5

const RACK_ICD_MS := 5000
const RACK_CARD_CD_REDUCE := 2.5

const THORNS_ID := "sharp_thorns"
const THORNS_ICD_MS := 4000
const THORNS_RADIUS := 120.0
const THORNS_DMG := 75.0
const THORNS_SLOW := 0.35
const THORNS_SLOW_SEC := 2.0


static func _tree() -> SceneTree:
	var ml: MainLoop = Engine.get_main_loop()
	return ml as SceneTree if ml is SceneTree else null


static func _play_sfx(sfx_id: String, pitch: float = 0.08, vol: float = -4.0) -> void:
	var t: SceneTree = _tree()
	var sfx: Node = t.root.get_node_or_null("Sfx") if (t != null and t.root != null) else null
	if sfx != null and sfx.has_method("play"):
		sfx.call("play", sfx_id, pitch, vol)


static func _toast(gm: Node, msg: String, col: Color) -> void:
	if gm == null:
		return
	var hud: Node = gm.get("hud") as Node
	if hud != null and hud.has_method("show_toast"):
		hud.call("show_toast", msg, col)


static func _reduce_all_cards(gm: Node, sec: float) -> int:
	if gm == null or sec <= 0.0:
		return 0
	var hud: Node = gm.get("hud") as Node
	var cards_v: Variant = hud.get("plant_cards") if hud != null else null
	if not (cards_v is Array):
		return 0
	var affected: int = 0
	for cv: Variant in (cards_v as Array):
		var c: Node = cv as Node
		if c == null or not is_instance_valid(c) or not bool(c.get("is_on_cooldown")):
			continue
		var rem: float = float(c.get("cooldown_remaining"))
		if rem > 0.0:
			c.set("cooldown_remaining", maxf(0.01, rem - sec))
			affected += 1
	return affected


static func _reduce_longest_card(gm: Node, sec: float) -> Node:
	if gm == null or sec <= 0.0:
		return null
	var hud: Node = gm.get("hud") as Node
	var cards_v: Variant = hud.get("plant_cards") if hud != null else null
	if not (cards_v is Array):
		return null
	var best: Node = null
	var best_rem: float = 0.0
	for cv: Variant in (cards_v as Array):
		var c: Node = cv as Node
		if c == null or not is_instance_valid(c) or not bool(c.get("is_on_cooldown")):
			continue
		var rem: float = float(c.get("cooldown_remaining"))
		if rem > best_rem:
			best_rem = rem
			best = c
	if best != null:
		best.set("cooldown_remaining", maxf(0.01, best_rem - sec))
	return best


static func fire_fast_roots_surge(gm: Node, anchor: Vector2i, rebate: int) -> void:
	BattleSunService.grant_refund(rebate)
	if gm != null and is_instance_valid(gm):
		var grid: Node = gm.get("grid_manager") as Node
		if grid != null and grid.has_method("grid_to_world"):
			var wpos: Vector2 = grid.call("grid_to_world", anchor.y, anchor.x) as Vector2
			FeedbackFX.spawn_ring_burst(gm, wpos, Color(0.55, 1.0, 0.42, 0.9), 76.0, 0.28)
			FeedbackFX.spawn_floating_text(gm, wpos + Vector2(0.0, -38.0), "根系疾涌 +%d☀" % rebate, Color(0.75, 1.0, 0.45), 14)
	_play_sfx("sun_collect", 0.06, -4.0)


static func _is_underground(zb: Node) -> bool:
	if zb == null:
		return false
	var st_v: Variant = zb.get("trait_state")
	return st_v is Dictionary and str((st_v as Dictionary).get("digger_phase", "")) == "tunnel"


static func fire_pressure_nozzle_wave(gm: Node, anchor: Vector2i) -> int:
	var t: SceneTree = _tree()
	if t == null:
		return 0
	var dmg_pct: float = clampf(float(StatPipeline.get_total_stats().get("damage_pct", 0.0)), 0.0, 1.5)
	var dmg: float = NOZZLE_BASE_DMG * (1.0 + dmg_pct * 0.4)
	var zch: Script = load("res://scripts/zombies/zombie_control_helper.gd") as Script
	var hits: int = 0
	for zv: Variant in t.get_nodes_in_group("zombies"):
		var z: Node2D = zv as Node2D
		if z == null or not is_instance_valid(z) or not bool(z.get("is_active")) or _is_underground(z):
			continue
		var in_row: bool = ZombossBattleController.matches_row(z, anchor.y) or (z.has_method("get_row") and int(z.call("get_row")) == anchor.y)
		if not in_row:
			continue
		z.call("take_damage", dmg, "normal")
		if is_instance_valid(z) and bool(z.get("is_active")):
			if z.has_method("apply_slow"):
				z.call("apply_slow", NOZZLE_SLOW, NOZZLE_SLOW_SEC, "tactical")
			if zch != null:
				zch.call("apply_controlled_knockback", z, NOZZLE_KB_PX)
		hits += 1
	if gm != null and is_instance_valid(gm):
		var grid: Node = gm.get("grid_manager") as Node
		if grid != null and grid.has_method("grid_to_world"):
			var wpos: Vector2 = grid.call("grid_to_world", anchor.y, anchor.x) as Vector2
			FeedbackFX.spawn_ring_burst(gm, wpos, Color(0.40, 0.85, 1.0, 0.92), 92.0, 0.30)
			FeedbackFX.spawn_floating_text(gm, wpos + Vector2(0.0, -40.0), "高压冲击波!", Color(0.55, 0.92, 1.0), 15)
	_play_sfx("splash", 0.08, -3.0)
	return hits


static func on_major_wave_banner(gm: Node, is_final: bool, rd: Node = null) -> Dictionary:
	if IZombieMode.is_active() or gm == null:
		return {}
	var r: Node = TriggerItemEffects._rd(rd)
	var out: Dictionary = {}
	if ItemRelicBonusHelper.has_item(TriggerItemEffects.CLOVER_ID, r):
		BattleSunService.grant_refund(CLOVER_SUN)
		if r != null and r.has_method("add_gold"):
			r.call("add_gold", CLOVER_GOLD)
		TriggerItemEffects.set_buff_until(TriggerItemEffects.CLOVER_ID, TriggerItemEffects.CLOVER_DUR_MS)
		if is_final:
			_reduce_all_cards(gm, CLOVER_FINAL_CD_REDUCE)
		_toast(gm, "幸运四叶草！+40☀ +6G · 8s暴击+15%", Color(0.60, 1.0, 0.56))
		out["lucky_clover"] = true
	if ItemRelicBonusHelper.has_item(TOOLBOX_ID, r):
		var healed: int = 0
		var grid: Node = gm.get("grid_manager") as Node
		if grid != null and grid.has_method("get_all_plants"):
			for pv: Variant in (grid.call("get_all_plants") as Array):
				var p: Node = pv as Node
				if p != null and is_instance_valid(p) and bool(p.get("is_active")) and p.has_method("heal_eco"):
					p.call("heal_eco", float(p.get("max_effective_health")) * TOOLBOX_HEAL_RATIO)
					healed += 1
		_reduce_all_cards(gm, TOOLBOX_CARD_CD_REDUCE)
		var tc: Node = gm.get("tactical_controller") as Node
		if tc != null and is_instance_valid(tc):
			tc.set("glove_cd", maxf(0.0, float(tc.get("glove_cd")) - TOOLBOX_TACTICAL_CD_REDUCE))
			tc.set("bt_cd", maxf(0.0, float(tc.get("bt_cd")) - TOOLBOX_TACTICAL_CD_REDUCE))
		_toast(gm, "战备腰带整备！全队回血22% · 卡槽与战术缩冷", Color(0.98, 0.88, 0.42))
		out["dave_toolbox"] = true
		out["healed"] = healed
	return out


static func on_tactical_action(gm: Node, _action_kind: String, rd: Node = null) -> bool:
	if IZombieMode.is_active() or gm == null or not ItemRelicBonusHelper.has_item(TriggerItemEffects.RACK_ID, rd):
		return false
	if not TriggerItemEffects.is_icd_ready(TriggerItemEffects.RACK_ID):
		return false
	TriggerItemEffects.stamp_icd(TriggerItemEffects.RACK_ID, RACK_ICD_MS)
	TriggerItemEffects.set_buff_until(TriggerItemEffects.RACK_ID, TriggerItemEffects.RACK_DUR_MS)
	_reduce_longest_card(gm, RACK_CARD_CD_REDUCE)
	_toast(gm, "战术卡架齐射！5s伤+16%/速+12% · 最长卡-2.5s", Color(1.0, 0.80, 0.38))
	return true


static func on_plant_died(plant: Node, by_combat: bool, rd: Node = null) -> int:
	if not by_combat or IZombieMode.is_active() or plant == null or not is_instance_valid(plant):
		return 0
	if not ItemRelicBonusHelper.has_item(THORNS_ID, rd):
		return 0
	var pd: Resource = plant.get("plant_data") as Resource
	if pd != null and str(pd.get("plant_type")) == "bomber":
		return 0
	if not TriggerItemEffects.is_icd_ready(THORNS_ID):
		return 0
	var p2d: Node2D = plant as Node2D
	var t: SceneTree = _tree()
	if p2d == null or t == null:
		return 0
	TriggerItemEffects.stamp_icd(THORNS_ID, THORNS_ICD_MS)
	var hits: int = 0
	for zv: Variant in t.get_nodes_in_group("zombies"):
		var z: Node2D = zv as Node2D
		if z == null or not is_instance_valid(z) or not bool(z.get("is_active")):
			continue
		if z.position.distance_to(p2d.position) <= THORNS_RADIUS:
			z.call("take_damage", THORNS_DMG, "normal")
			if is_instance_valid(z) and bool(z.get("is_active")) and z.has_method("apply_slow"):
				z.call("apply_slow", THORNS_SLOW, THORNS_SLOW_SEC, "tactical")
			hits += 1
	var pnode: Node = plant.get_parent()
	if pnode != null:
		FeedbackFX.spawn_ring_burst(pnode, p2d.position, Color(0.95, 0.45, 0.30, 0.90), THORNS_RADIUS, 0.28)
		FeedbackFX.spawn_floating_text(pnode, p2d.position + Vector2(0.0, -34.0), "荆棘爆刺 75", Color(1.0, 0.58, 0.38), 14)
	_play_sfx("cherry_boom", 0.14, -6.0)
	return hits
