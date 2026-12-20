extends RefCounted
class_name BrainTraitModifiers

## 大脑倾向战斗乘区与单株局部加成计算（供 BrainTraitService 委派，严守 <=300 行）


static func get_live_crit_bonus(gm: Node, brain_id: String) -> float:
	if gm == null or gm.get("grid_manager") == null:
		return 0.0
	var plants: Array = (gm.get("grid_manager") as Node).call("get_all_plants")
	if brain_id == "minimalist":
		var cnt := 0
		for p_v in plants:
			if not CarrierHelper.is_carrier_plant(p_v as Node):
				cnt += 1
		var thr := 10 if BrainLevelTraitService.has_special(null, "minimalist_cap_plus") else 8
		return 0.12 if cnt <= thr else 0.0
	if brain_id == "monochrome" and BrainLevelTraitService.has_special(null, "mono_cluster_crit"):
		var fam_counts := PlantFamilyService.count_active_families(gm.get("grid_manager") as Node)
		for fid_v in fam_counts:
			if int(fam_counts[fid_v]) >= 4:
				return 0.12
	return 0.0


static func get_global_damage_mult(rd: Node, gm: Node, rt: Node, brain_id: String) -> float:
	if brain_id == "":
		return 1.0
	var mult := 1.0
	match brain_id:
		"ocd":
			var st := int(rt.get("ocd_stacks")) if rt else 0
			var bs: Dictionary = rd.get("brain_state") if rd and rd.get("brain_state") is Dictionary else {}
			mult += float(st) * 0.03 + float(int(bs.get("ocd_perm", 0))) * 0.02
		"monochrome":
			if gm != null and gm.get("grid_manager") != null:
				var fams := PlantFamilyService.count_active_families(gm.get("grid_manager") as Node)
				var free_lim := 3 if BrainLevelTraitService.has_special(rd, "mono_kind_cap") else 2
				if fams.size() > free_lim:
					mult -= float(fams.size() - free_lim) * 0.12
		"miser":
			if gm != null:
				var sun_n := int(gm.get("current_sun"))
				var hoard_cap := 12 if BrainLevelTraitService.has_special(rd, "miser_hoard_plus") else 8
				mult += float(mini(hoard_cap, int(floor(float(maxi(0, sun_n)) / 100.0)))) * 0.045
		"hyperactive":
			if rt != null:
				mult += float(int(rt.get("hyper_stacks"))) * 0.03
				if float(rt.get("hyper_idle_timer")) >= 6.0:
					mult -= 0.09 if BrainLevelTraitService.has_special(rd, "hyper_stack_cap") else 0.18
		"masochist":
			if rt != null:
				mult += float(int(rt.get("maso_stacks"))) * 0.04
		"bipolar":
			if rt != null:
				var blue_pen := 0.0 if BrainLevelTraitService.has_special(rd, "bipolar_mastery") else -0.20
				mult += (0.32 if str(rt.get("bipolar_stance")) == "red" else blue_pen)
	return maxf(0.45, mult)


static func get_global_speed_mult(rd: Node, rt: Node, brain_id: String) -> float:
	if brain_id == "":
		return 1.0
	var mult := 1.0
	match brain_id:
		"ocd":
			var st := int(rt.get("ocd_stacks")) if rt else 0
			var bs: Dictionary = rd.get("brain_state") if rd and rd.get("brain_state") is Dictionary else {}
			mult += float(st) * 0.02 + float(int(bs.get("ocd_perm", 0))) * 0.015
			if rt != null and float(rt.get("ocd_tilt_timer")) > 0.0:
				mult -= 0.10
		"miser":
			if rt != null and float(rt.get("miser_ache_timer")) > 0.0:
				mult -= 0.20
		"hyperactive":
			if rt != null:
				mult += float(int(rt.get("hyper_stacks"))) * 0.04
				if float(rt.get("hyper_idle_timer")) >= 6.0:
					mult -= 0.06 if BrainLevelTraitService.has_special(rd, "hyper_stack_cap") else 0.12
		"warlord":
			if rt != null and float(rt.get("warlord_frenzy_timer")) > 0.0:
				mult += 0.12
		"bipolar":
			if rt != null and str(rt.get("bipolar_stance")) == "red":
				mult += 0.15
	return maxf(0.45, mult)


static func get_plant_local_mult(plant: Node, stat: String, gm: Node, brain_id: String) -> float:
	var stack_m := PlantStackService.get_stat_mult(plant, stat)
	if brain_id == "" or plant == null or plant.get("plant_data") == null:
		return stack_m
	if not (stat in ["attack_damage", "explosion_damage", "attack_cooldown", "max_health", "sun_production"]):
		return stack_m
	var pd: PlantData = plant.get("plant_data") as PlantData
	var gp: Vector2i = plant.get("grid_pos") if plant.get("grid_pos") is Vector2i else Vector2i(-1, -1)
	var grid: Node = gm.get("grid_manager") if gm else null
	var dmg_m := 1.0
	var spd_m := 1.0
	var hp_m := 1.0
	var sun_m := 1.0
	match brain_id:
		"ocd":
			if gp.y >= 0 and gp.y != 2 and grid != null:
				var mirror := grid.call("get_plant_at", 4 - gp.y, gp.x) as Node
				if mirror != null and is_instance_valid(mirror) and mirror.get("plant_data") != null and (mirror.get("plant_data") as PlantData).plant_id == pd.plant_id:
					dmg_m += 0.08
					spd_m += 0.06
				else:
					dmg_m -= 0.06 if BrainLevelTraitService.has_special(null, "ocd_grace_plus") else 0.12
		"monochrome":
			if grid != null and gp.x >= 0:
				var allow_diag := BrainLevelTraitService.has_special(null, "mono_diag")
				var adj := PlantFamilyService.get_adjacent_family_count(plant, grid, allow_diag)
				var bonus := PlantFamilyService.get_adj_bonus(PlantFamilyService.get_family_id(pd), adj)
				dmg_m += float(bonus["dmg"])
				spd_m += float(bonus["spd"])
				hp_m += float(bonus["hp"])
				sun_m += float(bonus["sun"])
		"tactician":
			var now := BattleClock.now_ms()
			if plant.has_meta("oc_until_ms") and now < int(plant.get_meta("oc_until_ms", -1)):
				dmg_m += 0.15
				spd_m += 0.35
			elif pd.plant_type in ["attacker", "trap"] and plant.has_meta("last_moved_ms"):
				var last_mv := int(plant.get_meta("last_moved_ms", 0))
				var still_ms := 55000 if BrainLevelTraitService.has_special(null, "tactician_global_focus") else 35000
				if (now - last_mv) > still_ms:
					dmg_m -= 0.12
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
	var pd := plant.get("plant_data") as PlantData
	var mirror := grid.call("get_plant_at", 4 - gp.y, gp.x) as Node
	if pd != null and mirror != null and is_instance_valid(mirror) and mirror.get("plant_data") != null and (mirror.get("plant_data") as PlantData).plant_id == pd.plant_id:
		return 0.85
	return 1.0
