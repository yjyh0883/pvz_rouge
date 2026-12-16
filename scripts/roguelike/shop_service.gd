extends RefCounted
class_name ShopService

## 土豆兄弟式波间进化整备、波次词条与大脑强化 4 选 1 生成器

const WAVE_MODS := [
	{"id": "calm", "name": "常规进攻", "desc": "标准波次，无额外词条", "count_mult": 1.0, "exp_mult": 1.0, "speed_mult": 1.0},
	{"id": "horde", "name": "双倍狂潮", "desc": "僵尸数量+35%，脑细胞+50%", "count_mult": 1.35, "exp_mult": 1.50, "speed_mult": 1.0},
	{"id": "energy_surge", "name": "能量涌动", "desc": "随机生成2格能量砖(伤+25%/速+20%)", "count_mult": 1.05, "exp_mult": 1.10, "speed_mult": 1.0},
	{"id": "treasure", "name": "黄金突袭", "desc": "额外出现金光精英，脑细胞+35%", "count_mult": 1.0, "exp_mult": 1.35, "speed_mult": 1.0},
	{"id": "grave_ambush", "name": "墓碑突袭", "desc": "右侧临时冒出2座墓碑，战后送1次刷新", "count_mult": 1.10, "exp_mult": 1.25, "speed_mult": 1.0},
	{"id": "rush", "name": "急速先锋", "desc": "僵尸移速+20%，脑细胞+30%", "count_mult": 1.0, "exp_mult": 1.30, "speed_mult": 1.20},
	{"id": "conveyor", "name": "传送带奇袭", "desc": "原版传送带免费推送高阶植物(0阳光)，脑细胞+40%", "count_mult": 1.15, "exp_mult": 1.40, "speed_mult": 1.05},
]

const LEVEL_UP_POOL := [
	{"stat": "damage_pct", "title": "强力肥料", "val": 0.10, "rarity": "common", "min_wave": 1, "min_level": 1},
	{"stat": "attack_speed_pct", "title": "速效营养液", "val": 0.10, "rarity": "common", "min_wave": 1, "min_level": 1},
	{"stat": "crit_chance", "title": "精准瞄准镜", "val": 0.08, "rarity": "common", "min_wave": 1, "min_level": 1},
	{"stat": "plant_hp_pct", "title": "坚固根系", "val": 0.14, "rarity": "common", "min_wave": 1, "min_level": 1},
	{"stat": "sun_efficiency", "title": "光合增幅", "val": 0.12, "rarity": "common", "min_wave": 1, "min_level": 1},
	{"stat": "harvesting", "title": "神经突触增生", "val": 10.0, "rarity": "common", "min_wave": 1, "min_level": 1},
	{"stat": "damage_pct", "title": "高效肥料", "val": 0.16, "rarity": "rare", "min_wave": 3, "min_level": 3},
	{"stat": "attack_speed_pct", "title": "涡轮连发", "val": 0.16, "rarity": "rare", "min_wave": 3, "min_level": 3},
	{"stat": "sun_efficiency", "title": "高压储能", "val": 0.20, "rarity": "rare", "min_wave": 3, "min_level": 3},
	{"stat": "harvesting", "title": "超级脑细胞", "val": 18.0, "rarity": "rare", "min_wave": 3, "min_level": 3},
	{"stat": "damage_pct", "title": "超级阳光炮", "val": 0.25, "rarity": "epic", "min_wave": 5, "min_level": 4},
	{"stat": "all", "title": "全能进化核心", "val": 0.25, "rarity": "epic", "min_wave": 5, "min_level": 4},
]


static func roll_wave_mod(wave: int, _theme_id: String) -> Dictionary:
	if wave == 1:
		return WAVE_MODS[0].duplicate()
	if wave == 5:
		return {"id": "elite", "name": "精英围城", "desc": "第5波精英大潮，高额脑细胞回报", "count_mult": 1.45, "exp_mult": 1.60, "speed_mult": 1.08}
	if wave >= RunData.max_waves:
		return {"id": "boss", "name": "终极尸潮", "desc": "最终决战，守住防线即可通关", "count_mult": 1.70, "exp_mult": 2.0, "speed_mult": 1.12}
	return WAVE_MODS[randi() % WAVE_MODS.size()].duplicate()


static func get_reroll_cost(reroll_count: int, _wave: int = 1) -> int:
	return EconomyService.get_reroll_cost(reroll_count)


