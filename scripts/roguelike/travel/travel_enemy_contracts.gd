extends RefCounted
class_name TravelEnemyContracts

## 旅行无尽模式敌我双向成长「危险契约」（8 条互换契约 + 战斗钩子，零 Autoload 静态引用）

const CONTRACTS := [
	{"id": "horde_surge", "name": "尸潮集结", "threat": "每轮额外涌入 5 只主题编队特色怪", "reward": "随机最低阶植物 +1 阶（全满阶改 +120G）"},
	{"id": "iron_will", "name": "钢铁意志", "threat": "破甲后获得 2.5s 40% 减伤", "reward": "+140G 与 +1 次大脑进化"},
	{"id": "last_gasp", "name": "最后挣扎", "threat": "金光/首领/重装亡语炸伤 115px 植物 120 点", "reward": "+130G 并随机获 1 件未拥有饰品"},
	{"id": "frost_adapt", "name": "冰霜适应", "threat": "连续受寒冰减速逐次递增抗性（最低保留45%）", "reward": "+160G 并激活 1 组可选双核共振"},
	{"id": "grave_rise", "name": "墓地复苏", "threat": "非Boss僵尸18%留墓(上限6)，每轮增援骷髅与暗夜疾行", "reward": "+150G 并恢复 1 点大脑生命"},
	{"id": "elite_doctrine", "name": "精兵路线", "threat": "敌数 -35%，但血量 +45%、啃伤 +15%", "reward": "全队永久伤害 +18%、暴击率 +8%"},
	{"id": "night_veil", "name": "夜幕降临", "threat": "夜战概率+45%，夜战额外增援符箓官帽与暗夜疾行", "reward": "+180G 并永久产阳效率 +12%"},
	{"id": "swift_march", "name": "疾行军令", "threat": "僵尸移速 +10%（受封顶上限约束）", "reward": "全队永久攻速 +14%、初阳 +40"},
]


static func _rd(run_data: Node = null) -> Node:
	if run_data != null:
		return run_data
	var ml := Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("RunData") if ml else null


static func get_active(rd: Node = null) -> Array[String]:
	var out: Array[String] = []
	if IZombieMode.is_active():
		return out
	var raw: Variant = RunModifierHelper.get_mods(_rd(rd)).get("travel_contracts", [])
	if raw is Array:
		for v in (raw as Array):
			var s := str(v)
			if s != "" and not (s in out):
				out.append(s)
	return out


static func has_contract(rd: Node, cid: String) -> bool:
	return cid in get_active(rd)


static func get_contract_def(cid: String) -> Dictionary:
	for c in CONTRACTS:
		if str((c as Dictionary).get("id", "")) == cid:
			return (c as Dictionary).duplicate(true)
	return {}


static func roll_choices(rd: Node, count: int = 3, rng: RandomNumberGenerator = null) -> Array[Dictionary]:
	var owned := get_active(rd)
	var pool: Array[Dictionary] = []
	for c in CONTRACTS:
		var d := (c as Dictionary).duplicate(true)
		if not (str(d["id"]) in owned):
			pool.append(d)
	if pool.is_empty():
		return []
	var use_r := rng if rng != null else RunRngService.next_for_run(rd, "travel_contracts")
	RunRngService.shuffle_array(pool, use_r)
	return pool.slice(0, mini(count, pool.size()))


