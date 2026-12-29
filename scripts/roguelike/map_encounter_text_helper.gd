extends RefCounted
class_name MapEncounterTextHelper

## 遭遇战预览标签、战术提示、节点标题与非战斗节点描述生成辅助类
## 注意：不直接引用 Autoload 全局符号，以兼容 --script 数据校验


static func get_zombie_trait_label(zid: String, is_boss: bool) -> String:
	if is_boss:
		return "首领"
	match zid:
		"duck_tube": return "水路游泳"
		"duck_cone": return "水路路障护头"
		"duck_bucket": return "水路铁桶重甲"
		"bucket": return "超厚铁桶"
		"cone": return "路障护甲"
		"frost_cone": return "寒霜减攻速"
		"frost_bucket": return "寒霜光环"
		"newspaper": return "破报狂暴"
		"night_sprinter": return "暗夜疾跑"
		"polevault": return "撑杆跃植物"
		"screendoor": return "铁门抗冰"
		"football": return "疾冲重甲"
		"jackinthebox": return "自爆范围"
		"zomboni": return "碾压铺冰"
		"dancing": return "滑步召伴舞"
		"disco_dancing": return "舞池光环·巨人级"
		"backup_dancer": return "伴舞协攻"
		"disco_backup_dancer": return "高血伴舞·亡语闪光"
		"imp": return "疾速突袭"
		"gargantuar": return "巨力砸扁+抛小鬼"
		"giga_gargantuar": return "双倍血·巨力砸扁+抛小鬼"
		"balloon": return "高空飞行"
		"ladder": return "搭梯越障"
		"pogo": return "撑杆连跳"
		"digger": return "掘地偷袭后排"
		"catapult": return "远程抛射篮球"
		"dolphin_rider": return "水路跃袭"
		"bobsled": return "冰道极速雪橇"
		"canal_netter": return "越盾连绳·甩兜溅水"
		"canal_sailor": return "锚甲·碎锚暴走"
		"canal_lifeguard": return "集合哨加速"
		"canal_diver": return "水路·铜盔可破/抗减速"
		"canal_harpooner": return "中距鱼叉突刺"
		"frontyard_bucket_breaker": return "T3精英·重击破阵"
		"frontyard_tackle_captain": return "T3精英·蓄力冲锋"
		"frost_rime_guard": return "T3精英·三行霜息"
		"frost_ice_roller": return "T3精英·冰辙碾压"
		"flag": return "疾行先锋"
		"yeti_treasure": return "宝箱怪"
		_:
			var ext_lbl := SquadPoolExtended.get_trait_label_ext(zid)
			if ext_lbl != "":
				return ext_lbl
			var dlc_lbl := ZombieDlcCatalog.get_trait_label(zid)
			return dlc_lbl if dlc_lbl != "" else "常规"


static func build_tactical_tip(node: MapNode) -> String:
	if node.terrain_preset == "flooded_yard": return "五条深水泳道，每路预置1片免费睡莲；支援托盘可补充睡莲。水生植物攻速+15%，击杀水路僵尸可能掉落漂流瓶。"
	if node.terrain_preset == "roof_waterpark": return "屋顶水上乐园：第2/4行流水滑道会使植物渐进漂移，布置睡莲并利用水闸稳定水上防线；其余为屋顶陆地。"
	if node.env_hazard.has("flood_plan"): return FloodWeatherService.describe_plan(node.env_hazard)
	if str(node.wave_mod.get("id", "")) == "conveyor":
		return "建议：传送带按幕推送匹配植物，无需产阳，及时部署防卡带！"
	var hid := str(node.env_hazard.get("id", "clear"))
	var fc := str(node.env_hazard.get("forecast_short", ""))
	if "暴雪" in fc or "降雪" in fc or hid in ["snow", "blizzard"]:
		return "建议：严寒强化冰系并冻伤无热源植物，优先火炬供暖或寒冰"
	if "冰雹" in fc or hid == "hail":
		return "建议：冰雹砸无防植物，推荐保护伞格挡或坚果/地下植物"
	if "酷暑" in fc or hid == "heatwave":
		return "建议：酷暑加速向日葵并引发烧根，推荐保护伞遮阴或花盆"
	var end_tip := EndingBiomeRules.get_biome_tactical_tip(node.terrain_preset)
	if end_tip != "":
		return end_tip
	var biome_tip := BiomeEnvCatalog.get_tactical_tip(node)
	if biome_tip != "":
		return biome_tip
	if hid in ["fog", "light_fog", "fog_lightning"] or "雾" in fc:
		return "建议：雾霾削弱视野，推荐路灯花/三叶草/火炬或透视植物"
	if hid == "rainstorm" or "暴雨" in fc:
		return "建议：暴雨生水坑令陆生植物沤根，注意睡莲/保护伞"
	if node.terrain_preset == "ice_lanes":
		return "建议：2/4行冰面加速僵尸，推荐辣椒融冰或地刺/寒冰"
	if node.terrain_preset == "frozen_lake":
		return "冰封湖面：重击与火焰会裂冰变水"
	if node.time_of_day == "night":
		return "建议：黑夜天阳慢且菌菇增强，推荐阳光菇/小喷菇/大喷菇"
	if node.terrain_preset == "graves":
		return "建议：右侧墓碑占格，前中排布置穿透或集火火力"
	var sq_tip := str(node.wave_mod.get("squad_tip", ""))
	if sq_tip != "":
		return sq_tip
	if node.terrain_preset == "chinese_garden":
		return "建议：中式园林异侠出没，备高坚果/保护伞/寒冰控场化解杂技连招"
	if node.node_type == MapNode.NodeType.ELITE or node.node_type == MapNode.NodeType.BOSS:
		return "建议：高压尸潮来袭，善用 [Q]缓时 与 [F]集火 重点点杀"
	return "建议：善用能量砖增益格布置主力输出"


