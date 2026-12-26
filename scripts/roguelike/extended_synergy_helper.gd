extends RefCounted
class_name ExtendedSynergyHelper

## P2 拓展标签羁绊（首批按序上线：菌菇 mushroom / 生态 support / 承载 carrier；零 Autoload 静态引用）


static func _tree() -> SceneTree:
	var ml := Engine.get_main_loop()
	return ml as SceneTree if ml is SceneTree else null


static func _rd(run_data: Node = null) -> Node:
	if run_data != null:
		return run_data
	var t := _tree()
	return t.root.get_node_or_null("RunData") if t else null


static func get_live_counts(run_data: Node = null) -> Dictionary:
	var rd := _rd(run_data)
	if rd == null:
		return {}
	var deck: Array = rd.call("get_battle_deck") if rd.has_method("get_battle_deck") else (rd.get("deck") as Array if rd.get("deck") is Array else [])
	var items: Array = rd.get("owned_items") as Array if rd.get("owned_items") is Array else []
	return StatPipeline.get_tag_counts(deck, items)


static func append_bonuses(counts: Dictionary, bonuses: Dictionary, active_labels: Array[String]) -> void:
	var mush_n := int(counts.get("mushroom", 0))
	if mush_n >= 2:
		if mush_n >= 3:
			bonuses["attack_speed_pct"] = float(bonuses.get("attack_speed_pct", 0.0)) + 0.14
			bonuses["sun_efficiency"] = float(bonuses.get("sun_efficiency", 0.0)) + 0.10
		active_labels.append("菌菇(%d): 夜/昏CD-20%% 亡+5☀%s" % [mush_n, " 速+14% 邻菇共振" if mush_n >= 3 else ""])

	var eco_n := int(counts.get("support", 0))
	if eco_n >= 2:
		var crit_b := 0.12 if eco_n >= 3 else 0.06
		bonuses["plant_hp_pct"] = float(bonuses.get("plant_hp_pct", 0.0)) + 0.15
		bonuses["crit_chance"] = float(bonuses.get("crit_chance", 0.0)) + crit_b
		if eco_n >= 3:
			bonuses["damage_pct"] = float(bonuses.get("damage_pct", 0.0)) + 0.12
		active_labels.append("生态(%d): 生命+15%% 暴+%d%%%s" % [eco_n, int(round(crit_b * 100.0)), " 伤+12% 环境伤减半" if eco_n >= 3 else ""])

	var car_n := int(counts.get("carrier", 0))
	if car_n >= 2:
		active_labels.append("承载(%d): 叠层血+20%%%s" % [car_n, " 每层速+12% 破壳震晕" if car_n >= 3 else ""])

	var heavy_n := int(counts.get("heavy_ordnance", 0))
	if heavy_n >= 2:
		var hdmg := 0.15 if heavy_n >= 3 else 0.08
		bonuses["damage_pct"] = float(bonuses.get("damage_pct", 0.0)) + hdmg
		if heavy_n >= 3:
			bonuses["crit_chance"] = float(bonuses.get("crit_chance", 0.0)) + 0.08
		active_labels.append("重装(%d): 伤+%d%% 破甲+%d%%%s" % [heavy_n, int(round(hdmg * 100.0)), 25 if heavy_n >= 3 else 15, " 暴+8%" if heavy_n >= 3 else ""])


static func get_card_cooldown_mult(pd: PlantData, run_data: Node = null) -> float:
	if pd == null or not ("mushroom" in pd.tags):
		return 1.0
	var rd := _rd(run_data)
	if int(get_live_counts(rd).get("mushroom", 0)) < 2:
		return 1.0
	if RunModifierHelper.is_forced_night(rd):
		return 0.80
	var t := _tree()
	var env := t.get_first_node_in_group("environment_controller") if t else null
	var tod := str(env.get("time_of_day")) if env != null else ""
	return 0.80 if (tod in ["night", "dusk"]) else 1.0


