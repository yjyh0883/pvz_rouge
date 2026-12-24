extends RefCounted
class_name ZombieDlcTraits

## 定制地图僵尸专属轻量特性：
## - DLC 地图：图腾孢子、丛林抗减速、官帽破符狂奔、青铜斗笠减伤、枯骨寒煞与招魂疾行
## - 运河泳池：渔夫越盾连绳与甩兜砸、水手锚碎暴走、救生哨鼓舞提速、铜盔水路潜行、鱼叉中距穿刺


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
		ZombieCanalNetter.on_spawn(zb)
	elif tr == "dr_zomboss":
		ZombossBattleController.ensure(zb)
	elif tr == "lifeguard_whistle":
		ZombieCanalLifeguard.on_spawn(zb)
	elif tr == "harpoon_reach":
		ZombieCanalHarpooner.on_spawn(zb)
	elif tr == "brass_deep":
		zb.trait_state["brass_deep_t"] = 0.0
	ZombieAcrobatTraits.on_spawn(zb)
	ZombiePansidongTraits.on_spawn(zb)
	ZombieZombotany.on_spawn(zb)


static func on_before_bite(zb: ZombieBase, plant: Node) -> Variant:
	if ZombieLongneck.is_longneck(zb) or ZombieBoneLord.is_lord(zb) or ZombieRedEyeTyrant.is_tyrant(zb) or ZombossBattleController.is_zomboss(zb) or ZombieZombotany.blocks_bite(zb):
		return true
	var acro_b: Variant = ZombieAcrobatTraits.on_before_bite(zb, plant)
	if acro_b != null:
		return acro_b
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
	if ZombieLongneck.is_longneck(zb): return ZombieLongneck.process_state(zb, delta)
	if ZombieBoneAcolyte.is_acolyte(zb): return ZombieBoneAcolyte.process_state(zb, delta)
	if ZombieBoneLord.is_lord(zb): return ZombieBoneLord.process_state(zb, delta)
	if ZombieRedEyeTyrant.is_tyrant(zb): return ZombieRedEyeTyrant.process_state(zb, delta)
	if ZombossBattleController.is_zomboss(zb):
		var zbc := ZombossBattleController.ensure(zb)
		if zbc != null: zbc.tick(delta)
		return true
	if tr == "net_bind":
		return ZombieCanalNetter.process_state(zb, delta)
	if tr == "lifeguard_whistle":
		return ZombieCanalLifeguard.process_state(zb, delta)
	if tr == "harpoon_reach":
		return ZombieCanalHarpooner.process_state(zb, delta)
	if tr == "anchor_break" and ZombieCanalCombatVisuals.tick_anchor_break(zb, delta):
		return true
	if tr == "brass_deep":
		var on_w := ZombieGadgetHelper.is_on_water_or_puddle(zb)
		var prev_w: Variant = zb.trait_state.get("brass_on_w", null)
		if prev_w == null or bool(prev_w) != on_w:
			zb.trait_state["brass_on_w"] = on_w
			zb.speed_factors.set_factor("brass_deep", 1.18 if on_w else 1.0)
			zb._sync_anim_speed()
		ZombieCanalCombatVisuals.process_diver(zb, delta)
	var acro_p: Variant = ZombieAcrobatTraits.process_state(zb, delta)
	if acro_p != null:
		return acro_p
	var zbot_p: Variant = ZombieZombotany.process_state(zb, delta)
	if zbot_p != null:
		return zbot_p
	return ZombiePansidongTraits.process_state(zb, delta)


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
	if tr == "bone_flame_chain":
		ZombieBoneAcolyte.cancel_cast(zb)
	elif tr == "totem_spore":
		var grid := zb._get_grid_manager()
		if grid != null:
			for plant in grid.get_all_plants():
				if is_instance_valid(plant) and plant.is_active and plant.position.distance_to(zb.position) <= 140.0:
					plant.attack_timer += 0.9 * DlcItemEffects.get_delay_resist_mult() * ElementStatusHelper.control_duration_mult(plant)
		if zb.get_parent() != null and not zb.is_hidden_in_fog():
			FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position + Vector2(0, -18), Color(0.42, 0.92, 0.36, 0.88), 72.0, 0.34)
	elif tr == "talisman_seal":
		zb.speed_factors.set_factor("talisman_break", 1.45)
		zb._sync_anim_speed()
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
	ZombieAcrobatTraits.on_armor_broken(zb)
	ZombiePansidongTraits.on_armor_broken(zb)


static func on_damaged(zb: ZombieBase, hp_dmg: float, damage_type: String) -> void:
	if zb != null and zb.zombie_data != null and zb.zombie_data.trait_id == "lifeguard_whistle":
		ZombieCanalLifeguard.sync_pose(zb)
	elif ZombossBattleController.is_zomboss(zb):
		var zbc_d := ZombossBattleController.get_for(zb)
		if zbc_d != null: zbc_d.on_damaged(hp_dmg)
	elif zb != null and zb.zombie_data != null and zb.zombie_data.trait_id == "harpoon_reach":
		ZombieCanalHarpooner.sync_pose(zb)
	ZombieCanalCombatVisuals.sync_after_damage(zb)
	ZombieAcrobatTraits.on_damaged(zb, hp_dmg, damage_type)
	ZombiePansidongTraits.on_damaged(zb, hp_dmg, damage_type)


static func on_death(zb: ZombieBase, grid: GridManager) -> void:
	if zb == null or zb.zombie_data == null:
		return
	var tr := zb.zombie_data.trait_id
	if tr == "bone_chill" and grid != null:
		for plant in grid.get_all_plants():
			if is_instance_valid(plant) and plant.is_active and plant.position.distance_to(zb.position) <= 135.0:
				plant.attack_timer += 1.0 * DlcItemEffects.get_delay_resist_mult() * ElementStatusHelper.control_duration_mult(plant)
		if zb.get_parent() != null and not zb.is_hidden_in_fog():
			FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position + Vector2(0, -16), Color(0.72, 0.58, 1.0, 0.90), 68.0, 0.34)
	elif tr == "soul_haste" and not BoneMarshalBattle.is_marshal(zb) and zb.get_tree() != null:
		for n in zb.get_tree().get_nodes_in_group("zombies"):
			var oz := n as ZombieBase
			if oz != null and is_instance_valid(oz) and oz.is_active and oz != zb and oz.row == zb.row and oz.position.distance_to(zb.position) <= 240.0:
				oz.speed_factors.set_factor("soul_rally", 1.20)
				oz._sync_anim_speed()
		if zb.get_parent() != null and not zb.is_hidden_in_fog():
			FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position + Vector2(0, -24), Color(0.48, 0.95, 0.92, 0.85), 88.0, 0.36)
	if tr == "net_bind":
		ZombieCanalNetter.on_death(zb)
	elif tr == "dr_zomboss":
		ZombossBattleController.on_death(zb)
	ZombieAcrobatTraits.on_death(zb)
	ZombiePansidongTraits.on_death(zb, grid)
	ZombieZombotany.on_death(zb)