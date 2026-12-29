extends RefCounted
class_name BrainTraitModifiers




static func get_live_crit_bonus(gm: Node, brain_id: String) -> float:
	if gm == null or gm.get("grid_manager") == null:
		return 0.0
	if brain_id == "minimalist":
		return MinimalistCombatHelper.get_empty_slot_crit_bonus(gm)
	if brain_id == "monochrome" and BrainLevelTraitService.has_special(null, "mono_cluster_crit"):
		var fam_counts: = PlantFamilyService.count_active_families(gm.get("grid_manager") as Node)
		for fid_v in fam_counts:
			if int(fam_counts[fid_v]) >= 4:
				return 0.12
	return 0.0


static func get_global_damage_mult(rd: Node, gm: Node, rt: Node, brain_id: String) -> float:
	if brain_id == "":
		return 1.0
	var mult: = 1.0
	match brain_id:
		"ocd":
			var st: = int(rt.get("ocd_stacks")) if rt else 0
			var bs: Dictionary = rd.get("brain_state") if rd and rd.get("brain_state") is Dictionary else {}
			mult += float(st) * 0.03 + float(int(bs.get("ocd_perm", 0))) * 0.02
		"monochrome":
			if gm != null and gm.get("grid_manager") != null:
				var fams: = PlantFamilyService.count_active_families(gm.get("grid_manager") as Node)
				var free_lim: = 3 if BrainLevelTraitService.has_special(rd, "mono_kind_cap") else 2
				if fams.size() > free_lim:
					mult -= float(fams.size() - free_lim) * 0.12
		"miser":
			if gm != null:
				var sun_n: = int(gm.get("current_sun"))
				var hoard_cap: = 12 if BrainLevelTraitService.has_special(rd, "miser_hoard_plus") else 8
				mult += float(mini(hoard_cap, int(floor(float(maxi(0, sun_n)) / 75.0)))) * 0.045
		"hyperactive":
			if rt != null:
				mult += float(int(rt.get("hyper_stacks"))) * 0.03
				if float(rt.get("hyper_idle_timer")) >= 8.0:
					mult -= 0.06 if BrainLevelTraitService.has_special(rd, "hyper_stack_cap") else 0.12
		"masochist":
			if rt != null:
				mult += float(int(rt.get("maso_stacks"))) * 0.06 + float(int(rt.get("maso_overdrive_stacks"))) * MasochistBloodHelper.OVERDRIVE_DMG_PER_STACK
		"bipolar":
			if rt != null:
				var ice_pen: = 0.0 if BrainLevelTraitService.has_special(rd, "bipolar_mastery") else -0.15
				mult += (0.35 if str(rt.get("bipolar_stance")) == "red" else ice_pen)
	return maxf(0.45, mult)


static func get_global_speed_mult(rd: Node, rt: Node, brain_id: String, gm: Node = null) -> float:
	if brain_id == "":
		return 1.0
	var mult: = 1.0
	match brain_id:
		"minimalist":
			var eff_gm: Node = gm if gm != null else (rt.get("game_manager") as Node if rt != null else null)
			mult += MinimalistCombatHelper.get_empty_slot_speed_bonus(eff_gm, rd)
		"ocd":
			var st: = int(rt.get("ocd_stacks")) if rt else 0
			var bs: Dictionary = rd.get("brain_state") if rd and rd.get("brain_state") is Dictionary else {}
			mult += float(st) * 0.02 + float(int(bs.get("ocd_perm", 0))) * 0.015
			if rt != null and float(rt.get("ocd_tilt_timer")) > 0.0:
				mult -= 0.1
		"miser":
			if rt != null and float(rt.get("miser_ache_timer")) > 0.0:
				mult -= 0.12
		"hyperactive":
			if rt != null:
				mult += float(int(rt.get("hyper_stacks"))) * 0.04
				if float(rt.get("hyper_idle_timer")) >= 8.0:
					mult -= 0.04 if BrainLevelTraitService.has_special(rd, "hyper_stack_cap") else 0.08
		"warlord":
			if rt != null and float(rt.get("warlord_frenzy_timer")) > 0.0:
				mult += 0.12
		"bipolar":
			if rt != null and str(rt.get("bipolar_stance")) == "red":
				mult += 0.15
		"masochist":
			if rt != null:
				mult += float(int(rt.get("maso_overdrive_stacks"))) * MasochistBloodHelper.OVERDRIVE_SPD_PER_STACK
	return maxf(0.45, mult)