static func roll_shop_offers(wave: int, theme_id: String, count: int = 4, discount_mult: float = 1.0) -> Array[Dictionary]:
	var theme := DataRegistry.get_theme(theme_id)
	var tags: Array[String] = theme.plant_pool_tags if theme != null else ["common"]
	var plants := DataRegistry.query_plants_by_tags(tags)
	var items := DataRegistry.query_items_by_tags(tags)
	if plants.is_empty():
		plants = DataRegistry.query_plants_by_tags(["common"])
	if items.is_empty():
		items = DataRegistry.get_all_items()
	var loop := Engine.get_main_loop() as SceneTree
	var rd := loop.root.get_node_or_null("RunData") if loop else null
	var allowed_plants: Array[PlantData] = []
	for pv in plants:
		if pv is PlantData and not BrainTraitService.is_plant_banned(rd, pv as PlantData):
			allowed_plants.append(pv as PlantData)
	plants = allowed_plants
	var cur_slots := int(rd.get("card_slots")) if rd else LoadoutService.BASE_CARD_SLOTS
	var filtered_items: Array[ItemData] = []
	for it_v in items:
		var it: ItemData = it_v
		if it.slot_bonus > 0 and cur_slots >= LoadoutService.MAX_CARD_SLOTS:
			continue
		if it.rarity == "common" or (it.rarity == "rare" and (wave >= 3 or (it.slot_bonus > 0 and wave >= 2))) or (it.rarity == "epic" and wave >= 5):
			filtered_items.append(it)
	if not filtered_items.is_empty():
		items = filtered_items

	var owned_tiers: Dictionary = {}
	var owned_items: Array = []
	if rd != null and rd.get("deck") is Array:
		for s in (rd.get("deck") as Array):
			owned_tiers[str((s as Dictionary).get("plant_id", ""))] = int((s as Dictionary).get("star", 1))
	if rd != null and rd.get("owned_items") is Array:
		owned_items = rd.get("owned_items") as Array
	var arch_det := BuildArchetypeService.detect_archetype(rd)
	var core_plants: Array = arch_det.get("core_plants", [])
	var core_items: Array = arch_det.get("core_items", [])

	var offers: Array[Dictionary] = []
	var offered_plants: Dictionary = {}
	var counter_pick := _pick_counter_plant_offer(wave, plants, owned_tiers, discount_mult, items, owned_items)
	if counter_pick.is_empty():
		counter_pick = _pick_archetype_starter_offer(plants, items, core_plants, core_items, owned_tiers, owned_items, wave, discount_mult)
	if counter_pick.is_empty() and wave <= 2:
		counter_pick = _pick_early_defense_offer(plants, wave, owned_tiers, discount_mult)
	for i in range(count):
		if i == 0 and not counter_pick.is_empty():
			offers.append(counter_pick)
			if str(counter_pick.get("kind", "")) == "plant": offered_plants[str(counter_pick.get("plant_id", ""))] = true
			continue
		var pick_plant := (i < 2) or (randf() < 0.55)
		var pd: PlantData = _pick_weighted_plant(plants, wave, owned_tiers, offered_plants, core_plants) if (pick_plant and plants.size() > 0) else null
		if pd != null:
			offered_plants[pd.plant_id] = true
			var star := 2 if ((wave >= 6 and randf() < 0.25) or (wave >= 3 and randf() < 0.12)) else 1
			var c_tag := "★ 流派核心" if (pd.plant_id in core_plants) else ""
			offers.append(_build_plant_offer(pd, star, wave, discount_mult, c_tag))
		elif items.size() > 0:
			var it := _pick_weighted_item(items, core_items, owned_items)
			offers.append(_build_item_offer(it, wave, discount_mult, "★ 流派核心" if (it.item_id in core_items) else ""))
	return offers


static func _pick_weighted_plant(plants: Array, wave: int, owned_tiers: Dictionary, offered_plants: Dictionary, core_plants: Array = []) -> PlantData:
	var cands: Array[PlantData] = []; var weights: Array[float] = []; var total_w := 0.0
	for p_v in plants:
		var pd := p_v as PlantData
		if pd == null or offered_plants.has(pd.plant_id): continue
		if wave <= 1 and pd.plant_id == "imitater": continue
		if int(owned_tiers.get(pd.plant_id, 0)) >= PlantGrowthService.MAX_TIER: continue
		if (pd.rarity == "legend" or pd.upgrade_from != "") and wave < 3 and not owned_tiers.has(pd.upgrade_from): continue
		var w := 2.4 if (pd.plant_id in core_plants) else (2.2 if (pd.upgrade_from != "" and owned_tiers.has(pd.upgrade_from)) else (1.6 if owned_tiers.has(pd.plant_id) else 1.0))
		cands.append(pd); weights.append(w); total_w += w
	if cands.is_empty(): return null
	var roll := randf() * total_w; var acc := 0.0
	for i: int in range(cands.size()):
		acc += weights[i]
		if roll <= acc: return cands[i]
	return cands[cands.size() - 1]


