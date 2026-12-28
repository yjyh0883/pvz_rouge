extends RefCounted
class_name BuildArchetypeService

const THORNS_SCALE: float = 0.12

## 六大肉鸽流派定义、机制参数聚合、动态流派识别与商店/芯片引导（无裸 Autoload 引用）

const ARCHETYPES := {
	"control": {
		"id": "control", "name": "控制流", "title": "寒霜黄油控场",
		"hero_id": "frost_gunner", "color": Color(0.42, 0.88, 1.0, 1.0),
		"core_plants": ["snow_pea", "ice_shroom", "kernel_pult", "winter_melon", "spikeweed", "tall_nut"],
		"core_items": ["butter_jar", "shatter_prism", "frost_core", "cryo_crystal"],
		"core_tags": ["frost", "defender"],
		"loop_desc": "冰冻减速 + 黄油定身 + 地刺易伤 + 碎冰连锁",
	},
	"ash": {
		"id": "ash", "name": "灰烬流", "title": "高频爆破永动",
		"hero_id": "pyro_trapper", "color": Color(1.0, 0.45, 0.24, 1.0),
		"core_plants": ["cherry_bomb", "jalapeno", "doom_shroom", "squash", "potato_mine", "ice_shroom", "imitater"],
		"core_items": ["ash_hourglass", "phoenix_fuse", "blast_detonator", "lucky_clover"],
		"core_tags": ["bomber"],
		"loop_desc": "灰烬冷却压缩 + 击杀返阳 + 击杀缩冷 + 二次余震",
	},
	"fortress": {
		"id": "fortress", "name": "堡垒流", "title": "钢铁反伤震荡",
		"hero_id": "iron_fort", "color": Color(0.92, 0.72, 0.28, 1.0),
		"core_plants": ["wallnut", "tall_nut", "pumpkin", "garlic", "chomper", "spikeweed", "spikerock"],
		"core_items": ["aegis_resonator", "spiky_bark", "bastion_plate", "iron_pot"],
		"core_tags": ["defender"],
		"loop_desc": "高血荆棘反伤 + 承伤震荡自愈 + 掩护后排加速",
	},
	"barrage": {
		"id": "barrage", "name": "弹幕流", "title": "狂风齐射弹射",
		"hero_id": "gardener", "color": Color(0.50, 0.96, 0.44, 1.0),
		"core_plants": ["peashooter", "repeater", "gatling_pea", "threepeater", "cabbage_pult", "melon_pult", "starfruit", "torchwood"],
		"core_items": ["ricochet_pod", "star_compass", "blaze_brazier", "pressure_nozzle"],
		"core_tags": ["shooter"],
		"loop_desc": "概率额外齐射 + 暴击追踪弹射 + 满屏高速压制",
	},
	"solar": {
		"id": "solar", "name": "阳能流", "title": "富贵过载天罚",
		"hero_id": "sun_tycoon", "color": Color(1.0, 0.88, 0.22, 1.0),
		"core_plants": ["sunflower", "twin_sunflower", "sun_shroom", "marigold", "gold_magnet", "threepeater", "cherry_bomb"],
		"core_items": ["solar_capacitor", "sun_prism", "golden_fertilizer"],
		"core_tags": ["producer"],
		"loop_desc": "余阳转化全队增伤 + 拾阳劈落天罚 + 高额余阳结转",
	},
	"swarm": {
		"id": "swarm", "name": "菌潮流", "title": "暗夜菌丝斩杀",
		"hero_id": "night_shroomer", "color": Color(0.76, 0.54, 1.0, 1.0),
		"core_plants": ["puff_shroom", "scaredy_shroom", "fume_shroom", "gloom_shroom", "sun_shroom", "ice_shroom", "hypno_shroom", "imitater"],
		"core_items": ["mycelium_network", "spore_censer", "night_dew", "fast_roots"],
		"core_tags": ["mushroom", "shooter"],
		"loop_desc": "铺场共鸣叠攻速 + 低血孢子斩杀",
	},
}

const HERO_TO_ARCHETYPE := {
	"frost_gunner": "control", "pyro_trapper": "ash", "iron_fort": "fortress",
	"gardener": "barrage", "sun_tycoon": "solar", "night_shroomer": "swarm",
}