static func build_node_title(node: MapNode, act_cfg: Dictionary = {}) -> String:
	if node.terrain_preset == "flooded_yard": return "洪水后院"
	if node.terrain_preset == "roof_waterpark": return "屋顶水上乐园"
	if node.terrain_preset == "frozen_lake": return "冰封湖面 · 精英战" if node.node_type == MapNode.NodeType.ELITE else "冰封湖面 · 困难战"
	if node.node_type == MapNode.NodeType.BOSS:
		var b_name := str(act_cfg.get("boss_name", "终极首领"))
		return ("%s · 终极决战" if int(node.act_index) >= EndingRouteService.compute_effective_max_acts() else "%s · 首领战") % b_name
	var prefix := "暗夜" if node.time_of_day == "night" else ("黄昏" if node.time_of_day == "dusk" else "白昼")
	if node.node_type == MapNode.NodeType.ELITE:
		var el_name := str(node.wave_mod.get("name", ""))
		return ("%s · 精英战" % el_name) if el_name != "" and el_name != "精英围城" else ("%s%s·精英战" % [prefix, node.get_short_env_tag()])
	var suffix := "困难战" if node.is_hard_battle() else "遭遇战"
	return "%s%s·%s" % [prefix, node.get_short_env_tag(), suffix]


static func populate_non_combat(node: MapNode, rng: RandomNumberGenerator, opts: Dictionary = {}) -> void:
	node.time_of_day = "day"
	node.terrain_preset = "standard"
	node.env_hazard = EnvironmentService.get_hazard_template("clear")
	if node.node_type == MapNode.NodeType.EVENT:
		var erng: RandomNumberGenerator = opts.get("event_rng", rng) as RandomNumberGenerator if opts.get("event_rng", null) is RandomNumberGenerator else rng
		node.event_id = MapEventChainHelper.pick_event_for_map_node(erng, node.act_index, opts)
		node.node_name = "神秘奇遇"
		node.wave_summary = "随机事件（无战斗）"
		node.reward_preview = MapEventService.get_event_preview_text(node.event_id)
		node.tactical_tip = "奇遇可获取饰品、升星卡或脑细胞，注意权衡代价"
		node.risk_level = 1
	elif node.node_type == MapNode.NodeType.SHOP:
		node.node_name = "戴夫后备箱商店"
		node.wave_summary = "戴夫移动商店（5格货架 · 含特价签）"
		node.reward_preview = "5格货架 + 1件65折特价 + 1次免费刷新，支持购卡升阶、饰品、锁卡与修车回血"
		node.tactical_tip = "每幕中后段固定刷新2座商店，攒足金币后集中补强或修车"
		node.risk_level = 0
	elif node.node_type == MapNode.NodeType.REST:
		var rest_hp := BalanceCurveService.get_rest_heal(node.act_index, int(opts.get("max_lives", RunModifierHelper.MAX_BASE_LIVES)), int(opts.get("ascension", 0)))
		node.node_name = "花园休整营"
		node.wave_summary = "三选一休整节点"
		node.reward_preview = "可选：回血+%d修满车 / +%d脑细胞 / 指定绿蓝+2(紫传+1)经验" % [rest_hp, BalanceCurveService.get_rest_cells(node.act_index)]
		node.tactical_tip = "恢复防线或推进高阶植物的安全区"
		node.risk_level = 0
	elif node.node_type == MapNode.NodeType.TREASURE:
		node.node_name = "秘藏宝箱"
		node.wave_summary = "免费宝藏节点"
		var tr := BalanceCurveService.get_treasure_rewards(node.act_index); node.reward_preview = "免费三选一：+%dG / 未拥有饰品 / +%d脑细胞" % [int(tr["gold"]), int(tr["cells"])]
		node.tactical_tip = "免费领取金币、饰品或脑细胞"
		node.risk_level = 0


static func resolve_preview(node: MapNode, rd: Node) -> String:
	if node == null:
		return ""
	if node.node_type == MapNode.NodeType.REST and rd != null:
		var max_hp: int = RunModifierHelper.get_max_lives(rd)
		var rest_hp: int = mini(max_hp, BalanceCurveService.get_rest_heal(node.act_index, max_hp, AscensionConfig.get_level(rd)) + VitalityItemEffects.get_camp_rest_heal_bonus(rd))
		return "可选：回血+%d修车 / +%d脑细胞 / 指定绿蓝+2(紫传+1)经验" % [rest_hp, BalanceCurveService.get_rest_cells(node.act_index)]
	return node.reward_preview