static func _pick_weighted_item(items: Array, core_items: Array, owned_items: Array) -> ItemData:
	var weights: Array[float] = []; var total_w := 0.0
	for it_v in items:
		var it := it_v as ItemData
		var owned_w := 0.15 if (it.item_id in owned_items and WeatherTrinketHelper.is_weather_trinket(it.item_id)) else (0.35 if (it.item_id in owned_items) else 1.0)
		var w := 2.6 if (it.item_id in core_items and not (it.item_id in owned_items)) else owned_w
		weights.append(w); total_w += w
	var roll := randf() * total_w; var acc := 0.0
	for i: int in range(items.size()):
		acc += weights[i]
		if roll <= acc: return items[i] as ItemData
	return items[items.size() - 1] as ItemData


static func _pick_archetype_starter_offer(plants: Array, items: Array, core_plants: Array, core_items: Array, owned_tiers: Dictionary, owned_items: Array, wave: int, discount_mult: float) -> Dictionary:
	if wave > 3: return {}
	for pid in core_plants:
		if not owned_tiers.has(str(pid)):
			for p_v in plants:
				if p_v is PlantData and (p_v as PlantData).plant_id == str(pid):
					return _build_plant_offer(p_v as PlantData, 1, wave, discount_mult, "★ 流派核心")
	for iid in core_items:
		if not (str(iid) in owned_items):
			for it_v in items:
				if it_v is ItemData and (it_v as ItemData).item_id == str(iid):
					return _build_item_offer(it_v as ItemData, wave, discount_mult, "★ 流派核心")
	return {}


static func _build_plant_offer(pd: PlantData, star: int, wave: int, discount_mult: float = 1.0, counter_tag: String = "") -> Dictionary:
	var price := EconomyService.get_plant_offer_price(pd, star, wave, discount_mult)
	var orig := EconomyService.get_plant_offer_price(pd, star, wave, 1.0)
	var d := {
		"kind": "plant", "plant_id": pd.plant_id, "star": star, "rarity": StarterShopService.get_plant_rarity(pd),
		"exp_gain": PlantGrowthService.get_card_exp_value(star), "price": price, "orig_price": orig,
		"name": "%s (%s)" % [pd.plant_name, StatPipeline.get_star_text(star)],
		"desc": _format_plant_shop_desc(pd),
		"locked": false,
		"sold": false,
	}
	if counter_tag != "":
		d["counter_tag"] = counter_tag
	return d


static func _build_item_offer(it: ItemData, wave: int, discount_mult: float = 1.0, counter_tag: String = "") -> Dictionary:
	var tag_prefix := ""
	for st in it.synergy_tags:
		tag_prefix += "[%s]" % str(StatPipeline.TAG_NAMES.get(st, st))
	var full_desc := ("%s · %s" % [tag_prefix, it.description]) if tag_prefix != "" else it.description
	var price := EconomyService.get_item_offer_price(it, wave, discount_mult)
	var orig := EconomyService.get_item_offer_price(it, wave, 1.0)
	var d := {
		"kind": "item", "item_id": it.item_id, "price": price, "orig_price": orig,
		"name": it.item_name, "desc": full_desc, "rarity": it.rarity, "icon_path": it.icon_path,
		"locked": false, "sold": false,
	}
	if counter_tag != "": d["counter_tag"] = counter_tag
	return d


