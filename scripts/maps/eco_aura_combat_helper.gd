extends RefCounted
class_name EcoAuraCombatHelper

## 第一阶段生态功能植物 2–4 阶战斗光环与触发结算（同类不叠加、零 Autoload 静态引用）

const UMBRELLA_HEAL_ICD_MS: int = 2800
const UMBRELLA_SUN_ICD_MS: int = 1500
const UMBRELLA_COUNTER_RADIUS: float = 160.0
const UMBRELLA_COUNTER_DMG: float = 80.0
const PLANTERN_FLASH_RADIUS: float = 165.0
const PLANTERN_FLASH_STUN: float = 0.8
const NEGATIVE_ECO_STATUSES: Array[String] = ["waterlogged", "submerged", "scorched", "chilled", "dehydrated"]


static func _get_grid(node: Node) -> Node:
	if node != null and node.is_inside_tree():
		return node.get_tree().get_first_node_in_group("grid_manager")
	var loop: SceneTree = Engine.get_main_loop() as SceneTree
	return loop.get_first_node_in_group("grid_manager") if loop != null else null


static func get_highest_plantern_star_near(plant: Node) -> int:
	if plant == null:
		return 0
	var grid: Node = _get_grid(plant)
	if grid == null or not grid.has_method("get_all_plants"):
		return 0
	var gp_v: Variant = plant.get("grid_pos")
	if not (gp_v is Vector2i):
		return 0
	var gp: Vector2i = gp_v as Vector2i
	var best: int = 0
	for pv in (grid.call("get_all_plants") as Array):
		var p: Node = pv as Node
		if p == null or not is_instance_valid(p) or not bool(p.get("is_active")):
			continue
		var pd: PlantData = p.get("plant_data") as PlantData
		if pd == null or pd.plant_id != "plantern":
			continue
		var op: Vector2i = p.get("grid_pos") as Vector2i
		if absi(op.x - gp.x) <= 1 and absi(op.y - gp.y) <= 1:
			best = maxi(best, int(p.get("star_level")))
	return best


static func get_plantern_crit_bonus(plant: Node) -> float:
	if plant == null:
		return 0.0
	return 0.08 if get_highest_plantern_star_near(plant) >= 2 else 0.0


static func get_plantern_speed_mult(plant: Node) -> float:
	if plant == null:
		return 1.0
	var pd: PlantData = plant.get("plant_data") as PlantData
	if pd != null and pd.plant_id == "plantern":
		return 1.0
	return (1.0 / 1.08) if get_highest_plantern_star_near(plant) >= 2 else 1.0


static func trigger_plantern_flash(plantern: Node, tree: SceneTree) -> void:
	if plantern == null or not is_instance_valid(plantern) or tree == null:
		return
	var p2d: Node2D = plantern as Node2D
	var gp: Vector2i = plantern.get("grid_pos") as Vector2i
	var grid: Node = _get_grid(plantern)
	if grid != null and grid.has_method("get_all_plants"):
		for pv in (grid.call("get_all_plants") as Array):
			var p: Node = pv as Node
			if p == null or not is_instance_valid(p) or not bool(p.get("is_active")):
				continue
			var op: Vector2i = p.get("grid_pos") as Vector2i
			if absi(op.x - gp.x) <= 1 and absi(op.y - gp.y) <= 1:
				if str(p.get("eco_status")) in NEGATIVE_ECO_STATUSES and p.has_method("set_eco_status"):
					p.call("set_eco_status", "")
				p.set("eco_cold_exposure", 0.0)
				p.set_meta("_zen_need_tick", 0.5)
	if p2d != null:
		for zv in tree.get_nodes_in_group("zombies"):
			var z: Node2D = zv as Node2D
			if z != null and is_instance_valid(z) and bool(z.get("is_active")) and z.position.distance_to(p2d.position) <= PLANTERN_FLASH_RADIUS:
				if z.has_method("apply_stun"):
					z.call("apply_stun", PLANTERN_FLASH_STUN, "plantern_flash")
		var parent_n: Node = plantern.get_parent()
		if parent_n != null:
			FeedbackFX.spawn_ring_burst(parent_n, p2d.position, Color(1.0, 0.94, 0.45, 0.88), 155.0, 0.34)
			FeedbackFX.spawn_floating_text(parent_n, p2d.position + Vector2(0.0, -48.0), "耀光闪!", Color(1.0, 0.94, 0.45), 14)