static func apply_contract(rd: Node, cid: String, dr: Node) -> Dictionary:
	var def := get_contract_def(cid)
	if rd == null or def.is_empty():
		return {"ok": false, "summary": ""}
	var cur := get_active(rd)
	if not (cid in cur):
		cur.append(cid)
		RunModifierHelper.set_mod(rd, "travel_contracts", cur)
	var summary := ""
	match cid:
		"horde_surge":
			var deck: Array = rd.get("deck") as Array
			var pick_idx := -1; var min_star := 99
			for i in range(deck.size()):
				var s := int((deck[i] as Dictionary).get("star", 1))
				if s < PlantGrowthService.MAX_TIER and s < min_star:
					min_star = s; pick_idx = i
			if pick_idx >= 0:
				deck[pick_idx] = PlantGrowthService.upgrade_slot_tier(deck[pick_idx] as Dictionary, 1)
				summary = "%s 升至 %d 阶" % [str((deck[pick_idx] as Dictionary).get("plant_id", "")), int((deck[pick_idx] as Dictionary)["star"])]
			else:
				rd.call("add_gold", 120); summary = "+120G"
		"iron_will":
			rd.call("add_gold", 140)
			rd.set("pending_level_ups", int(rd.get("pending_level_ups")) + 1)
			summary = "+140G 与 +1 次大脑进化"
		"last_gasp":
			rd.call("add_gold", 130)
			var got := _grant_unowned_item(rd, dr)
			summary = "+130G" + (" · 饰品【%s】" % got if got != "" else " · +80G")
			if got == "": rd.call("add_gold", 80)
		"frost_adapt":
			rd.call("add_gold", 160)
			var duo := DuoSynergyService.roll_eligible_duo(rd)
			if not duo.is_empty():
				RunModifierHelper.add_duo(rd, str(duo["id"]))
				summary = "+160G · 激活双核【%s】" % str(duo["title"])
			else:
				rd.set("pending_level_ups", int(rd.get("pending_level_ups")) + 1)
				summary = "+160G · +1 次大脑进化"
		"grave_rise":
			rd.call("add_gold", 150)
			rd.call("heal_run_lives", 1)
			summary = "+150G · 大脑生命 +1"
		"elite_doctrine":
			rd.call("apply_stat_deltas", {"damage_pct": 0.18, "crit_chance": 0.08})
			summary = "全队伤害 +18% / 暴击 +8%"
		"night_veil":
			rd.call("add_gold", 180)
			rd.call("apply_stat_deltas", {"sun_efficiency": 0.12})
			summary = "+180G · 产阳效率 +12%"
		"swift_march":
			rd.call("apply_stat_deltas", {"attack_speed_pct": 0.14})
			rd.set("starting_sun_bonus", int(rd.get("starting_sun_bonus")) + 40)
			summary = "全队攻速 +14% · 初阳 +40"
	var tr: Dictionary = (RunModifierHelper.get_mods(rd).get("travel", {}) as Dictionary).duplicate(true)
	tr["pending_contract"] = false
	RunModifierHelper.set_mod(rd, "travel", tr)
	rd.call("record_buff_acquired", "契约·%s" % str(def["name"]), summary, "contract")
	return {"ok": true, "summary": summary}


static func _grant_unowned_item(rd: Node, dr: Node) -> String:
	if dr == null or not dr.has_method("get_all_items"):
		return ""
	var owned: Array = rd.get("owned_items") as Array
	for iv in (dr.call("get_all_items") as Array):
		var it := iv as ItemData
		if it != null and not EndingRouteService.is_ending_item(it) and not (it.item_id in owned):
			rd.call("acquire_item", it)
			return it.item_name
	return ""


static func on_armor_broken(zb: Node) -> void:
	if zb == null or not has_contract(null, "iron_will"):
		return
	zb.set_meta("iron_will_until", BattleClock.now_ms() + 2500)


static func modify_damage_mult(zb: Node) -> float:
	if zb == null or not has_contract(null, "iron_will"):
		return 1.0
	return 0.60 if int(zb.get_meta("iron_will_until", 0)) > BattleClock.now_ms() else 1.0


static func adjust_slow_mult(zb: Node) -> float:
	if zb == null or not has_contract(null, "frost_adapt"):
		return 1.0
	var hits := int(zb.get_meta("frost_adapt_hits", 0)) + 1
	zb.set_meta("frost_adapt_hits", hits)
	return maxf(0.45, 1.0 - 0.12 * float(hits - 1))


static func on_death(zb: Node, grid: GridManager) -> void:
	if zb == null or grid == null:
		return
	var contracts := get_active()
	if contracts.is_empty():
		return
	var zd := zb.get("zombie_data") as ZombieData
	if "last_gasp" in contracts and (bool(zb.get("is_golden")) or bool(zb.get("is_boss")) or (zd != null and zd.threat_cost >= 38)):
		var z2d := zb as Node2D
		if z2d != null:
			for p_v in grid.get_all_plants():
				var p := p_v as Node2D
				if p != null and is_instance_valid(p) and bool(p.get("is_active")) and p.position.distance_to(z2d.position) <= 115.0:
					p.call("take_damage", 120.0, zb)
	if "grave_rise" in contracts and not bool(zb.get("is_boss")) and randf() < 0.18:
		var grave_cnt := 0
		for c_v in grid.cells:
			if int((c_v as Cell).terrain_type) == TerrainRule.TerrainType.GRAVE:
				grave_cnt += 1
		if grave_cnt < 6:
			var z2 := zb as Node2D
			var gp := grid.world_to_grid(z2.position) if z2 != null else Vector2i(6, 2)
			var cell := grid.get_cell(gp.y, maxi(4, gp.x))
			if cell != null and cell.terrain_type == TerrainRule.TerrainType.GRASS and not cell.is_occupied and not cell.has_carrier() and not cell.has_shell():
				cell.set_terrain_type(TerrainRule.TerrainType.GRAVE)
