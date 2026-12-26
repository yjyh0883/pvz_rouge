extends RefCounted
class_name SecretSeedService

## 彩蛋种子局级运行时调度服务（零 Autoload 静态引用，状态存入 run_modifiers["secret_seed"]）

const STATE_KEY := "secret_seed"
const MODE_ID := "secret_seed"
const STATE_VERSION := 1


static func _resolve_rd(rd: Node = null) -> Node:
	if rd != null: return rd
	var ml := Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("RunData") if ml != null else null


static func get_state(rd: Node = null) -> Dictionary:
	var use_rd := _resolve_rd(rd)
	if use_rd == null: return {}
	var v: Variant = RunModifierHelper.get_mods(use_rd).get(STATE_KEY, {})
	return v as Dictionary if v is Dictionary else {}


static func is_active(rd: Node = null) -> bool: return not get_state(rd).is_empty() and get_id(rd) != ""
static func get_id(rd: Node = null) -> String: return str(get_state(rd).get("id", ""))
static func get_display_seed(rd: Node = null) -> String: return str(get_state(rd).get("display_seed", ""))


static func ensure_state_compat(rd: Node) -> void:
	if rd == null: return
	var mods := RunModifierHelper.get_mods(rd)
	if not mods.has(STATE_KEY) or not (mods[STATE_KEY] is Dictionary): return
	var st := mods[STATE_KEY] as Dictionary
	if str(st.get("id", "")) == "": return
	st["version"] = int(st.get("version", STATE_VERSION))
	if not (st.get("upgrades", null) is Array): st["upgrades"] = []
	if not (st.get("chaos_active_pair", null) is Array): st["chaos_active_pair"] = []
	for k: String in ["party_boon", "vampire_tool_picked"]:
		if not st.has(k): st[k] = ""
	for k: String in ["party_free_used", "vampire_second_granted"]:
		if not st.has(k): st[k] = false
	RunModifierHelper.set_mod(rd, "mode_id", MODE_ID)
	RunModifierHelper.set_mod(rd, "challenge_id", str(st["id"]))


static func has_rule(rule_id: String, rd: Node = null) -> bool:
	var st := get_state(rd)
	if st.is_empty(): return false
	var sid := str(st.get("id", ""))
	if sid == rule_id: return true
	if sid == "dave_chaos":
		var pair_v: Variant = st.get("chaos_active_pair", [])
		return (pair_v is Array) and (rule_id in (pair_v as Array))
	return false


static func has_upgrade(upg_id: String, rd: Node = null) -> bool:
	var upgs_v: Variant = get_state(rd).get("upgrades", [])
	return (upgs_v is Array) and (upg_id in (upgs_v as Array))


static func grant_upgrade(rd: Node, upg_id: String) -> void:
	var st := get_state(rd)
	if st.is_empty() or upg_id == "": return
	var upgs: Array = (st.get("upgrades", []) as Array).duplicate()
	if not (upg_id in upgs):
		upgs.append(upg_id); st["upgrades"] = upgs
		RunModifierHelper.set_mod(rd, STATE_KEY, st)
	var info := _find_upgrade_def(upg_id)
	if not info.is_empty() and rd != null and rd.has_method("record_buff_acquired"):
		rd.call("record_buff_acquired", "彩蛋·" + str(info.get("title", upg_id)), str(info.get("desc", "")), "secret_seed")


static func _find_upgrade_def(upg_id: String) -> Dictionary:
	for sid: String in SecretSeedCatalog.ALL_IDS:
		for uv in (SecretSeedCatalog.get_def(sid).get("upgrades", []) as Array):
			if str((uv as Dictionary).get("id", "")) == upg_id: return uv as Dictionary
	return {}