const HERO_PASSIVES := {
	"frost_gunner": {"butter_chance": 0.14, "cc_vuln_pct": 0.20, "spike_cc_mult": 0.35},
	"pyro_trapper": {"ash_cdr_pct": 0.20, "ash_kill_sun": 12.0, "ash_kill_cd": 0.45},
	"iron_fort": {"thorns_hp_pct": 0.08, "fortress_wave_thresh": 220.0, "bastion_back_spd": 0.20},
	"gardener": {"extra_shot_chance": 0.16},
	"sun_tycoon": {"sun_to_dmg_per_100": 0.05, "sun_beam_every": 125.0, "sun_beam_dmg": 75.0},
	"night_shroomer": {"swarm_spd_per_plant": 0.025, "swarm_exec_pct": 0.22},
}

const ITEM_MECHANICS := {
	"butter_jar": {"butter_chance": 0.10, "cc_vuln_pct": 0.10},
	"shatter_prism": {"shatter_dmg": 75.0, "cc_vuln_pct": 0.18},
	"frost_core": {"cc_vuln_pct": 0.22},
	"ash_hourglass": {"ash_cdr_pct": 0.22, "ash_kill_sun": 12.0},
	"phoenix_fuse": {"ash_kill_cd": 0.80, "ash_aftershock": 0.45},
	"aegis_resonator": {"thorns_hp_pct": 0.08, "fortress_wave_thresh": 180.0, "fortress_heal_pct": 0.04},
	"spiky_bark": {"thorns_hp_pct": 0.05},
	"ricochet_pod": {"extra_shot_chance": 0.12, "crit_ricochet": 0.45},
	"solar_capacitor": {"sun_to_dmg_per_100": 0.07, "sun_beam_every": 100.0, "sun_beam_dmg": 85.0},
	"sun_prism": {"sun_to_dmg_per_100": 0.04},
	"mycelium_network": {"swarm_spd_per_plant": 0.025, "swarm_exec_pct": 0.15},
	"night_dew": {"swarm_spd_per_plant": 0.015},
	"star_compass": {"extra_shot_chance": 0.10},
	"blaze_brazier": {"ash_aftershock": 0.30, "crit_ricochet": 0.30},
	"bastion_plate": {"bastion_back_spd": 0.16, "thorns_hp_pct": 0.04},
	"spore_censer": {"swarm_spd_per_plant": 0.010},
	"blast_detonator": {"ash_cdr_pct": 0.14, "ash_kill_sun": 8.0},
	"cryo_crystal": {"cc_vuln_pct": 0.20, "shatter_dmg": 55.0},
}

const RELIC_MECHANICS := {
	"relic_butter_crown": {"butter_chance": 0.18, "cc_vuln_pct": 0.35, "shatter_dmg": 95.0},
	"relic_ash_core": {"ash_cdr_pct": 0.28, "ash_kill_sun": 16.0, "ash_aftershock": 0.50},
	"relic_bastion_heart": {"thorns_hp_pct": 0.10, "fortress_wave_thresh": 160.0, "fortress_heal_pct": 0.10},
	"relic_barrage_storm": {"extra_shot_chance": 0.25, "crit_ricochet": 0.50},
	"relic_mycelium_heart": {"swarm_spd_per_plant": 0.018, "swarm_exec_pct": 0.08},
	"relic_star_emblem": {"extra_shot_chance": 0.16, "crit_ricochet": 0.45},
	"relic_sun_vault": {"sun_to_dmg_per_100": 0.08, "sun_beam_every": 100.0, "sun_beam_dmg": 95.0},
}