static func get_eco_damage_mult(run_data: Node = null) -> float:
	return 0.50 if int(get_live_counts(run_data).get("support", 0)) >= 3 else 1.0


static func get_plant_local_mult(plant: Node, stat: String) -> float:
	if plant == null or not plant.is_inside_tree():
		return 1.0
	var pd := plant.get("plant_data") as PlantData
	if pd == null:
		return 1.0
	var counts := get_live_counts()
	var mult := 1.0
	var grid := plant.get_tree().get_first_node_in_group("grid_manager")
	var gp: Variant = plant.get("grid_pos")

	var mush_n := int(counts.get("mushroom", 0))
	if mush_n >= 3 and stat == "attack_cooldown" and ("mushroom" in pd.tags) and grid != null and gp is Vector2i:
		var vgp := gp as Vector2i
		var adj := 0
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				if dx == 0 and dy == 0:
					continue
				var np := grid.call("get_plant_at", vgp.y + dy, vgp.x + dx) as Node
				if np != null and is_instance_valid(np) and bool(np.get("is_active")):
					var npd := np.get("plant_data") as PlantData
					if npd != null and ("mushroom" in npd.tags):
						adj += 1
		if adj > 0:
			mult *= 1.0 / (1.0 + 0.06 * float(mini(3, adj)))

	var car_n := int(counts.get("carrier", 0))
	if car_n >= 2:
		var layers := 1 if str(plant.get("carrier_id")) != "" else 0
		if grid != null and gp is Vector2i and grid.has_method("get_cell"):
			var cell := grid.call("get_cell", (gp as Vector2i).y, (gp as Vector2i).x) as Node
			if cell != null:
				var sp := cell.get("shell_plant") as Node
				if sp != null and is_instance_valid(sp) and sp != plant:
					layers += 1
		if layers > 0:
			if stat == "max_health":
				mult *= 1.20
			elif car_n >= 3 and stat == "attack_cooldown":
				mult *= 1.0 / (1.0 + 0.12 * float(layers))
	return mult * HeavyOrdnanceService.get_plant_stat_mult(plant, stat)


static func on_plant_died(plant: Node, by_combat: bool) -> void:
	if not by_combat or plant == null:
		return
	DuoSynergyEffects.on_plant_died(plant, by_combat)
	var pd := plant.get("plant_data") as PlantData
	if pd == null:
		return
	var counts := get_live_counts()
	var t := _tree()
	var pnode := plant.get_parent()
	var p2d := plant as Node2D
	if "mushroom" in pd.tags:
		ItemRelicBonusHelper.trigger_mycelium_heart_death(plant, t)
	if int(counts.get("mushroom", 0)) >= 2 and ("mushroom" in pd.tags):
		var eb := t.root.get_node_or_null("EventBus") if t else null
		if eb != null:
			eb.sun_collected.emit(5)
		if pnode != null and p2d != null:
			FeedbackFX.spawn_floating_text(pnode, p2d.position + Vector2(0, -28), "+5☀", Color(0.84, 0.62, 1.0), 14)

	if int(counts.get("carrier", 0)) >= 3 and (CarrierHelper.is_carrier_data(pd) or pd.cell_slot == "shell" or pd.plant_id == "pumpkin") and t != null and p2d != null:
		for zv in t.get_nodes_in_group("zombies"):
			var z := zv as Node2D
			if z != null and is_instance_valid(z) and bool(z.get("is_active")) and z.position.distance_to(p2d.position) <= 100.0:
				BuildCombatEngine.apply_stun_to_zombie(z, 0.70, "carrier_burst")
				if not bool(z.get("is_boss")):
					z.position.x = minf(1240.0, z.position.x + 28.0)
		if pnode != null:
			FeedbackFX.spawn_ring_burst(pnode, p2d.position, Color(0.45, 0.92, 0.72, 0.85), 96.0, 0.25)
