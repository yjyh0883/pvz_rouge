extends RefCounted
class_name BrainTraitModifiers

## 大脑倾向战斗乘区与单株局部加成计算（供 BrainTraitService 委派，严守 <=300 行）


static func get_live_crit_bonus(gm: Node, brain_id: String) -> float:
	if brain_id != "minimalist" or gm == null or gm.get("grid_manager") == null:
		return 0.0
	var plants: Array = (gm.get("grid_manager") as Node).call("get_all_plants")
	var cnt := 0
	for p_v in plants:
		if not CarrierHelper.is_carrier_plant(p_v as Node):
			cnt += 1
	return 0.12 if cnt <= 8 else 0.0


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
				var kinds := {}
				for p_v in (gm.get("grid_manager") as Node).call("get_all_plants"):
					var pd: PlantData = p_v.get("plant_data") as PlantData
					if pd != null and not CarrierHelper.is_carrier_data(pd) and pd.plant_type != "bomber":
						var key := pd.upgrade_from if pd.upgrade_from != "" else pd.plant_id
						kinds[key] = true
				if kinds.size() > 3:
					mult -= float(kinds.size() - 3) * 0.10
		"miser":
			if gm != null:
				var sun_n := int(gm.get("current_sun"))
				mult += float(mini(8, int(floor(float(maxi(0, sun_n)) / 100.0)))) * 0.045
		"hyperactive":
			if rt != null:
				mult += float(int(rt.get("hyper_stacks"))) * 0.03
				if float(rt.get("hyper_idle_timer")) >= 6.0:
					mult -= 0.18
		"masochist":
			if rt != null:
				mult += float(int(rt.get("maso_stacks"))) * 0.04
		"bipolar":
			if rt != null:
				mult += (0.32 if str(rt.get("bipolar_stance")) == "red" else -0.20)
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
					mult -= 0.12
		"bipolar":
			if rt != null and str(rt.get("bipolar_stance")) == "red":
				mult += 0.15
	return maxf(0.45, mult)


static func get_plant_local_mult(plant: Node, stat: String, gm: Node, brain_id: String) -> float:
	if brain_id == "" or plant == null or plant.get("plant_data") == null:
		return 1.0
	if not (stat in ["attack_damage", "explosion_damage", "attack_cooldown"]):
		return 1.0
	var pd: PlantData = plant.get("plant_data") as PlantData
	var gp: Vector2i = plant.get("grid_pos") if plant.get("grid_pos") is Vector2i else Vector2i(-1, -1)
	var grid: Node = gm.get("grid_manager") if gm else null
	var dmg_m := 1.0
	var spd_m := 1.0
	match brain_id:
		"ocd":
			if gp.y >= 0 and gp.y != 2 and grid != null:
				var mirror := grid.call("get_plant_at", 4 - gp.y, gp.x) as Node
				if mirror != null and is_instance_valid(mirror) and mirror.get("plant_data") != null and (mirror.get("plant_data") as PlantData).plant_id == pd.plant_id:
					dmg_m += 0.08
					spd_m += 0.06
				else:
					dmg_m -= 0.12
		"monochrome":
			if grid != null and gp.x >= 0:
				var adj := 0
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nb := grid.call("get_plant_at", gp.y + d.y, gp.x + d.x) as Node
					if nb != null and is_instance_valid(nb) and nb.get("plant_data") != null and (nb.get("plant_data") as PlantData).plant_id == pd.plant_id:
						adj += 1
				dmg_m += float(adj) * 0.05
				spd_m += float(adj) * 0.06
		"tactician":
			var now := BattleClock.now_ms()
			if plant.has_meta("oc_until_ms") and now < int(plant.get_meta("oc_until_ms", -1)):
				dmg_m += 0.15
				spd_m += 0.35
			elif pd.plant_type in ["attacker", "trap"] and plant.has_meta("last_moved_ms"):
				var last_mv := int(plant.get_meta("last_moved_ms", 0))
				if (now - last_mv) > 35000:
					dmg_m -= 0.12
	if stat == "attack_cooldown":
		return 1.0 / maxf(0.45, spd_m)
	return maxf(0.45, dmg_m)
