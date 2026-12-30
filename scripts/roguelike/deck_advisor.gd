extends RefCounted
class_name DeckAdvisor

## 动态卡组环境短板校验与僵尸属性悬浮情报格式化器
## 注意：不直接引用 Autoload 全局符号，以兼容 --script 数据校验


static func _get_data_registry() -> Node:
	var loop := Engine.get_main_loop() as SceneTree
	return loop.root.get_node_or_null("DataRegistry") if loop else null


static func analyze_node_warnings(deck: Array, node: MapNode, owned_items: Array = []) -> Dictionary:
	if node == null or not node.is_combat_node():
		return {"has_warning": false, "warnings": [], "summary": node.tactical_tip if node else ""}

	var dr := _get_data_registry()
	var owned_ids: Dictionary = {}
	var owned_tags: Dictionary = {}
	var max_star := 1
	var has_any_producer := false
	for i in range(deck.size()):
		var eff := PlantGrowthService.resolve_slot_effective(deck, i)
		var pid := str(eff.get("plant_id", ""))
		var star := int(eff.get("star", 1))
		owned_ids[pid] = maxi(int(owned_ids.get(pid, 0)), star)
		max_star = maxi(max_star, star)
		var pd: PlantData = dr.call("get_plant", pid) as PlantData if dr else null
		if pd != null:
			for t in pd.tags:
				owned_tags[t] = true
				if t == "producer":
					has_any_producer = true

	var warnings: Array[String] = []
	var hid := str(node.env_hazard.get("id", "clear"))
	var fc := str(node.env_hazard.get("forecast_short", ""))
	if hid in ["fog", "light_fog", "fog_lightning", "haze_fog", "dense_fog"] or "雾" in fc:
		if not (owned_ids.has("plantern") or owned_ids.has("blover") or owned_ids.has("torchwood") or owned_ids.has("fume_shroom") or owned_ids.has("gloom_shroom") or owned_ids.has("cattail")):
			warnings.append("雾霾：缺路灯花/三叶草/猫尾草")
	if hid in ["rain", "thunderstorm"] or "雨" in fc or "雷" in fc:
		if not (owned_ids.has("lily_pad") or owned_ids.has("cattail") or owned_ids.has("sea_shroom") or owned_ids.has("umbrella_leaf")):
			warnings.append("暴雨：缺睡莲/水兵菇/保护伞")
	if (hid == "thunderstorm" or "雷" in fc) and not (owned_ids.has("magnet_shroom") or owned_ids.has("plantern")):
		warnings.append("雷暴：缺磁力菇/路灯花")
	if (hid == "hail" or "雹" in fc) and not (owned_ids.has("umbrella_leaf") or owned_ids.has("pumpkin")):
		warnings.append("冰雹：缺保护伞/南瓜头")
	if "暴雪" in fc or "降雪" in fc or hid in ["snow", "blizzard"]:
		if not (owned_ids.has("torchwood") or owned_ids.has("jalapeno") or owned_ids.has("flower_pot") or owned_tags.has("frost")):
			warnings.append("极寒：缺火炬/寒冰")
	elif "酷暑" in fc or hid == "heatwave":
		if not (owned_ids.has("umbrella_leaf") or owned_ids.has("flower_pot")):
			warnings.append("酷暑：缺保护伞/花盆")

	if node.time_of_day == "night":
		if not has_any_producer and not owned_ids.has("puff_shroom"):
			warnings.append("黑夜：缺产阳")
		elif not (owned_ids.has("sun_shroom") or owned_ids.has("puff_shroom")):
			warnings.append("黑夜：缺阳光菇/小喷菇")

	if node.terrain_preset == "ice_lanes":
		if not (owned_ids.has("jalapeno") or owned_tags.has("frost") or owned_ids.has("spikeweed")):
			warnings.append("冰道：缺辣椒/减速/地刺")
	elif node.terrain_preset == "frozen_lake":
		if not (owned_ids.has("lily_pad") or owned_ids.has("cattail") or owned_ids.has("sea_shroom")):
			warnings.append("冰湖：可备睡莲")

	var has_heavy := (node.node_type == MapNode.NodeType.ELITE or node.node_type == MapNode.NodeType.BOSS)
	var has_balloon := false; var has_catapult := false; var has_digger := false
	for z in node.zombie_preview:
		var zid := str(z.get("id", ""))
		if zid in ["bucket", "frost_bucket", "newspaper", "football", "screendoor", "zomboni", "dancing", "disco_dancing", "gargantuar", "frontyard_bucket_breaker", "frontyard_tackle_captain", "frost_rime_guard", "frost_ice_roller", "catapult", "ladder"]:
			has_heavy = true
		if zid == "balloon": has_balloon = true
		elif zid == "catapult": has_catapult = true
		elif zid == "digger": has_digger = true
	if node.terrain_preset in ["roof", "scorch_roof"] and not owned_ids.has("flower_pot"):
		warnings.append("屋顶：缺花盆（开局左侧自动刷新6个花盆）")
	if node.terrain_preset in ["pool", "pool_canal"] and not (owned_ids.has("lily_pad") or owned_ids.has("cattail") or owned_ids.has("sea_shroom")):
		warnings.append("泳池：缺睡莲/水生植物")
	if has_balloon and not (owned_ids.has("blover") or owned_ids.has("cattail") or owned_ids.has("starfruit") or ("newton_gravity_apple" in owned_items)):
		warnings.append("气球：缺三叶草/猫尾草/杨桃")
	if has_catapult and not (owned_ids.has("umbrella_leaf") or owned_ids.has("spikeweed")):
		warnings.append("投石车：缺保护伞/地刺")
	if has_digger and not (owned_ids.has("magnet_shroom") or owned_ids.has("potato_mine") or owned_ids.has("spikeweed") or owned_ids.has("gloom_shroom")):
		warnings.append("矿工：缺磁力菇/地刺/忧郁菇")
	if has_heavy:
		var has_dps := (owned_ids.has("cherry_bomb") or owned_ids.has("jalapeno") or owned_ids.has("squash") or owned_ids.has("potato_mine") or owned_ids.has("repeater") or owned_ids.has("threepeater") or owned_ids.has("melon_pult") or owned_ids.has("winter_melon") or owned_ids.has("fume_shroom") or owned_ids.has("gloom_shroom") or owned_ids.has("chomper") or owned_ids.has("spikeweed") or max_star >= 2)
		if not has_dps:
			warnings.append("重甲：缺高阶输出或爆破")

	if node.terrain_preset == "graves" and not (owned_ids.has("threepeater") or owned_ids.has("fume_shroom") or owned_ids.has("gloom_shroom") or owned_ids.has("melon_pult") or owned_ids.has("winter_melon") or owned_ids.has("kernel_pult") or owned_ids.has("starfruit") or owned_ids.has("spikeweed") or owned_ids.has("cherry_bomb") or owned_ids.has("jalapeno")):
		warnings.append("墓碑：缺穿透或抛物线")

	if warnings.is_empty():
		return {"has_warning": false, "warnings": [], "summary": ""}
	var shown: Array[String] = []
	for i in range(mini(2, warnings.size())):
		shown.append(warnings[i])
	return {"has_warning": true, "warnings": warnings, "summary": "\n".join(shown)}