static func get_plant_local_mult(plant: Node, stat: String, gm: Node, brain_id: String) -> float:
	var stack_m: = PlantStackService.get_stat_mult(plant, stat)
	if brain_id == "" or plant == null or plant.get("plant_data") == null:
		return stack_m
	if not (stat in ["attack_damage", "explosion_damage", "attack_cooldown", "max_health", "sun_production"]):
		return stack_m
	var pd: PlantData = plant.get("plant_data") as PlantData
	var gp: Vector2i = plant.get("grid_pos") if plant.get("grid_pos") is Vector2i else Vector2i(-1, -1)
	var grid: Node = gm.get("grid_manager") if gm else null
	var dmg_m: = 1.0
	var spd_m: = 1.0
	var hp_m: = 1.0
	var sun_m: = 1.0
	match brain_id:
		"ocd":
			if gp.y >= 0 and gp.y != 2 and grid != null:
				var mirror: = grid.call("get_plant_at", 4 - gp.y, gp.x) as Node
				if mirror != null and is_instance_valid(mirror) and mirror.get("plant_data") != null and (mirror.get("plant_data") as PlantData).plant_id == pd.plant_id:
					dmg_m += 0.08
					spd_m += 0.06
				else:
					dmg_m -= 0.06 if BrainLevelTraitService.has_special(null, "ocd_grace_plus") else 0.12
		"monochrome":
			if grid != null and gp.x >= 0:
				var allow_diag: = BrainLevelTraitService.has_special(null, "mono_diag")
				var adj: = PlantFamilyService.get_adjacent_family_count(plant, grid, allow_diag)
				var bonus: = PlantFamilyService.get_adj_bonus(PlantFamilyService.get_family_id(pd), adj)
				dmg_m += float(bonus["dmg"])
				spd_m += float(bonus["spd"])
				hp_m += float(bonus["hp"])
				sun_m += float(bonus["sun"])
		"chaos_seed":
			if bool(plant.get_meta("chaos_morphed", false)):
				var b: = RandomPlantMorphService.get_morph_buff_pct() + float(plant.get_meta(ChaosShovelHelper.META_LUCKY_BONUS, 0.0))
				dmg_m += b;spd_m += b;hp_m += b
		"tactician":
			return TacticianCommandHelper.get_plant_oc_mult(plant, stat) * stack_m
	if stat == "attack_cooldown":
		return (1.0 / maxf(0.45, spd_m)) * stack_m
	if stat == "max_health":
		return maxf(0.5, hp_m) * stack_m
	if stat == "sun_production":
		return maxf(0.5, sun_m) * stack_m
	return maxf(0.45, dmg_m) * stack_m


static func get_mirror_bite_mult(plant: Node, grid: Node) -> float:
	if plant == null or grid == null or BrainTraitService.get_active_brain_id() != "ocd" or not BrainLevelTraitService.has_special(null, "ocd_mirror_shield"):
		return 1.0
	var gp: Vector2i = plant.get("grid_pos") if plant.get("grid_pos") is Vector2i else Vector2i(-1, -1)
	if gp.y < 0 or gp.y == 2:
		return 1.0
	var pd: = plant.get("plant_data") as PlantData
	var mirror: = grid.call("get_plant_at", 4 - gp.y, gp.x) as Node
	if pd != null and mirror != null and is_instance_valid(mirror) and mirror.get("plant_data") != null and (mirror.get("plant_data") as PlantData).plant_id == pd.plant_id:
		return 0.85
	return 1.0


static func apply_bipolar_blue_slow(zombie: Node) -> void:
	if zombie == null or not is_instance_valid(zombie) or not bool(zombie.get("is_active")):
		return
	if BrainTraitService.get_active_brain_id() != "bipolar":
		return
	var brt := BrainTraitService.get_runtime()
	if brt == null or str(brt.get("bipolar_stance")) != "blue":
		return
	if bool(zombie.get("is_slowed")) and float(zombie.get("slow_amount")) > 0.25:
		ZombieSlowSlotsHelper.extend_active_timer(zombie, 2.0)
	elif zombie.has_method("apply_slow"):
		zombie.call("apply_slow", 0.25, 2.0, "bipolar_blue")