const BUILD_CHIPS := [
	{"id": "chip_butter_coat", "arch": "control", "rarity": "rare", "title": "黄油涂抹", "stat_label": "定身概率 +12% · 受控易伤 +12% · 暴击 +4%", "mods": {"butter_chance": 0.12, "cc_vuln_pct": 0.12}, "stat_bonus": {"crit_chance": 0.04}},
	{"id": "chip_brittle_ice", "arch": "control", "rarity": "common", "title": "脆冰地刺", "stat_label": "受控易伤 +22% · 地刺对控场 +35% · 伤害 +5%", "mods": {"cc_vuln_pct": 0.22, "spike_cc_mult": 0.35}, "stat_bonus": {"damage_pct": 0.05}},
	{"id": "chip_frost_shatter", "arch": "control", "rarity": "epic", "title": "极寒碎裂", "stat_label": "受控爆裂 +85 冰伤 · 定身 +8% · 攻速 +6%", "mods": {"shatter_dmg": 85.0, "butter_chance": 0.08}, "stat_bonus": {"attack_speed_pct": 0.06}},
	{"id": "chip_ash_reload", "arch": "ash", "rarity": "common", "title": "余烬装填", "stat_label": "灰烬冷却 -18% · 击杀 +10☀ · 伤害 +6%", "mods": {"ash_cdr_pct": 0.18, "ash_kill_sun": 10.0}, "stat_bonus": {"damage_pct": 0.06}},
	{"id": "chip_ash_chain", "arch": "ash", "rarity": "epic", "title": "连锁殉爆", "stat_label": "灰烬 45% 余震 · 击杀缩冷 0.7s · 暴击 +5%", "mods": {"ash_aftershock": 0.45, "ash_kill_cd": 0.70}, "stat_bonus": {"crit_chance": 0.05}},
	{"id": "chip_bastion_wave", "arch": "fortress", "rarity": "rare", "title": "铁壁反震", "stat_label": "防御株反伤 +0.84%最大生命 · 震荡自愈 +6% · 生命 +10%", "mods": {"thorns_hp_pct": 0.07, "fortress_wave_thresh": 200.0, "fortress_heal_pct": 0.06}, "stat_bonus": {"plant_hp_pct": 0.10}},
	{"id": "chip_volley_storm", "arch": "barrage", "rarity": "common", "title": "狂风齐射", "stat_label": "射手额外齐射 +18% · 攻速 +6%", "mods": {"extra_shot_chance": 0.18}, "stat_bonus": {"attack_speed_pct": 0.06}},
	{"id": "chip_crit_bounce", "arch": "barrage", "rarity": "rare", "title": "暴击弹射", "stat_label": "暴击近敌弹射 65% · 暴击 +5%", "mods": {"crit_ricochet": 0.65}, "stat_bonus": {"crit_chance": 0.05}},
	{"id": "chip_solar_beam", "arch": "solar", "rarity": "rare", "title": "阳能天罚", "stat_label": "每100☀伤+6% · 累阳100天罚80 · 产阳 +8%", "mods": {"sun_to_dmg_per_100": 0.06, "sun_beam_every": 100.0, "sun_beam_dmg": 80.0}, "stat_bonus": {"sun_efficiency": 0.08}},
	{"id": "chip_mycelium_exec", "arch": "swarm", "rarity": "rare", "title": "菌丝斩杀", "stat_label": "每株+2%攻速（壳与载体各半株） · 24%斩杀 · 脑收益 +6", "mods": {"swarm_spd_per_plant": 0.02, "swarm_exec_pct": 0.24}, "stat_bonus": {"harvesting": 6.0}},
	{"id": "chip_star_volley", "arch": "barrage", "rarity": "rare", "title": "星芒齐射", "stat_label": "额外齐射 +14% · 暴击 +6% · 攻速 +5%", "mods": {"extra_shot_chance": 0.14}, "stat_bonus": {"crit_chance": 0.06, "attack_speed_pct": 0.05}},
	{"id": "chip_iron_aegis", "arch": "fortress", "rarity": "rare", "title": "高垒铁壁", "stat_label": "掩护后排攻速 +18% · 防御株反伤 +0.60%最大生命 · 生命 +14%", "mods": {"bastion_back_spd": 0.18, "thorns_hp_pct": 0.05}, "stat_bonus": {"plant_hp_pct": 0.14}},
]


static func _resolve_rd(run_data: Node) -> Node:
	if run_data != null:
		return run_data
	var ml := Engine.get_main_loop()
	return (ml as SceneTree).root.get_node_or_null("RunData") if ml is SceneTree else null


static func _merge_mods(out: Dictionary, mods: Dictionary) -> void:
	for k: String in mods:
		var v := float(mods[k])
		if k in ["fortress_wave_thresh", "sun_beam_every"]:
			var cur := float(out.get(k, 0.0))
			out[k] = v if cur <= 0.0 else minf(cur, v)
		else:
			out[k] = float(out.get(k, 0.0)) + v