static func estimate_zombie_hp_mult(zid: String, is_boss: bool, wave_num: int, node: MapNode = null, difficulty_id: String = "normal") -> float:
	var eff_diff: String = difficulty_id
	if node != null and node.wave_mod.has("rank_difficulty"):
		eff_diff = str(node.wave_mod.get("rank_difficulty", difficulty_id))
	var d_hp: float = float(DifficultyConfig.get_tier(eff_diff).get("hp_mult", 1.0))
	if is_boss and (EarlyBossCatalog.is_sample(zid) or (node != null and bool(node.wave_mod.get("absolute_base_stats", false)))):
		return EarlyBossCatalog.absolute_hp_mult(zid, node.wave_mod if node != null else {}, eff_diff)
	var g: int = maxi(1, node.wave_num if node != null else wave_num)
	var act_i: int = node.act_index if node != null else clampi((g - 1) / BalanceCurveService.LAYERS_PER_ACT + 1, 1, 3)
	var act_cfg: Dictionary = TowerActConfig.get_act(act_i)
	var wm: Dictionary = node.wave_mod if node != null else {}
	var is_elite: bool = str(wm.get("id", "")) == "elite"
	var is_boss_mod: bool = str(wm.get("id", "")) == "boss"
	var act_hp: float = float(act_cfg.get("hp_mult", 1.0))
	if not is_elite and not is_boss_mod and not bool(wm.get("travel_mode", false)):
		act_hp *= BalanceCurveService.get_act_entry_hp_mult(act_i, g)
	var gf: float = BalanceCurveService.get_progress_floor(g) - 1.0
	var node_hp_m: float = (1.2 * float(wm.get("elite_hp_mult", 1.0))) if is_elite else 1.0
	var boss_hp_m: float = float(wm.get("boss_hp_mult", act_cfg.get("boss_hp_mult", 4.2)))
	var ml := Engine.get_main_loop() as SceneTree
	var rd: Node = ml.root.get_node_or_null("RunData") if (ml != null and ml.root != null) else null
	var asc_m: float = AscensionConfig.get_enemy_hp_mult(rd, is_elite, is_boss_mod) if (rd != null and str(rd.get("difficulty_id")) == eff_diff) else 1.0
	return act_hp * (1.0 + gf * 0.085 + gf * gf * 0.0038) * node_hp_m * d_hp * asc_m * (boss_hp_m if is_boss else 1.0)