static func get_act_upgrade_choices(rd: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var st := get_state(rd)
	if st.is_empty(): return out
	var upgs_v: Variant = SecretSeedCatalog.get_def(str(st.get("id", ""))).get("upgrades", [])
	if upgs_v is Array:
		for uv in (upgs_v as Array):
			var d := (uv as Dictionary).duplicate(true)
			d["owned"] = has_upgrade(str(d.get("id", "")), rd)
			out.append(d)
	return out


static func apply_run_start(rd: Node, parsed: Dictionary) -> void:
	if rd == null or not bool(parsed.get("is_secret", false)): return
	var sid := str(parsed.get("secret_id", ""))
	if sid == "" or SecretSeedCatalog.get_def(sid).is_empty(): return
	var st := {
		"id": sid, "version": STATE_VERSION, "raw_input": str(parsed.get("raw", "")),
		"display_seed": str(parsed.get("display_seed", "")), "upgrades": [],
		"party_boon": "", "party_free_used": false,
		"vampire_tool_picked": "", "vampire_second_granted": false, "chaos_active_pair": [],
	}
	RunModifierHelper.set_mod(rd, STATE_KEY, st)
	RunModifierHelper.set_mod(rd, "mode_id", MODE_ID)
	RunModifierHelper.set_mod(rd, "challenge_id", sid)
	SecretSeedMetaService.mark_discovered(sid)
	var def := SecretSeedCatalog.get_def(sid)
	if rd.has_method("record_buff_acquired"):
		rd.call("record_buff_acquired", "彩蛋·" + str(def.get("name", sid)), str(def.get("sticker_name", "")), "secret_seed")
	if sid == "blood_moon": RunModifierHelper.set_mod(rd, "forced_night", true)
	elif sid == "party_time": (load("res://scripts/secret_seeds/secret_seed_party.gd") as Script).call("on_act_enter", rd, 1)
	elif sid == "waterworld": (load("res://scripts/secret_seeds/secret_seed_waterworld.gd") as Script).call("on_run_start", rd)
	elif sid == "dave_chaos": roll_chaos_pair_for_node(rd, null)


static func on_act_advance(rd: Node, new_act: int) -> void:
	if not is_active(rd): return
	if has_rule("party_time", rd): (load("res://scripts/secret_seeds/secret_seed_party.gd") as Script).call("on_act_enter", rd, new_act)
	if has_rule("blood_moon", rd): (load("res://scripts/secret_seeds/secret_seed_vampire.gd") as Script).call("on_act_enter", rd, new_act)


static func roll_chaos_pair_for_node(rd: Node, node: Object) -> Array[String]:
	var out: Array[String] = []
	var st := get_state(rd)
	if st.is_empty() or str(st.get("id", "")) != "dave_chaos": return out
	var pairs := SecretSeedCatalog.get_chaos_compat_pairs()
	var fl := int(node.get("wave_num")) if (node != null and node.get("wave_num") != null) else int(rd.get("current_wave"))
	var rng := RunRngService.derive_rng(int(rd.get("run_seed")), "dave_chaos_pair", maxi(1, int(rd.get("current_act"))), fl, 0)
	var pick := pairs[rng.randi() % pairs.size()] as Array
	out.append(str(pick[0])); out.append(str(pick[1]))
	st["chaos_active_pair"] = out
	RunModifierHelper.set_mod(rd, STATE_KEY, st)
	return out


static func allows_zombie_id(zid: String, rd: Node = null) -> bool:
	if not is_active(rd): return false
	if has_rule("mirror_lawn", rd) and zid in ["peashooter_zombie", "wallnut_zombie", "gatling_zombie", "jalapeno_zombie"]: return true
	if has_rule("waterworld", rd) and zid in ["duck_tube", "duck_cone", "duck_bucket", "dolphin_rider", "whirlpool_diver", "canal_diver", "canal_lifeguard", "canal_harpooner", "canal_sailor"]: return true
	return has_rule("party_time", rd) and zid in ["disco_dancing", "disco_backup_dancer", "yeti_treasure"]


static func get_shop_offer_count(rd: Node, base_count: int) -> int:
	return maxi(base_count, 6) if has_rule("party_time", rd) else base_count


static func get_shop_free_reroll_bonus(rd: Node) -> int:
	if not has_rule("party_time", rd): return 0
	var bonus := 2 if (maxi(1, int(rd.get("current_act"))) if rd != null else 1) >= 3 else 1
	if has_upgrade("party_super_shop", rd): bonus += 1
	if str(get_state(rd).get("party_boon", "")) == "crazy_sale": bonus += 1
	return bonus


static func get_shop_rarity_mult(rd: Node, rarity: String) -> float:
	if not has_rule("party_time", rd) or not (rarity in ["rare", "epic", "legend"]): return 1.0
	var m := 1.5 if (maxi(1, int(rd.get("current_act"))) if rd != null else 1) == 1 else 2.0
	return m * (1.5 if has_upgrade("party_legend_luck", rd) else 1.0)


static func get_plant_weight_mult(rd: Node, pid: String) -> float:
	var m := 1.0
	if has_rule("painful", rd) and pid in ["magnet_shroom", "fume_shroom", "gloom_shroom"]: m *= 1.4
	if has_rule("blood_moon", rd) and pid in ["garlic", "plantern", "sun_shroom"]: m *= 2.0
	if has_rule("waterworld", rd) and pid in ["lily_pad", "cattail", "sea_shroom"]: m *= 2.2
	if has_rule("mirror_lawn", rd) and pid == "imitater": m *= 3.0
	if has_rule("bowling_nuts", rd) and pid in ["wallnut", "explode_o_nut", "giant_wallnut"]: m *= 2.0
	return m


static func get_item_weight_mult(rd: Node, it: ItemData) -> float:
	if it == null: return 1.0
	var m := get_shop_rarity_mult(rd, it.rarity)
	if has_rule("painful", rd) and (it.item_id in ["lead_pea_clip", "tungsten_rifling", "heavy_muzzle_brake", "mag_armor_core"] or ("heavy_ordnance" in it.synergy_tags)): m *= 1.4
	return m


static func get_yeti_chance_mult(rd: Node) -> float:
	if not has_rule("party_time", rd): return 1.0
	if has_upgrade("party_yeti_feast", rd): return 4.0
	return 2.0 if (maxi(1, int(rd.get("current_act"))) if rd != null else 1) <= 1 else 3.0


static func get_enemy_hp_mult(rd: Node) -> float:
	var m := 1.0
	if has_rule("party_time", rd):
		var act := maxi(1, int(rd.get("current_act"))) if rd != null else 1
		m *= 1.0 if act <= 1 else (1.10 if act == 2 else 1.25)
	return m * (0.80 if has_rule("bowling_nuts", rd) else 1.0)


static func get_enemy_count_mult(rd: Node) -> float:
	var m := 1.0
	if has_rule("party_time", rd):
		var act := maxi(1, int(rd.get("current_act"))) if rd != null else 1
		m *= 1.05 if act <= 1 else (1.15 if act == 2 else 1.25)
	return m * (1.40 if has_rule("bowling_nuts", rd) else 1.0)


static func get_plant_local_mult(plant: Node, stat: String) -> float:
	if plant == null or not is_active(): return 1.0
	var pd := plant.get("plant_data") as PlantData
	var pid := pd.plant_id if pd != null else ""
	if stat == "attack_cooldown":
		var spd := 1.0
		if has_rule("waterworld"):
			if pid in ["lily_pad", "cattail", "sea_shroom"]: spd *= 1.30 if has_upgrade("water_aquatic_surge") else 1.15
			if has_upgrade("water_lily_bloom") and pid != "lily_pad" and plant.is_inside_tree():
				var grid := plant.get_tree().get_first_node_in_group("grid_manager")
				if grid != null and grid.has_method("get_cell") and (plant.get("grid_pos") is Vector2i):
					var gp := plant.get("grid_pos") as Vector2i
					var c: Node = grid.call("get_cell", gp.y, gp.x) as Node
					if c != null and bool(c.call("has_carrier")): spd *= 1.12
		if has_rule("blood_moon") and plant.is_inside_tree():
			var gm := plant.get_tree().get_first_node_in_group("game_manager")
			if gm != null and BattleClock.now_ms() < int(gm.get_meta("blood_hunter_haste_ms", 0)): spd *= 1.10
		return 1.0 / maxf(0.25, spd)
	if stat in ["attack_damage", "explosion_damage"]:
		var m := (1.20 if (has_rule("waterworld") and has_upgrade("water_aquatic_surge") and pid in ["lily_pad", "cattail", "sea_shroom"]) else 1.0)
		if get_id() == "dave_chaos" and has_upgrade("painful_shockwave") and not has_rule("painful"): m *= 1.12
		return m
	return 1.0


static func get_card_sun_cost_mult(pd: PlantData) -> float:
	if pd != null and is_active() and has_rule("bowling_nuts") and pd.plant_id in ["wallnut", "explode_o_nut", "giant_wallnut"]: return 0.65
	return 1.0


static func get_card_cd_mult(pd: PlantData) -> float:
	if pd == null or not is_active(): return 1.0
	var m := 0.60 if (has_rule("bowling_nuts") and pd.plant_id in ["wallnut", "explode_o_nut", "giant_wallnut"]) else 1.0
	if pd.plant_id == "lily_pad" and has_rule("waterworld"): m *= 0.60
	elif pd.plant_id == "sun_shroom" and has_rule("blood_moon"): m *= 0.85
	elif pd.plant_id == "imitater" and has_rule("mirror_lawn") and has_upgrade("mirror_clone_echo"): m *= 0.75
	return m