static func get_active_profile(run_data: Node = null) -> Dictionary:
	var rd := _resolve_rd(run_data)
	var p := {
		"butter_chance": 0.0, "cc_vuln_pct": 0.0, "spike_cc_mult": 0.0, "shatter_dmg": 0.0,
		"ash_cdr_pct": 0.0, "ash_kill_sun": 0.0, "ash_kill_cd": 0.0, "ash_aftershock": 0.0,
		"thorns_hp_pct": 0.0, "fortress_wave_thresh": 0.0, "fortress_heal_pct": 0.0, "bastion_back_spd": 0.0,
		"extra_shot_chance": 0.0, "crit_ricochet": 0.0,
		"sun_to_dmg_per_100": 0.0, "sun_beam_every": 0.0, "sun_beam_dmg": 0.0,
		"swarm_spd_per_plant": 0.0, "swarm_exec_pct": 0.0,
	}
	if rd == null:
		return p
	var hid := str(rd.get("selected_hero_id"))
	var bid := str(rd.get("selected_brain_id")) if rd.get("selected_brain_id") != null else ""
	var spec_id := RunModifierHelper.get_specialty_id(rd)
	if bid == "" and HERO_PASSIVES.has(hid):
		_merge_mods(p, HERO_PASSIVES[hid] as Dictionary)
	elif spec_id != "":
		var sp_p := SpecialtyCatalog.get_passive(spec_id)
		if not sp_p.is_empty():
			_merge_mods(p, sp_p)

	var deck: Array = rd.call("get_battle_deck") if rd.has_method("get_battle_deck") else (rd.get("deck") if rd.get("deck") is Array else [])
	var items: Array = rd.get("owned_items") if rd.get("owned_items") is Array else []
	var tags := StatPipeline.get_tag_counts(deck, items)
	if int(tags.get("frost", 0)) >= 2: _merge_mods(p, {"cc_vuln_pct": 0.16, "butter_chance": 0.08})
	if int(tags.get("frost", 0)) >= 3: _merge_mods(p, {"shatter_dmg": 65.0})
	if int(tags.get("bomber", 0)) >= 2: _merge_mods(p, {"ash_cdr_pct": 0.15, "ash_kill_sun": 8.0})
	if int(tags.get("bomber", 0)) >= 3: _merge_mods(p, {"ash_kill_cd": 0.45, "ash_aftershock": 0.35})
	if int(tags.get("defender", 0)) >= 2: _merge_mods(p, {"thorns_hp_pct": 0.05})
	if int(tags.get("defender", 0)) >= 3: _merge_mods(p, {"bastion_back_spd": 0.15, "fortress_wave_thresh": 220.0})
	if int(tags.get("shooter", 0)) >= 3: _merge_mods(p, {"extra_shot_chance": 0.12})
	if int(tags.get("shooter", 0)) >= 5: _merge_mods(p, {"crit_ricochet": 0.55})
	if int(tags.get("producer", 0)) >= 2: _merge_mods(p, {"sun_to_dmg_per_100": 0.04})
	if int(tags.get("producer", 0)) >= 3: _merge_mods(p, {"sun_beam_every": 150.0, "sun_beam_dmg": 70.0})

	var seen_items: Dictionary = {}
	for iid_v in items:
		var iid := str(iid_v)
		if seen_items.has(iid): continue
		seen_items[iid] = true
		if ITEM_MECHANICS.has(iid): _merge_mods(p, ITEM_MECHANICS[iid] as Dictionary)
	if int(tags.get("producer", 0)) >= 3 and seen_items.has("sun_prism") and seen_items.has("solar_capacitor"):
		p["sun_to_dmg_per_100"] = float(p["sun_to_dmg_per_100"]) - 0.5 * float(ITEM_MECHANICS["sun_prism"]["sun_to_dmg_per_100"])
	var relics: Array = rd.get("boss_relics") if rd.get("boss_relics") is Array else []
	for rid_v in relics:
		var rid := str(rid_v)
		if RELIC_MECHANICS.has(rid): _merge_mods(p, RELIC_MECHANICS[rid] as Dictionary)
	var ups: Dictionary = rd.get("run_upgrades") if rd.get("run_upgrades") is Dictionary else {}
	for ch: Dictionary in BUILD_CHIPS:
		var cnt := int(ups.get(str(ch["id"]), 0))
		for _i: int in range(cnt):
			_merge_mods(p, ch["mods"] as Dictionary)

	p["butter_chance"] = clampf(float(p["butter_chance"]), 0.0, 0.38)
	p["cc_vuln_pct"] = clampf(float(p["cc_vuln_pct"]), 0.0, 0.85)
	p["ash_cdr_pct"] = clampf(float(p["ash_cdr_pct"]), 0.0, 0.65)
	p["ash_aftershock"] = clampf(float(p["ash_aftershock"]), 0.0, 1.0)
	p["thorns_hp_pct"] = clampf(float(p["thorns_hp_pct"]), 0.0, 0.20)
	p["fortress_heal_pct"] = clampf(float(p["fortress_heal_pct"]), 0.0, 0.14)
	p["extra_shot_chance"] = clampf(float(p["extra_shot_chance"]), 0.0, 0.55)
	p["crit_ricochet"] = clampf(float(p["crit_ricochet"]), 0.0, 0.65)
	p["swarm_exec_pct"] = clampf(float(p["swarm_exec_pct"]), 0.0, 0.32)
	return p


