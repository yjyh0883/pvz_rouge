extends RefCounted
class_name LawnPotionPlantFx

## 草坪邪恶药水被植物（基础阳光 >= 75）强行吸收后的「短益长弊」效果管线（零 Autoload 静态引用）

const META_POISONED: StringName = &"lawn_potion_debuff"
const META_RAGE_UNTIL_MS: StringName = &"lawn_potion_rage_until_ms"
const META_CLOAK_UNTIL_MS: StringName = &"lawn_potion_cloak_until_ms"
const META_BONE_SHIELD: StringName = &"lawn_potion_bone_shield"
const META_DOT_ACCUM: StringName = &"lawn_potion_dot_accum"
const META_CATALYST_END_MS: StringName = &"lawn_potion_catalyst_end_ms"

const RAGE_BOOST_MS: int = 4000
const CLOAK_IMMUNE_MS: int = 4000
const BONE_GEL_SHIELD_HP: float = 180.0
const CATALYST_BACKFIRE_SEC: float = 5.0


static func apply_absorbed_effect(plant: Node, pid: String) -> void:
	if plant == null or not is_instance_valid(plant):
		return
	var now_ms: int = BattleClock.now_ms()
	match pid:
		IZombiePotionCatalog.RAGE:
			plant.set_meta(META_RAGE_UNTIL_MS, now_ms + RAGE_BOOST_MS)
			plant.set_meta(META_DOT_ACCUM, 0.0)
		IZombiePotionCatalog.GEL:
			plant.set_meta(META_BONE_SHIELD, LawnPotionScalingHelper.compute_plant_gel_shield(plant))
		IZombiePotionCatalog.CLOAK:
			plant.set_meta(META_CLOAK_UNTIL_MS, now_ms + CLOAK_IMMUNE_MS)
		IZombiePotionCatalog.CATALYST:
			plant.set_meta(META_CATALYST_END_MS, now_ms + int(CATALYST_BACKFIRE_SEC * 1000.0))
			if plant.is_inside_tree():
				var refund: int = LawnPotionScalingHelper.compute_plant_catalyst_refund(plant)
				if refund > 0:
					BattleSunService.grant_refund(refund)
				var tw: Tween = plant.create_tween()
				tw.tween_interval(CATALYST_BACKFIRE_SEC)
				tw.tween_callback(func() -> void:
					if is_instance_valid(plant) and bool(plant.get("is_active")):
						trigger_catalyst_backfire(plant)
				)
	refresh_absorbed_tint(plant)


# Restore the same subtle sickly factor + layered hazard FX after growth or
# sprite reinitialization, without granting another dose.
static func refresh_absorbed_tint(plant: Node) -> void:
	if not is_instance_valid(plant) or not plant.has_meta(META_POISONED):
		return
	var tc: TintCompositor = plant.get("tint_comp") as TintCompositor
	var sp: CanvasItem = plant.get("anim_sprite") as CanvasItem
	var pid: String = str(plant.get_meta(META_POISONED, ""))
	if tc != null and sp != null:
		var colors := {
			IZombiePotionCatalog.RAGE: Color(1.12, 0.86, 0.82, 1.0),
			IZombiePotionCatalog.GEL: Color(0.86, 0.98, 0.95, 1.0),
			IZombiePotionCatalog.CLOAK: Color(0.92, 0.84, 1.06, 1.0),
			IZombiePotionCatalog.CATALYST: Color(1.06, 0.96, 0.78, 1.0),
		}
		tc.set_factor("lawn_potion", colors.get(pid, Color.WHITE), sp)
	LawnPotionPlantVisual.attach_or_sync(plant)


static func get_plant_potion_status_text(plant: Node) -> String:
	if plant == null or not is_instance_valid(plant) or not plant.has_meta(META_POISONED):
		return ""
	var pid: String = str(plant.get_meta(META_POISONED, ""))
	var now_ms: int = BattleClock.now_ms()
	match pid:
		IZombiePotionCatalog.RAGE:
			return "肾上腺·狂热" if now_ms < int(plant.get_meta(META_RAGE_UNTIL_MS, 0)) else "肾上腺·流血"
		IZombiePotionCatalog.GEL:
			var sh: float = float(plant.get_meta(META_BONE_SHIELD, 0.0))
			return "骨胶盾 %d" % int(ceilf(sh)) if sh > 0.0 else "骨胶·禁移"
		IZombiePotionCatalog.CLOAK:
			return "隐雾·免远程" if now_ms < int(plant.get_meta(META_CLOAK_UNTIL_MS, 0)) else "隐雾·短射程"
		IZombiePotionCatalog.CATALYST:
			var rem: float = maxf(0.0, float(int(plant.get_meta(META_CATALYST_END_MS, 0)) - now_ms) / 1000.0)
			return "催化 %.1fs自爆" % rem
	return ""


static func EventBus_emit_sun(node: Node, amount: int) -> void:
	var tree: SceneTree = node.get_tree() if node != null and node.is_inside_tree() else (Engine.get_main_loop() as SceneTree)
	var eb: Node = tree.root.get_node_or_null("EventBus") if (tree != null and tree.root != null) else null
	if eb != null:
		eb.sun_collected.emit(amount)