static func get_highest_umbrella_star(grid: Node, row: int, col: int) -> int:
	if grid == null or not grid.has_method("get_all_plants"):
		return 0
	var best: int = 0
	for pv in (grid.call("get_all_plants") as Array):
		var p: Node = pv as Node
		if p == null or not is_instance_valid(p) or not bool(p.get("is_active")):
			continue
		var pd: PlantData = p.get("plant_data") as PlantData
		if pd == null or pd.plant_id != "umbrella_leaf":
			continue
		var gp: Vector2i = p.get("grid_pos") as Vector2i
		var s: int = int(p.get("star_level"))
		var half_w: int = 2 if s >= 4 else 1
		if absi(gp.y - row) <= 1 and absi(gp.x - col) <= half_w:
			best = maxi(best, s)
	return best


static func get_umbrella_bite_mult(plant: Node) -> float:
	if plant == null or not plant.is_inside_tree():
		return 1.0
	var gp: Vector2i = plant.get("grid_pos") as Vector2i
	var s: int = get_highest_umbrella_star(_get_grid(plant), gp.y, gp.x)
	return (0.82 if s >= 2 else (0.90 if s == 1 else 1.0)) * BiomeEnvCombatHooks.get_umbrella_dr_mult(plant)


static func get_umbrella_speed_mult(plant: Node) -> float:
	if plant == null or not plant.is_inside_tree():
		return 1.0
	var gp: Vector2i = plant.get("grid_pos") as Vector2i
	return (1.0 / 1.08) if get_highest_umbrella_star(_get_grid(plant), gp.y, gp.x) >= 3 else 1.0


static func tick_umbrella_heal(umb: Node, grid: Node) -> void:
	if umb == null or not is_instance_valid(umb) or grid == null or not grid.has_method("get_all_plants"):
		return
	var star: int = int(umb.get("star_level"))
	if star < 2:
		return
	var ugp: Vector2i = umb.get("grid_pos") as Vector2i
	var half_w: int = 2 if star >= 4 else 1
	var now_ms: int = BattleClock.now_ms()
	for pv in (grid.call("get_all_plants") as Array):
		var p: Node = pv as Node
		if p == null or not is_instance_valid(p) or not bool(p.get("is_active")):
			continue
		var gp: Vector2i = p.get("grid_pos") as Vector2i
		if absi(gp.y - ugp.y) > 1 or absi(gp.x - ugp.x) > half_w:
			continue
		if now_ms - int(p.get_meta("_umb_heal_ms", -99999)) >= UMBRELLA_HEAL_ICD_MS:
			p.set_meta("_umb_heal_ms", now_ms)
			if p.has_method("heal_eco"):
				var mhp: float = float(p.get("max_effective_health"))
				p.call("heal_eco", maxf(3.0, mhp * 0.02))


static func on_umbrella_block_reward(umb: Node, impact_pos: Vector2, tree: SceneTree) -> void:
	if umb == null or not is_instance_valid(umb) or tree == null:
		return
	var star: int = int(umb.get("star_level"))
	var parent_n: Node = umb.get_parent()
	if star >= 3:
		for zv in tree.get_nodes_in_group("zombies"):
			var z: Node2D = zv as Node2D
			if z != null and is_instance_valid(z) and bool(z.get("is_active")) and z.position.distance_to(impact_pos) <= UMBRELLA_COUNTER_RADIUS:
				z.call("take_damage", UMBRELLA_COUNTER_DMG, "normal")
				if parent_n != null:
					FeedbackFX.spawn_hit_spark(parent_n, z.position, Color(0.55, 1.0, 0.62))
	if star >= 4:
		var now_ms: int = BattleClock.now_ms()
		if now_ms - int(umb.get_meta("_umb_sun_icd_ms", -99999)) >= UMBRELLA_SUN_ICD_MS:
			umb.set_meta("_umb_sun_icd_ms", now_ms)
			BattleSunService.grant_refund(10)
			if parent_n != null and umb is Node2D:
				FeedbackFX.spawn_floating_text(parent_n, (umb as Node2D).position + Vector2(0.0, -44.0), "+10☀", Color(1.0, 0.92, 0.35), 14)