static func apply_mutator_chip(run_data: Node, chip: Dictionary) -> void:
	var rd := _resolve_rd(run_data)
	if rd == null or chip.is_empty():
		return
	var ups: Dictionary = rd.get("run_upgrades") if rd.get("run_upgrades") is Dictionary else {}
	var cid := str(chip.get("id", ""))
	ups[cid] = int(ups.get(cid, 0)) + 1
	rd.set("run_upgrades", ups)
	var sb: Dictionary = chip.get("stat_bonus", {}) as Dictionary
	if not sb.is_empty() and rd.has_method("apply_stat_deltas"):
		rd.call("apply_stat_deltas", sb)
	if rd.has_method("record_buff_acquired"):
		rd.call("record_buff_acquired", str(chip.get("title", cid)), str(chip.get("stat_label", "")), "chip")


static func detect_archetype(run_data: Node = null) -> Dictionary:
	var rd := _resolve_rd(run_data)
	var hid := str(rd.get("selected_hero_id")) if rd else "gardener"
	var bid := str(rd.get("selected_brain_id")) if (rd and rd.get("selected_brain_id") != null) else ""
	var spec_id := RunModifierHelper.get_specialty_id(rd) if rd else ""
	var base_arch := spec_id if spec_id != "" else ("" if bid != "" else str(HERO_TO_ARCHETYPE.get(hid, "barrage")))
	var base_bias := 2.6 if spec_id != "" else (2.2 if base_arch != "" else 0.0)
	var deck: Array = rd.call("get_battle_deck") if (rd and rd.has_method("get_battle_deck")) else (rd.get("deck") if (rd and rd.get("deck") is Array) else [])
	var items: Array = rd.get("owned_items") if (rd and rd.get("owned_items") is Array) else []
	var ups: Dictionary = rd.get("run_upgrades") if (rd and rd.get("run_upgrades") is Dictionary) else {}
	var owned_p := {}
	for s in deck: owned_p[str((s as Dictionary).get("plant_id", ""))] = int((s as Dictionary).get("star", 1))
	var tags := StatPipeline.get_tag_counts(deck, items)

	var best_id := base_arch if base_arch != "" else "control"; var best_score := -1.0
	for aid: String in ARCHETYPES:
		var a: Dictionary = ARCHETYPES[aid]
		var sc := base_bias if (base_arch != "" and aid == base_arch) else 0.0
		for pid: String in (a["core_plants"] as Array):
			if owned_p.has(pid): sc += 1.8 + float(int(owned_p[pid]) - 1) * 0.5
		for iid: String in (a["core_items"] as Array):
			if iid in items: sc += 2.2
		for tg: String in (a["core_tags"] as Array):
			sc += float(int(tags.get(tg, 0))) * 0.9
		for ch: Dictionary in BUILD_CHIPS:
			if str(ch["arch"]) == aid and ups.has(str(ch["id"])): sc += 2.0 * float(int(ups[str(ch["id"])]))
		if sc > best_score:
			best_score = sc; best_id = aid

	var arch: Dictionary = ARCHETYPES[best_id]
	var stage_lbl := "核心成型" if best_score >= 9.0 else ("构筑推进" if best_score >= 5.0 else "流派雏形")
	var missing := ""
	for pid: String in (arch["core_plants"] as Array):
		if not owned_p.has(pid):
			missing = pid; break
	return {"primary_id": best_id, "specialty_id": spec_id, "primary_name": "%s·%s" % [str(arch["name"]), str(arch["title"])], "short_name": str(arch["name"]), "color": arch["color"], "stage_label": stage_lbl, "score": best_score, "missing_plant_id": missing, "core_plants": arch["core_plants"], "core_items": arch["core_items"], "loop_desc": str(arch["loop_desc"])}