static func _pick_counter_plant_offer(wave: int, plants: Array, owned_tiers: Dictionary, discount_mult: float, items: Array = [], owned_items: Array = []) -> Dictionary:
	var loop := Engine.get_main_loop() as SceneTree
	var rd := loop.root.get_node_or_null("RunData") if loop else null
	if rd == null:
		return {}
	var tags: Array = MapGenerator.get_upcoming_counter_tags(rd.call("get_current_map_node") as MapNode, 3)
	if tags.is_empty():
		return {}
	var pref: Dictionary = {
		"fog": ["plantern", "blover", "torchwood", "fume_shroom", "gloom_shroom"],
		"rain": ["lily_pad", "cattail", "sea_shroom", "umbrella_leaf"],
		"thunder": ["magnet_shroom", "plantern", "lily_pad"],
		"hail": ["umbrella_leaf", "flower_pot", "pumpkin", "wallnut"],
		"heat": ["umbrella_leaf", "flower_pot", "sunflower"],
		"ice": ["jalapeno", "flower_pot", "torchwood", "snow_pea", "winter_melon"],
		"night": ["sun_shroom", "puff_shroom", "sea_shroom", "plantern", "gloom_shroom"],
	}
	var label_map: Dictionary = {
		"fog": "★ 破雾对策", "rain": "★ 治涝水生", "thunder": "★ 引雷对策",
		"hail": "★ 防雹护伞", "heat": "★ 隔热遮阴", "ice": "★ 融冰对策", "night": "★ 夜战对策",
	}
	var chosen_tag := str(tags[randi() % tags.size()])
	if wave >= 2 and not items.is_empty() and randf() < 0.35:
		var wish_ids := WeatherTrinketHelper.get_counter_item_ids(chosen_tag)
		for it_v in items:
			var it := it_v as ItemData
			if it != null and it.item_id in wish_ids and not (it.item_id in owned_items):
				return _build_item_offer(it, wave, discount_mult, "★ 气象对策")
	var target_ids: Array = pref.get(chosen_tag, [])
	var cands: Array[PlantData] = []
	for item in plants:
		if item is PlantData:
			var pd := item as PlantData
			if pd.plant_id in target_ids and int(owned_tiers.get(pd.plant_id, 0)) < PlantGrowthService.MAX_TIER:
				cands.append(pd)
	if cands.is_empty():
		return {}
	var pd: PlantData = cands[randi() % cands.size()]
	var star := 2 if (wave >= 5 and randf() < 0.25) else 1
	return _build_plant_offer(pd, star, wave, discount_mult, str(label_map.get(chosen_tag, "★ 环境对策")))


static func _pick_early_defense_offer(plants: Array, wave: int, owned_tiers: Dictionary, discount_mult: float) -> Dictionary:
	for pid in ["wallnut", "snow_pea", "spikeweed", "repeater", "cherry_bomb"]:
		if owned_tiers.has(pid):
			continue
		for item in plants:
			if item is PlantData and (item as PlantData).plant_id == pid:
				return _build_plant_offer(item as PlantData, 1, wave, discount_mult, "★ 防线补强")
	return {}


static func _format_plant_shop_desc(pd: PlantData) -> String:
	var tag_str := ""
	for t in pd.tags:
		var cname := str(StatPipeline.TAG_NAMES.get(t, t))
		tag_str += "[%s]" % cname
	var upg := ""
	if pd.upgrade_from != "":
		var bpd := DataRegistry.get_plant(pd.upgrade_from)
		upg = " · ↑需%s" % (bpd.plant_name if bpd else pd.upgrade_from)
	return "%s · 阳光:%d%s\n%s" % [tag_str, pd.sun_cost, upg, pd.description]


static func roll_level_up_choices(count: int = 4, wave: int = -1, player_lv: int = -1) -> Array[Dictionary]:
	var loop := Engine.get_main_loop() as SceneTree
	var rd := loop.root.get_node_or_null("RunData") if loop else null
	var eff_wave := wave if wave >= 0 else (int(rd.get("current_wave")) if rd else 1)
	var eff_lv := player_lv if player_lv >= 0 else (int(rd.get("player_level")) if rd else 1)

	var commons: Array[Dictionary] = []
	var rares: Array[Dictionary] = []
	var epics: Array[Dictionary] = []
	for item in LEVEL_UP_POOL:
		var req_w := int(item.get("min_wave", 1))
		var req_lv := int(item.get("min_level", 1))
		var r := str(item.get("rarity", "common"))
		if r == "epic":
			if eff_wave >= req_w and eff_lv >= req_lv: epics.append(item)
		elif r == "rare":
			if eff_wave >= req_w or eff_lv >= req_lv: rares.append(item)
		else:
			commons.append(item)
	commons.shuffle(); rares.shuffle(); epics.shuffle()

	var picked_pool: Array[Dictionary] = []
	if epics.size() > 0 and randf() < 0.30:
		picked_pool.append(epics[0])
	var rare_cap := mini(2 if eff_wave >= 4 else 1, rares.size())
	for ri in range(rare_cap):
		if picked_pool.size() < count: picked_pool.append(rares[ri])
	for c_item in commons:
		if picked_pool.size() >= count: break
		picked_pool.append(c_item)
	picked_pool.shuffle()

	var muts: Array[Dictionary] = BuildArchetypeService.pick_level_up_chips(rd, mini(2, count))
	var choices: Array[Dictionary] = []
	for m: Dictionary in muts:
		choices.append(m)
	for entry_src in picked_pool:
		if choices.size() >= count: break
		var entry: Dictionary = entry_src.duplicate()
		var k := str(entry["stat"]); var v := float(entry["val"])
		entry["stat_label"] = ("全属性 +%d%%" % int(round(v * 100.0))) if k == "all" else ("%s %s" % [StatPipeline.STAT_NAMES.get(k, k), StatPipeline.format_stat_value(k, v)])
		choices.append(entry)
	choices.shuffle()
	return choices