static func get_carrier_crit_dmg_bonus(plant: Node) -> float:
	if plant == null or not plant.is_inside_tree() or str(plant.get("carrier_id")) != "flower_pot":
		return 0.0
	var carrier: Node = CarrierHelper.get_cell_carrier(_get_grid(plant), plant.get("grid_pos") as Vector2i)
	if carrier == null or not is_instance_valid(carrier) or not bool(carrier.get("is_active")):
		return 0.0
	if EnvAdaptItemEffects.is_temp_carrier(carrier):
		return 0.0
	return 0.20 if int(carrier.get("star_level")) >= 4 else 0.0


static func cleanse_plant_on_pot_lift(top: Node) -> void:
	if top == null or not is_instance_valid(top):
		return
	if str(top.get("eco_status")) in NEGATIVE_ECO_STATUSES and top.has_method("set_eco_status"):
		top.call("set_eco_status", "")
	top.set("eco_cold_exposure", 0.0)
	top.set_meta("_zen_need_tick", 0.5)


static func reduce_other_cards_cooldown(tree: SceneTree, seconds: float = 2.0) -> int:
	if tree == null:
		return 0
	var gm: Node = tree.get_first_node_in_group("game_manager")
	if gm == null:
		return 0
	var hud: Node = gm.get("hud") as Node
	var cards_v: Variant = hud.get("plant_cards") if hud != null else null
	if not (cards_v is Array):
		return 0
	var reduced: int = 0
	for cv in (cards_v as Array):
		var c: Node = cv as Node
		if c == null or not is_instance_valid(c) or not bool(c.get("is_on_cooldown")):
			continue
		var cpd: PlantData = c.get("plant_data") as PlantData
		if cpd != null and cpd.plant_id == "blover":
			continue
		var rem: float = float(c.get("cooldown_remaining"))
		c.set("cooldown_remaining", maxf(0.05, rem - seconds))
		reduced += 1
	return reduced


static func _get_twin_sunflower_speed_mult(plant: Node) -> float:
	if plant == null or not is_instance_valid(plant) or not plant.is_inside_tree():
		return 1.0
	var grid: Node = _get_grid(plant)
	if grid == null or not grid.has_method("get_cell"):
		return 1.0
	var gp: Vector2i = plant.get("grid_pos") as Vector2i
	for off: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var c: Node = grid.call("get_cell", gp.y + off.y, gp.x + off.x) as Node
		if c != null and bool(c.get("is_occupied")) and is_instance_valid(c.get("current_plant")):
			var opd: PlantData = (c.get("current_plant") as Node).get("plant_data") as PlantData
			if opd != null and opd.plant_id == "twin_sunflower":
				return 1.0 / 1.08
	return 1.0


static func get_plant_aura_stat_mult(plant: Node, stat: String) -> float:
	var cb: Dictionary = CoffeeBean.get_buff(plant)
	var gb: Dictionary = GraveBuster.get_statue_aura(plant)
	if stat == "attack_cooldown":
		var spd_add: float = float(cb["spd"]) + float(gb["spd"])
		return get_plantern_speed_mult(plant) * get_umbrella_speed_mult(plant) * _get_twin_sunflower_speed_mult(plant) / (1.0 + spd_add)
	if stat == "attack_damage":
		return 1.0 + float(cb["dmg"]) + float(gb["dmg"])
	return 1.0
