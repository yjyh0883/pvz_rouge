extends RefCounted
class_name ZombiePansidongFxHelper

## 盘丝洞僵尸特色生态联动助手（零 Autoload 静态引用）
## 负责千丝网落格/增伤、灯花免疫、背茧胎动与焚卵克制、小鬼破壳疾驰及悬丝断绳反馈。

const FIRE_KILL_TYPES: Array[String] = ["burn", "fire", "explosion", "ash"]
const MAX_WEB_CELLS_SOFT := 10


static func is_fire_type(damage_type: String) -> bool:
	return damage_type in FIRE_KILL_TYPES


static func is_web_immune(plant: Node, grid: GridManager) -> bool:
	return EndingBiomeRules.is_web_immune(plant, grid)


static func is_plant_webbed(zb: ZombieBase, plant: Node) -> bool:
	if zb == null or plant == null or not is_instance_valid(plant):
		return false
	var tree := zb.get_tree()
	if tree == null:
		return false
	var fx := tree.get_first_node_in_group("ending_battle_fx")
	if fx == null:
		return false
	var webs_v: Variant = fx.get("webbed_cells")
	if not (webs_v is Dictionary):
		return false
	var gp_v: Variant = plant.get("grid_pos")
	return (gp_v is Vector2i) and (webs_v as Dictionary).has(gp_v as Vector2i)


static func place_web_at(zb: ZombieBase, plant: Node) -> bool:
	if zb == null or plant == null or not is_instance_valid(plant):
		return false
	var tree := zb.get_tree()
	if tree == null:
		return false
	var fx := tree.get_first_node_in_group("ending_battle_fx")
	if fx == null or not fx.has_method("place_silk_web"):
		return false
	var webs_v: Variant = fx.get("webbed_cells")
	if webs_v is Dictionary and (webs_v as Dictionary).size() >= MAX_WEB_CELLS_SOFT:
		return false
	var gp_v: Variant = plant.get("grid_pos")
	if not (gp_v is Vector2i):
		return false
	var gp := gp_v as Vector2i
	if gp.x < 1 or gp.x > 7 or gp.y < 0:
		return false
	if is_web_immune(plant, zb._get_grid_manager()):
		return false
	return bool(fx.call("place_silk_web", gp))


static func find_silk_targets(zb: ZombieBase, max_range: float, max_count: int) -> Array[Node2D]:
	var out: Array[Node2D] = []
	var grid := zb._get_grid_manager() if zb != null else null
	if grid == null or max_count <= 0:
		return out
	var primary := ZombieDlcTraits.find_plant_ahead(zb, max_range, 8.0)
	if primary != null:
		out.append(primary)
	if out.size() >= max_count:
		return out
	var extras: Array[Node2D] = []
	for d_row in [-1, 1]:
		var r := zb.row + d_row
		if r < 0 or r >= grid.rows:
			continue
		for p_v in grid.get_plants_in_row(r):
			var p := p_v as Node2D
			if p == null or not is_instance_valid(p) or not bool(p.get("is_active")):
				continue
			if p in out:
				continue
			var pd := p.get("plant_data") as PlantData
			if pd != null and pd.plant_type == "trap":
				continue
			var dx := zb.position.x - p.position.x
			if dx > 8.0 and dx <= max_range:
				extras.append(p)
	extras.sort_custom(func(a: Node2D, b: Node2D) -> bool:
		return (zb.position.x - a.position.x) < (zb.position.x - b.position.x)
	)
	for ex in extras:
		if out.size() >= max_count:
			break
		out.append(ex)
	return out


static func snap_rappler_rope(zb: ZombieBase) -> void:
	if zb == null or zb.anim_sprite == null:
		return
	for n_name in ["SilkRope", "SilkRopeOutline"]:
		var line := zb.anim_sprite.get_node_or_null(n_name)
		if line != null:
			line.queue_free()
	ZombieMechanicAnimHelper.apply_nudge(zb, 8.0, 0.14)
	if zb.get_parent() != null and not zb.is_hidden_in_fog():
		FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position + Vector2(0.0, -32.0), Color(0.92, 0.88, 0.78, 0.88), 46.0, 0.26)
		FeedbackFX.spawn_floating_text(zb.get_parent(), zb.position + Vector2(0.0, -64.0), "绳断受阻!", Color(0.94, 0.80, 0.56), 15)


static func init_spider_dart(zb: ZombieBase) -> void:
	zb.trait_state["dart_timer"] = 1.8
	zb.speed_factors.set_factor("spider_dart", 1.25)
	zb._sync_anim_speed()


static func tick_spider_dart(zb: ZombieBase, delta: float) -> void:
	var dt := float(zb.trait_state.get("dart_timer", 0.0))
	if dt <= 0.0:
		return
	dt -= delta
	zb.trait_state["dart_timer"] = maxf(0.0, dt)
	if dt <= 0.0:
		zb.speed_factors.clear_factor("spider_dart")
		zb._sync_anim_speed()


static func _last_dmg(zb: ZombieBase) -> String:
	var v: Variant = zb.get("_last_damage_type") if zb != null else ""
	var s := str(v) if v != null else ""
	return s if s != "" else str(zb.trait_state.get("last_dmg_type", ""))


