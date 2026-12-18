extends RefCounted
class_name ZombieDlcTraits

## 定制地图僵尸专属轻量特性：
## - DLC 地图：图腾孢子、丛林抗减速、官帽破符狂奔、青铜斗笠减伤、枯骨寒煞与招魂疾行
## - 运河泳池：渔夫撒网封口、水手锚碎暴走、救生哨鼓舞提速、铜盔水路潜行、鱼叉中距穿刺


static func modify_incoming_damage(zb: ZombieBase, amount: float, damage_type: String) -> Variant:
	if zb == null or zb.zombie_data == null or zb.current_armor_health <= 0.0:
		return null
	if zb.zombie_data.trait_id == "bronze_guard" and damage_type in ["normal", "ice"]:
		return {"armor_dmg": amount * 0.85, "hp_dmg": 0.0}
	return ZombiePansidongTraits.modify_incoming_damage(zb, amount, damage_type)


static func adjust_slow_amount(zb: ZombieBase, amount: float) -> Variant:
	if zb == null or zb.zombie_data == null:
		return null
	var tr := zb.zombie_data.trait_id
	if tr == "bronze_guard" and zb.current_armor_health > 0.0:
		return amount * 0.35
	if tr == "brass_deep":
		return amount * 0.50
	if tr in ["jungle_agile", "soul_haste"]:
		return amount * 0.50
	return ZombiePansidongTraits.adjust_slow_amount(zb, amount)


static func on_spawn(zb: ZombieBase) -> void:
	if zb == null or zb.zombie_data == null:
		return
	var tr := zb.zombie_data.trait_id
	if tr == "net_bind":
		zb.trait_state["net_cd"] = 1.0
	elif tr == "lifeguard_whistle":
		zb.trait_state["whistle_cd"] = 2.0
	elif tr == "harpoon_reach":
		zb.trait_state["harpoon_cd"] = 1.2
	elif tr == "brass_deep":
		zb.trait_state["brass_deep_t"] = 0.0
	ZombiePansidongTraits.on_spawn(zb)


static func on_before_bite(zb: ZombieBase, plant: Node) -> Variant:
	return ZombiePansidongTraits.on_before_bite(zb, plant)


static func process_state(zb: ZombieBase, delta: float) -> Variant:
	if zb == null or zb.zombie_data == null or not zb.is_active:
		return null
	var buff_t := float(zb.trait_state.get("whistle_buff_t", 0.0))
	if buff_t > 0.0:
		buff_t -= delta
		zb.trait_state["whistle_buff_t"] = buff_t
		if buff_t <= 0.0:
			zb.speed_factors.set_factor("whistle_rally", 1.0)
			zb._sync_anim_speed()
	var tr := zb.zombie_data.trait_id
	if tr == "net_bind":
		return _process_net_bind(zb, delta)
	if tr == "lifeguard_whistle":
		return _process_lifeguard_whistle(zb, delta)
	if tr == "harpoon_reach":
		return _process_harpoon_reach(zb, delta)
	if tr == "brass_deep":
		var on_w := ZombieGadgetHelper.is_on_water_or_puddle(zb)
		var prev_w: Variant = zb.trait_state.get("brass_on_w", null)
		if prev_w == null or bool(prev_w) != on_w:
			zb.trait_state["brass_on_w"] = on_w
			zb.speed_factors.set_factor("brass_deep", 1.18 if on_w else 1.0)
			zb._sync_anim_speed()
	return ZombiePansidongTraits.process_state(zb, delta)


static func _process_net_bind(zb: ZombieBase, delta: float) -> bool:
	var cd := float(zb.trait_state.get("net_cd", 1.0)) - delta
	zb.trait_state["net_cd"] = cd
	if cd > 0.0 or zb.is_eating:
		return false
	var target := find_plant_ahead(zb, 150.0, 8.0)
	if target == null:
		zb.trait_state["net_cd"] = 0.8
		return false
	zb.trait_state["net_cd"] = 6.0
	target.set("attack_timer", float(target.get("attack_timer")) + 2.0 * DlcItemEffects.get_delay_resist_mult())
	if not zb.is_hidden_in_fog() and zb.get_parent() != null:
		FeedbackFX.spawn_ring_burst(zb.get_parent(), target.position + Vector2(0, -12), Color(0.94, 0.80, 0.36, 0.86), 48.0, 0.30)
		FeedbackFX.spawn_floating_text(zb.get_parent(), target.position + Vector2(0, -44), "撒网束缚!", Color(1.0, 0.86, 0.38), 15)
	return false


static func _process_lifeguard_whistle(zb: ZombieBase, delta: float) -> bool:
	if zb.is_eating or zb.position.x > 1240.0:
		return false
	var cd := float(zb.trait_state.get("whistle_cd", 2.0)) - delta
	zb.trait_state["whistle_cd"] = cd
	if cd > 0.0:
		return false
	var tree := zb.get_tree()
	if tree == null:
		return false
	var buffed := 0
	for z_v in ZombieSpatialCache.get_near_rows(tree, zb.row, 1):
		var oz := z_v as ZombieBase
		if oz == null or not is_instance_valid(oz) or not oz.is_active or oz == zb or oz.zombie_data == null:
			continue
		if absf(oz.position.x - zb.position.x) > 240.0:
			continue
		oz.speed_factors.set_factor("whistle_rally", 1.22)
		oz._sync_anim_speed()
		oz.trait_state["whistle_buff_t"] = 3.0
		buffed += 1
	if buffed <= 0:
		zb.trait_state["whistle_cd"] = 1.2
		return false
	zb.trait_state["whistle_cd"] = 8.0
	if not zb.is_hidden_in_fog() and zb.get_parent() != null:
		FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position + Vector2(0, -28), Color(1.0, 0.72, 0.30, 0.86), 88.0, 0.36)
		FeedbackFX.spawn_floating_text(zb.get_parent(), zb.position + Vector2(0, -62), "集合哨!", Color(1.0, 0.86, 0.42), 16)
	return false