static func get_plant_stat_mult(plant: Node, stat: String) -> float:
	if plant == null or not is_instance_valid(plant) or not plant.has_meta(META_POISONED):
		return 1.0
	var pid: String = str(plant.get_meta(META_POISONED, ""))
	var now_ms: int = BattleClock.now_ms()
	match pid:
		IZombiePotionCatalog.RAGE:
			if stat == "attack_cooldown":
				return 0.80 if now_ms < int(plant.get_meta(META_RAGE_UNTIL_MS, 0)) else 1.25
		IZombiePotionCatalog.GEL:
			if stat == "attack_cooldown":
				return 1.43
			if stat == "reload_time":
				return 1.25
		IZombiePotionCatalog.CLOAK:
			if stat == "attack_damage":
				return 0.80
			if stat == "attack_range":
				return 0.50
	return 1.0


static func adjust_effective_range(plant: Node, base_range: float) -> float:
	var rm: float = get_plant_stat_mult(plant, "attack_range")
	if rm >= 0.999:
		return base_range
	if base_range <= 0.0 or base_range >= 900.0:
		return maxf(140.0, 900.0 * rm)
	return maxf(110.0, base_range * rm)


static func should_block_ranged_hit(plant: Node, attacker: Node) -> bool:
	return is_ranged_immune(plant) and attacker != null and is_instance_valid(attacker) and bool(attacker.get_meta("_is_ranged_attack", false))


static func absorb_bone_gel_shield(plant: Node, amount: float) -> float:
	if plant == null or not is_instance_valid(plant) or amount <= 0.0:
		return amount
	var sh: float = float(plant.get_meta(META_BONE_SHIELD, 0.0))
	if sh <= 0.0:
		return amount
	var absorbed: float = minf(amount, sh)
	plant.set_meta(META_BONE_SHIELD, sh - absorbed)
	return amount - absorbed


static func is_ranged_immune(plant: Node) -> bool:
	if plant == null or not is_instance_valid(plant):
		return false
	if str(plant.get_meta(META_POISONED, "")) != IZombiePotionCatalog.CLOAK:
		return false
	return BattleClock.now_ms() < int(plant.get_meta(META_CLOAK_UNTIL_MS, 0))


static func tick_poisoned_plants(grid: GridManager, delta: float) -> void:
	if grid == null or not grid.is_inside_tree() or delta <= 0.0:
		return
	var tree: SceneTree = grid.get_tree()
	if tree == null:
		return
	var now_ms: int = BattleClock.now_ms()
	var dot_pct: float = float(LawnPotionScalingHelper.get_battle_params().get("rage_plant_dot", 0.03))
	for pv: Variant in tree.get_nodes_in_group("plants"):
		var p: Node = pv as Node
		if p == null or not is_instance_valid(p) or not bool(p.get("is_active")):
			continue
		if str(p.get_meta(META_POISONED, "")) != IZombiePotionCatalog.RAGE:
			continue
		if now_ms < int(p.get_meta(META_RAGE_UNTIL_MS, 0)):
			continue
		var accum: float = float(p.get_meta(META_DOT_ACCUM, 0.0)) + delta
		if accum >= 1.0:
			var ticks: int = int(floor(accum))
			p.set_meta(META_DOT_ACCUM, accum - float(ticks))
			var cur_hp: float = float(p.get("current_health"))
			var max_hp: float = float(p.get("max_effective_health"))
			if cur_hp > 1.0 and max_hp > 0.0:
				var next_hp: float = maxf(1.0, cur_hp - max_hp * dot_pct * float(ticks))
				p.set("current_health", next_hp)
				if p.has_method("refresh_damage_visuals"):
					p.call("refresh_damage_visuals", false)
				if p.has_method("_update_health_bar"):
					p.call("_update_health_bar")
		else:
			p.set_meta(META_DOT_ACCUM, accum)


static func trigger_catalyst_backfire(plant: Node) -> void:
	if plant == null or not is_instance_valid(plant):
		return
	var grid: GridManager = plant.get_tree().get_first_node_in_group("grid_manager") as GridManager if plant.is_inside_tree() else null
	var gp: Vector2i = plant.get("grid_pos") as Vector2i
	var splash_pct: float = float(LawnPotionScalingHelper.get_battle_params().get("catalyst_plant_splash", 0.25))
	var hit_list: Array[Node] = []
	if grid != null:
		for d: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
			var adj: Node = grid.get_plant_at(gp.y + d.y, gp.x + d.x)
			if adj != null and adj != plant and is_instance_valid(adj) and bool(adj.get("is_active")) and not (adj in hit_list):
				hit_list.append(adj)
		for adj: Node in hit_list:
			adj.call("take_eco_damage", float(adj.get("max_effective_health")) * splash_pct, "potion")
	plant.set("_suppress_combat_death", true)
	plant.call("die")