static func check_cocoon_tremor(zb: ZombieBase, spawn_fn: Callable) -> void:
	if zb == null or zb.zombie_data == null or bool(zb.trait_state.get("cocoon_tremored", false)):
		return
	if zb.current_armor_health <= 0.0:
		return
	var max_arm := zb.zombie_data.armor_health * zb.custom_hp_mult
	if max_arm <= 0.0 or zb.current_armor_health > max_arm * 0.5:
		return
	zb.trait_state["cocoon_tremored"] = true
	if is_fire_type(_last_dmg(zb)):
		return
	spawn_fn.call(zb, "pansidong_spiderling", 0.45, 1.10, -30.0)
	ZombieMechanicAnimHelper.apply_nudge(zb, 4.0, -0.08)
	if zb.get_parent() != null and not zb.is_hidden_in_fog():
		FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position + Vector2(0.0, -24.0), Color(0.96, 0.84, 0.42, 0.86), 54.0, 0.30)
		FeedbackFX.spawn_floating_text(zb.get_parent(), zb.position + Vector2(0.0, -60.0), "茧欲破!", Color(1.0, 0.86, 0.48), 15)


static func handle_cocoon_break(zb: ZombieBase, spawn_fn: Callable) -> void:
	zb.speed_factors.set_factor("cocoon_freed", 1.28)
	zb._sync_anim_speed()
	var cgrid := zb._get_grid_manager()
	var resist := DlcItemEffects.get_delay_resist_mult()
	if cgrid != null:
		for p_v in cgrid.get_plants_in_row(zb.row):
			var p := p_v as Node2D
			if p == null or not is_instance_valid(p) or not bool(p.get("is_active")):
				continue
			var pd := p.get("plant_data") as PlantData
			if (pd != null and pd.plant_type == "trap") or is_web_immune(p, cgrid):
				continue
			var dx := zb.position.x - p.position.x
			if dx > 0.0 and dx <= 140.0:
				p.set("attack_timer", float(p.get("attack_timer")) + 0.9 * resist)
	if is_fire_type(_last_dmg(zb)):
		if zb.get_parent() != null and not zb.is_hidden_in_fog():
			FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position + Vector2(0.0, -16.0), Color(1.0, 0.56, 0.18, 0.90), 62.0, 0.34)
			FeedbackFX.spawn_floating_text(zb.get_parent(), zb.position + Vector2(0.0, -58.0), "焚卵!", Color(1.0, 0.64, 0.24), 16)
		return
	var already_tremored := bool(zb.trait_state.get("cocoon_tremored", false))
	zb.trait_state["cocoon_tremored"] = true
	spawn_fn.call(zb, "pansidong_spiderling", 0.55, 1.08, -42.0)
	if not already_tremored:
		spawn_fn.call(zb, "pansidong_spiderling", 0.50, 1.02, 22.0)
	if zb.get_parent() != null and not zb.is_hidden_in_fog():
		FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position + Vector2(0.0, -16.0), Color(0.92, 0.82, 0.50, 0.88), 66.0, 0.34)
		FeedbackFX.spawn_floating_text(zb.get_parent(), zb.position + Vector2(0.0, -58.0), "破茧而出!", Color(1.0, 0.88, 0.56), 16)


static func handle_death(zb: ZombieBase, grid: GridManager, spawn_fn: Callable) -> void:
	if zb == null or zb.zombie_data == null:
		return
	var tr := zb.zombie_data.trait_id
	var burned := is_fire_type(_last_dmg(zb))
	if tr == "queen_web" and not zb.is_boss:
		if burned:
			if zb.get_parent() != null and not zb.is_hidden_in_fog():
				FeedbackFX.spawn_floating_text(zb.get_parent(), zb.position + Vector2(0.0, -64.0), "焚丝绝嗣!", Color(1.0, 0.66, 0.28), 16)
			return
		var resist := DlcItemEffects.get_delay_resist_mult()
		if grid != null:
			for p_v in grid.get_plants_in_row(zb.row):
				var p := p_v as Node2D
				if p == null or not is_instance_valid(p) or not bool(p.get("is_active")):
					continue
				var pd := p.get("plant_data") as PlantData
				if (pd != null and pd.plant_type == "trap") or is_web_immune(p, grid):
					continue
				if p.position.distance_to(zb.position) <= 150.0:
					p.set("attack_timer", float(p.get("attack_timer")) + 1.0 * resist)
		spawn_fn.call(zb, "pansidong_spiderling", 0.50, 1.12, -26.0)
		if zb.get_parent() != null and not zb.is_hidden_in_fog():
			FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position + Vector2(0.0, -24.0), Color(0.84, 0.52, 1.0, 0.90), 82.0, 0.36)
			FeedbackFX.spawn_floating_text(zb.get_parent(), zb.position + Vector2(0.0, -64.0), "群丝哀鸣!", Color(0.92, 0.66, 1.0), 16)
	elif tr == "cocoon_burst" and zb.current_armor_health > 0.0 and not burned:
		spawn_fn.call(zb, "pansidong_spiderling", 0.50, 1.05, -24.0)