static func _process_harpoon_reach(zb: ZombieBase, delta: float) -> bool:
	if zb.is_eating:
		return false
	var cd := float(zb.trait_state.get("harpoon_cd", 1.2)) - delta
	zb.trait_state["harpoon_cd"] = cd
	if cd > 0.0:
		return false
	var target := find_plant_ahead(zb, 132.0, 52.0)
	if target == null:
		zb.trait_state["harpoon_cd"] = 0.5
		return false
	zb.trait_state["harpoon_cd"] = 2.8
	if target.has_method("take_damage"):
		target.call("take_damage", 22.0 * zb.custom_dmg_mult, zb)
	if not zb.is_hidden_in_fog() and zb.get_parent() != null:
		FeedbackFX.spawn_floating_text(zb.get_parent(), target.position + Vector2(0, -44), "鱼叉突刺!", Color(0.62, 0.94, 0.96), 15)
	return false


static func find_plant_ahead(zb: ZombieBase, max_dist: float, min_dist: float) -> Node2D:
	var grid := zb._get_grid_manager()
	if grid == null:
		return null
	var best: Node2D = null
	var best_dx := 99999.0
	for p_v in grid.get_plants_in_row(zb.row):
		var p := p_v as Node2D
		if p == null or not is_instance_valid(p) or not bool(p.get("is_active")):
			continue
		var pd: PlantData = p.get("plant_data") as PlantData if p.get("plant_data") != null else null
		if pd != null and pd.plant_type == "trap":
			continue
		var dx := zb.position.x - p.position.x
		if dx < min_dist or dx > max_dist:
			continue
		if dx < best_dx:
			best_dx = dx
			best = p
	return best


static func on_armor_broken(zb: ZombieBase) -> void:
	if zb == null or zb.zombie_data == null:
		return
	var tr := zb.zombie_data.trait_id
	if tr == "totem_spore":
		var grid := zb._get_grid_manager()
		if grid != null:
			for plant in grid.get_all_plants():
				if is_instance_valid(plant) and plant.is_active and plant.position.distance_to(zb.position) <= 140.0:
					plant.attack_timer += 0.9 * DlcItemEffects.get_delay_resist_mult()
		if zb.get_parent() != null and not zb.is_hidden_in_fog():
			FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position + Vector2(0, -18), Color(0.42, 0.92, 0.36, 0.88), 72.0, 0.34)
			FeedbackFX.spawn_floating_text(zb.get_parent(), zb.position + Vector2(0, -56), "孢子!", Color(0.55, 1.0, 0.45), 14)
	elif tr == "talisman_seal":
		zb.speed_factors.set_factor("talisman_break", 1.45)
		zb._sync_anim_speed()
		if zb.get_parent() != null and not zb.is_hidden_in_fog():
			FeedbackFX.spawn_floating_text(zb.get_parent(), zb.position + Vector2(0, -58), "符破!", Color(1.0, 0.82, 0.28), 16)
	elif tr == "anchor_break":
		zb.speed_factors.set_factor("anchor_rage", 1.40)
		zb._sync_anim_speed()
		var agrid := zb._get_grid_manager()
		if agrid != null:
			for p_v in agrid.get_plants_in_row(zb.row):
				var p := p_v as Node2D
				if p == null or not is_instance_valid(p) or not bool(p.get("is_active")):
					continue
				var dx := zb.position.x - p.position.x
				if dx > 0.0 and dx <= 150.0:
					p.set("attack_timer", float(p.get("attack_timer")) + 1.0 * DlcItemEffects.get_delay_resist_mult())
		if zb.get_parent() != null and not zb.is_hidden_in_fog():
			FeedbackFX.shake_node(zb.get_parent(), 3.0, 0.16)
			FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position + Vector2(0, -12), Color(0.78, 0.60, 0.42, 0.86), 66.0, 0.30)
			FeedbackFX.spawn_floating_text(zb.get_parent(), zb.position + Vector2(0, -58), "锚碎暴走!", Color(1.0, 0.72, 0.34), 16)
	ZombiePansidongTraits.on_armor_broken(zb)


static func on_death(zb: ZombieBase, grid: GridManager) -> void:
	if zb == null or zb.zombie_data == null:
		return
	var tr := zb.zombie_data.trait_id
	if tr == "bone_chill" and grid != null:
		for plant in grid.get_all_plants():
			if is_instance_valid(plant) and plant.is_active and plant.position.distance_to(zb.position) <= 135.0:
				plant.attack_timer += 1.0 * DlcItemEffects.get_delay_resist_mult()
		if zb.get_parent() != null and not zb.is_hidden_in_fog():
			FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position + Vector2(0, -16), Color(0.72, 0.58, 1.0, 0.90), 68.0, 0.34)
	elif tr == "soul_haste" and zb.get_tree() != null:
		for n in zb.get_tree().get_nodes_in_group("zombies"):
			var oz := n as ZombieBase
			if oz != null and is_instance_valid(oz) and oz.is_active and oz != zb and oz.row == zb.row and oz.position.distance_to(zb.position) <= 240.0:
				oz.speed_factors.set_factor("soul_rally", 1.20)
				oz._sync_anim_speed()
		if zb.get_parent() != null and not zb.is_hidden_in_fog():
			FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position + Vector2(0, -24), Color(0.48, 0.95, 0.92, 0.85), 88.0, 0.36)