static func format_zombie_hover_detail(z_entry: Dictionary, wave_num: int, node: MapNode = null, difficulty_id: String = "normal") -> String:
	var zid := str(z_entry.get("id", "basic"))
	var zname := str(z_entry.get("name", zid))
	var is_boss := bool(z_entry.get("is_boss", false))
	var dr := _get_data_registry()
	var zd: ZombieData = dr.call("get_zombie", zid) as ZombieData if dr else null
	var hp_mult := estimate_zombie_hp_mult(zid, is_boss, wave_num, node, difficulty_id)
	var hp := int(round((zd.max_health if zd else 100.0) * hp_mult))
	var armor := int(round((zd.armor_health if zd else 0.0) * hp_mult)) if (zd and zd.is_armored) else 0
	var spd := int(round(zd.speed if zd else 36.0))
	var armor_str := " 护甲:%d" % armor if armor > 0 else ""
	var weak := _get_weakness_hint(zid)
	return "【%s】血:%d%s 移速:%d | %s" % [zname, hp, armor_str, spd, weak]


static func get_weakness_hint(zid: String) -> String:
	return _get_weakness_hint(zid)


static func _get_weakness_hint(zid: String) -> String:
	match zid:
		"bucket": return "重甲铁桶 · 弱：磁力菇/爆破/地刺"
		"frost_bucket": return "寒霜光环 · 弱：磁力菇/辣椒/集火"
		"newspaper": return "破报狂暴 · 弱：减速+爆发集火"
		"night_sprinter": return "暗夜高速 · 弱：坚果/地刺"
		"frost_cone": return "减速寒气 · 弱：远程点杀"
		"polevault": return "撑杆跳 · 弱：高坚果/坚果诱跳/地刺"
		"screendoor": return "铁门抗冰 · 弱：磁力菇/地刺/大喷菇"
		"football": return "高速重甲抗减速 · 弱：磁力菇/爆破"
		"jackinthebox": return "倒计时自爆 · 弱：集火秒杀/寒冰菇"
		"zomboni": return "碾压铺冰免减速 · 弱：地刺/土豆雷/大嘴花"
		"dancing": return "滑步召4伴舞·暗夜合舞 · 弱：杨桃/大喷菇"
		"disco_dancing": return "巨人级·光环回血提速/闪光滞攻 · 击杀断电控伴舞"
		"backup_dancer": return "伴舞协攻 · 弱：穿透/溅射"
		"disco_backup_dancer": return "高血伴舞·亡语小闪光 · 弱：点杀舞王断电"
		"imp": return "疾速抗寒 · 弱：高坚果/大嘴花/控场"
		"gargantuar": return "重砸+半血抛小鬼 · 弱：双爆破/玉米黄油/冰瓜"
		"giga_gargantuar": return "双倍血重砸+半血抛小鬼 · 弱：四发爆破/冰瓜黄油控杀"
		"frontyard_bucket_breaker": return "T3精英·重击蓄力 · 弱：冰控打断/磁力拆甲"
		"frontyard_tackle_captain": return "T3精英·蓄力冲锋 · 弱：硬控打断/磁力吸盔"
		"frost_rime_guard": return "T3精英·三行霜息 · 弱：火焰破甲/高爆发"
		"frost_ice_roller": return "T3精英·临时冰辙碾压 · 钢轮免爆胎(碾毁地刺/地刺王) · 弱：爆破/高火力"
		"balloon": return "高空免疫平射 · 弱：三叶草秒吹/猫尾草/集火"
		"ladder": return "搭梯越墙 · 弱：磁力菇吸梯/大喷菇"
		"pogo": return "连跳越植物 · 弱：高坚果拦停/磁力菇吸棒"
		"digger": return "掘地偷袭后排 · 弱：磁力菇吸镐/土豆雷/曾哥"
		"catapult": return "远程抛射篮球 · 弱：保护伞弹飞/地刺"
		"dolphin_rider": return "水路跃袭 · 弱：高坚果/缠绕或控场"
		"bobsled": return "冰道极速免疫减速 · 弱：地刺碎车/火爆辣椒"
		"garden_fire_breather": return "蓄火喷焰融冰 · 弱：寒冰打断呛烟/火焰引爆油葫芦反杀"
		"garden_face_changer": return "红加速/白扇挡1弹/黑减伤抗击退 · 弱：大喷菇/抛投/火焰破白脸"
		"garden_stilt_walker": return "无视地刺与普通坚果 · 弱：高坚果拦停、三叶草吹断或黄油震落"
		"garden_tanghulu": return "抛射糖浆降速5串、空靶重敲 · 弱：叶子保护伞弹飞/火炬暖源速融/火焰烧靶缴械"
		"garden_taiji": return "阴阳分劲：邻行搭档分摊35%单体伤害 · 弱：先击杀搭档/范围攻击/眩晕断线"
		"canal_netter": return "越盾撒湿网连绳降速并3咬甩兜溅水 · 弱：点杀/击退/冰晕断绳解网、坚果后留空"
		"canal_sailor": return "锚甲碎后暴走砸地 · 弱：磁力菇吸锚/减速集火"
		"canal_lifeguard": return "集合哨加速周围僵尸 · 弱：优先点杀/大喷菇"
		"canal_diver": return "水路潜行抗减速 · 弱：猫尾草/高坚果拦停/爆破"
		"canal_harpooner": return "中距鱼叉突刺 · 弱：高坚果挡叉/近战秒杀"
		"pansidong_webber": return "破笠留网封格延迟 · 弱：远程集火/三叶草"
		"pansidong_scout": return "盘丝疾行抗减速 · 弱：高坚果/地刺"
		"pansidong_cocoon": return "破茧双孵并提速 · 惧火焰烤巢防孵"
		"pansidong_queen": return "蛛母 Boss · 吐丝裹茧铺禁种网/半血产卵 · 弱：火焰/三叶草"
		"pansidong_spinner": return "吐丝滞攻并立捕弹丝帘 · 弱：火豌豆/抛投/大喷菇"
		"pansidong_rappler": return "标点空降突袭(无视高坚果) · 弱：三叶草/保护伞/火焰/手套"
		"pansidong_guard": return "蛛甲重盾/每5弹反震 · 弱：大喷菇/西瓜投手/灼烧"
		"pansidong_shaman": return "幽灯回血护体/放飞引魂幽灯(盗光+引怪加速) · 弱：子弹打爆/火净/三叶草"
		"pansidong_spiderling": return "高速小体型/啃墙1.2s换道 · 弱：地刺/大喷菇/杨桃"
		"cone": return "路障护甲 · 弱：双发/寒冰压制"
		"flag": return "疾行先锋 · 提前铺好前排输出"
		_: return "基础僵尸"
