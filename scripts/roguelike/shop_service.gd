extends RefCounted
class_name ShopService

## 土豆兄弟式商店、波次词条与升级 4 选 1 生成器

const WAVE_MODS := [
	{"id": "calm", "name": "常规进攻", "desc": "标准僵尸波次，稳步布阵发育。", "count_mult": 1.0, "brain_mult": 1.0, "speed_mult": 1.0},
	{"id": "horde", "name": "双倍狂潮", "desc": "僵尸数量 +35%，脑币掉落 +50%！", "count_mult": 1.35, "brain_mult": 1.50, "speed_mult": 1.0},
	{"id": "energy_surge", "name": "能量涌动", "desc": "本波随机生成 2 格能量瓷砖（伤+25%/速+20%）。", "count_mult": 1.05, "brain_mult": 1.10, "speed_mult": 1.0},
	{"id": "treasure", "name": "黄金僵尸", "desc": "额外出现金光寻宝僵尸，击杀掉落大量脑币！", "count_mult": 1.0, "brain_mult": 1.35, "speed_mult": 1.0},
	{"id": "grave_ambush", "name": "墓碑突袭", "desc": "右侧临时冒出 2 座墓碑，清波后送 1 次免费刷新！", "count_mult": 1.10, "brain_mult": 1.25, "speed_mult": 1.0},
	{"id": "rush", "name": "急速先锋", "desc": "僵尸移速 +20%，脑币掉落 +30%。", "count_mult": 1.0, "brain_mult": 1.30, "speed_mult": 1.20},
]

const LEVEL_UP_POOL := [
	{"stat": "damage_pct", "title": "强力肥料", "val": 0.14, "rarity": "common"},
	{"stat": "attack_speed_pct", "title": "速效营养液", "val": 0.12, "rarity": "common"},
	{"stat": "crit_chance", "title": "精准瞄准镜", "val": 0.10, "rarity": "common"},
	{"stat": "plant_hp_pct", "title": "坚固根系", "val": 0.18, "rarity": "common"},
	{"stat": "sun_efficiency", "title": "光合增幅", "val": 0.18, "rarity": "common"},
	{"stat": "harvesting", "title": "丰收季节", "val": 10.0, "rarity": "common"},
	{"stat": "damage_pct", "title": "超级阳光炮", "val": 0.25, "rarity": "rare"},
	{"stat": "attack_speed_pct", "title": "涡轮连发", "val": 0.22, "rarity": "rare"},
	{"stat": "harvesting", "title": "黄金铲斗", "val": 18.0, "rarity": "rare"},
]


static func roll_wave_mod(wave: int, _theme_id: String) -> Dictionary:
	if wave == 1:
		return WAVE_MODS[0].duplicate()
	if wave == 5:
		return {"id": "elite", "name": "精英围城", "desc": "第 5 波精英大潮来袭！高额脑币回报！", "count_mult": 1.45, "brain_mult": 1.60, "speed_mult": 1.08}
	if wave >= RunData.max_waves:
		return {"id": "boss", "name": "终极尸潮", "desc": "第 10 波最终决战！守住防线即刻通关！", "count_mult": 1.70, "brain_mult": 2.0, "speed_mult": 1.12}
	return WAVE_MODS[randi() % WAVE_MODS.size()].duplicate()


static func get_card_price(plant_id: String, star: int) -> int:
	var pd := DataRegistry.get_plant(plant_id)
	var base := pd.shop_price if pd != null else 26
	var mult := 1.0
	match star:
		2: mult = 1.9
		3: mult = 3.4
		4: mult = 5.5
	return int(round(float(base) * mult))


static func get_reroll_cost(reroll_count: int, wave: int) -> int:
	if RunData.free_rerolls > 0:
		return 0
	return 6 + wave * 2 + reroll_count * 4


static func roll_shop_offers(wave: int, theme_id: String, count: int = 4) -> Array[Dictionary]:
	var theme := DataRegistry.get_theme(theme_id)
	var tags: Array[String] = theme.plant_pool_tags if theme != null else ["common"]
	var plants := DataRegistry.query_plants_by_tags(tags)
	var items := DataRegistry.query_items_by_tags(tags)
	if plants.is_empty():
		plants = DataRegistry.query_plants_by_tags(["common"])
	if items.is_empty():
		items = DataRegistry.get_all_items()

	var offers: Array[Dictionary] = []
	for i in range(count):
		var pick_plant := (i < 2) or (randf() < 0.55)
		if pick_plant and plants.size() > 0:
			var pd: PlantData = plants[randi() % plants.size()]
			var star := 1
			if wave >= 6 and randf() < 0.25:
				star = 2
			elif wave >= 3 and randf() < 0.12:
				star = 2
			offers.append({
				"kind": "plant",
				"plant_id": pd.plant_id,
				"star": star,
				"name": "%s (%s)" % [pd.plant_name, StatPipeline.get_star_text(star)],
				"desc": _format_plant_shop_desc(pd),
				"price": get_card_price(pd.plant_id, star),
				"locked": false,
				"sold": false,
			})
		elif items.size() > 0:
			var it: ItemData = items[randi() % items.size()]
			offers.append({
				"kind": "item",
				"item_id": it.item_id,
				"name": it.item_name,
				"desc": it.description,
				"price": it.price + wave * 2,
				"rarity": it.rarity,
				"icon_path": it.icon_path,
				"locked": false,
				"sold": false,
			})
	return offers


static func _format_plant_shop_desc(pd: PlantData) -> String:
	var tag_str := ""
	for t in pd.tags:
		var cname := str(StatPipeline.TAG_NAMES.get(t, t))
		tag_str += "[%s]" % cname
	return "%s · 阳光:%d\n%s" % [tag_str, pd.sun_cost, pd.description]


static func roll_level_up_choices(count: int = 4) -> Array[Dictionary]:
	var pool := LEVEL_UP_POOL.duplicate()
	pool.shuffle()
	var choices: Array[Dictionary] = []
	for i in range(mini(count, pool.size())):
		var entry: Dictionary = pool[i].duplicate()
		var k := str(entry["stat"])
		var v := float(entry["val"])
		entry["stat_label"] = "%s %s" % [StatPipeline.STAT_NAMES.get(k, k), StatPipeline.format_stat_value(k, v)]
		choices.append(entry)
	return choices
