extends RefCounted
class_name LawnPotionPlantFx

## 草坪邪恶药水被植物（基础阳光 >= 75）强行吸收后的「短益长弊」效果管线（零 Autoload 静态引用）

const META_POISONED: StringName = &"lawn_potion_debuff"
const META_RAGE_UNTIL_MS: StringName = &"lawn_potion_rage_until_ms"
const META_CLOAK_UNTIL_MS: StringName = &"lawn_potion_cloak_until_ms"
const META_BONE_SHIELD: StringName = &"lawn_potion_bone_shield"
const META_DOT_ACCUM: StringName = &"lawn_potion_dot_accum"

const RAGE_BOOST_MS: int = 4000
const CLOAK_IMMUNE_MS: int = 4000
const BONE_GEL_SHIELD_HP: float = 180.0
const CATALYST_BACKFIRE_SEC: float = 5.0


static func apply_absorbed_effect(plant: Node, pid: String) -> void:
	if plant == null or not is_instance_valid(plant):
		return
	var now_ms: int = BattleClock.now_ms()
	var tc: TintCompositor = plant.get("tint_comp") as TintCompositor
	var sp: CanvasItem = plant.get("anim_sprite") as CanvasItem
	if tc != null and sp != null:
		var offer: Dictionary = IZombiePotionCatalog.get_offer(pid)
		var c: Color = offer.get("color", Color(0.84, 0.56, 1.0)) as Color
		tc.set_factor("lawn_potion", Color(lerpf(1.0, c.r, 0.45), lerpf(1.0, c.g, 0.45), lerpf(1.0, c.b, 0.45)), sp)
	match pid:
		IZombiePotionCatalog.RAGE:
			plant.set_meta(META_RAGE_UNTIL_MS, now_ms + RAGE_BOOST_MS)
			plant.set_meta(META_DOT_ACCUM, 0.0)
		IZombiePotionCatalog.GEL:
			plant.set_meta(META_BONE_SHIELD, BONE_GEL_SHIELD_HP)
		IZombiePotionCatalog.CLOAK:
			plant.set_meta(META_CLOAK_UNTIL_MS, now_ms + CLOAK_IMMUNE_MS)
		IZombiePotionCatalog.CATALYST:
			if plant.is_inside_tree():
				EventBus_emit_sun(plant, 15)
				var tw: Tween = plant.create_tween()
				tw.tween_interval(CATALYST_BACKFIRE_SEC)
				tw.tween_callback(func() -> void:
					if is_instance_valid(plant) and bool(plant.get("is_active")):
						trigger_catalyst_backfire(plant)
				)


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
				return 1.54
			if stat == "reload_time":
				return 1.30
		IZombiePotionCatalog.CLOAK:
			if stat == "attack_damage":
				return 0.80
			if stat == "attack_range":
				return 0.45
	return 1.0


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
				var next_hp: float = maxf(1.0, cur_hp - max_hp * 0.04 * float(ticks))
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
	if grid != null:
		for d: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
			var adj: Node = grid.get_plant_at(gp.y + d.y, gp.x + d.x)
			if adj != null and is_instance_valid(adj) and bool(adj.get("is_active")):
				adj.call("take_eco_damage", float(adj.get("max_effective_health")) * 0.30, "potion")
	plant.set("_suppress_combat_death", true)
	plant.call("die")