static func pick_level_up_chips(run_data: Node, count: int = 2, rng: RandomNumberGenerator = null) -> Array[Dictionary]:
	var det := detect_archetype(run_data)
	var pid := str(det["primary_id"])
	var pri: Array[Dictionary] = []; var other: Array[Dictionary] = []
	for ch: Dictionary in BUILD_CHIPS:
		var c := ch.duplicate(true)
		var aname := str((ARCHETYPES[str(c["arch"])] as Dictionary)["name"])
		c["kind"] = "mutator"; c["arch_name"] = aname; c["stat"] = "mutator"; c["val"] = 1.0
		if str(c["arch"]) == pid: pri.append(c)
		else: other.append(c)
	var r := rng if rng != null else RunRngService.next_for_run(run_data, "level_up_chip")
	RunRngService.shuffle_array(pri, r); RunRngService.shuffle_array(other, r)
	var out: Array[Dictionary] = []
	if not pri.is_empty(): out.append(pri[0])
	if out.size() < count and not other.is_empty(): out.append(other[0])
	return out


static func get_carryover_sun_cap(run_data: Node = null) -> int:
	var prof := get_active_profile(run_data)
	return (95 if float(prof.get("sun_to_dmg_per_100", 0.0)) > 0.0 else 50) + ItemRelicBonusHelper.get_carryover_sun_bonus(run_data)


static func get_hero_archetype_summary(hero_id: String) -> String:
	var aid := str(HERO_TO_ARCHETYPE.get(hero_id, "barrage"))
	var a: Dictionary = ARCHETYPES.get(aid, ARCHETYPES["barrage"])
	return "流派核心【%s·%s】：%s" % [str(a["name"]), str(a["title"]), str(a["loop_desc"])]


static func format_shop_build_header(run_data: Node = null) -> String:
	var det := detect_archetype(run_data)
	var prof := get_active_profile(run_data)
	var badges: Array[String] = []
	if float(prof["butter_chance"]) > 0.0: badges.append("黄油%d%%" % int(round(float(prof["butter_chance"]) * 100.0)))
	if float(prof["cc_vuln_pct"]) > 0.0: badges.append("控伤+%d%%" % int(round(float(prof["cc_vuln_pct"]) * 100.0)))
	if float(prof["ash_cdr_pct"]) > 0.0: badges.append("灰烬CD-%d%%" % int(round(float(prof["ash_cdr_pct"]) * 100.0)))
	if float(prof["ash_kill_sun"]) > 0.0: badges.append("杀+%d☀" % int(round(float(prof["ash_kill_sun"]))))
	if float(prof["thorns_hp_pct"]) > 0.0: badges.append("防御株反伤%.2f%%上限120" % (float(prof["thorns_hp_pct"]) * THORNS_SCALE * 100.0))
	if float(prof["extra_shot_chance"]) > 0.0: badges.append("齐射%d%%" % int(round(float(prof["extra_shot_chance"]) * 100.0)))
	if float(prof["sun_to_dmg_per_100"]) > 0.0: badges.append("每100☀伤+%s%%" % str(snappedf(100.0 * float(prof["sun_to_dmg_per_100"]), 0.01)).trim_suffix(".0"))
	if float(prof["swarm_exec_pct"]) > 0.0: badges.append("斩杀%d%%" % int(round(float(prof["swarm_exec_pct"]) * 100.0)))
	var b_str := " | ".join(badges.slice(0, 3)) if not badges.is_empty() else str(det["loop_desc"])
	var pfx := "✦" if str(det.get("specialty_id", "")) != "" else ""
	return "【%s%s · %s】%s" % [pfx, str(det["short_name"]), str(det["stage_label"]), b_str]
