extends RefCounted
class_name BossRosterCatalog

## 每幕多 Boss 变体与多精英变体目录（零 Autoload 静态引用）

const ACT_BOSSES := {
	1: [
		{
			"variant_id": "a1_football_captain", "boss_id": "football", "boss_name": "狂锋橄榄球长",
			"portrait_path": "res://assets/ui/bosses/a1_football_captain.png",
			"boss_skill_config_path": "res://resources/boss/a1_football_captain.tres",
			"boss_hp_mult": 3.1, "boss_speed_mult": 0.82, "boss_affix": "frost_immune", "boss_guard": "cone", "boss_escorts": ["polevault", "imp"],
			"boss_tip": "高速抗寒冲锋！减速衰减显著，建议备齐高坚果、土豆雷或窝瓜点杀。",
			"boss_taunt": "哨声已经吹响！\n我是 狂锋橄榄球长，你那些冰豌豆拦不住我的抗寒冲锋——十秒内撞碎你的防线！",
		},
		{
			"variant_id": "a1_catapult_siege", "boss_id": "catapult", "boss_name": "攻城投石巨匠",
			"portrait_path": "res://assets/ui/bosses/a1_catapult_siege.png",
			"boss_skill_config_path": "res://resources/boss/a1_catapult_siege.tres",
			"boss_hp_mult": 4.2, "boss_speed_mult": 0.90, "boss_affix": "armored_plus", "boss_guard": "cone", "boss_escorts": ["cone", "imp"],
			"boss_tip": "远程抛投篮球精准轰炸后排！推荐携带叶子保护伞弹飞投篮，地刺可重创其 20% 血甲。",
			"boss_taunt": "仰望天空吧，后排的花朵们！\n我是 攻城投石巨匠，我的篮球会越过所有坚果直接砸碎你的阳光经济！",
		},
		{
			"variant_id": "a1_disco_duke", "boss_id": "disco_dancing", "boss_name": "炫彩舞王大公",
			"portrait_path": "res://assets/ui/bosses/a1_disco_duke.png",
			"boss_skill_config_path": "res://resources/boss/a1_disco_duke.tres",
			"boss_hp_mult": 10.5, "boss_speed_mult": 0.92, "boss_affix": "armored_plus", "boss_guard": "disco_backup_dancer", "boss_escorts": ["disco_backup_dancer", "cone"],
			"boss_tip": "炫彩滑步切入并反复召唤迪斯科伴舞团，推荐大喷菇穿透或灰烬清场。",
			"boss_taunt": "聚光灯已经打开！\n我是 炫彩舞王大公，伴舞团已经就位——一起来跳这支前院舞曲吧！",
		},
	],
	2: [
		{
			"variant_id": "a2_zomboni_emperor", "boss_id": "zomboni", "boss_name": "霜碾冰车巨霸",
			"portrait_path": "res://assets/ui/bosses/a2_zomboni_emperor.png",
			"boss_skill_config_path": "res://resources/boss/a2_zomboni_emperor.tres",
			"boss_hp_mult": 2.8, "boss_affix": "giant", "boss_guard": "frost_cone", "boss_escorts": ["bobsled", "frost_bucket", "screendoor"],
			"boss_tip": "全路碾压铺冰并伴随雪橇队！地刺可重创其 20% 血甲，火爆辣椒融冰极佳。",
			"boss_taunt": "引擎轰鸣，冰道铺就！\n霜碾冰车巨霸 将把你的草坪压成滑冰场——地刺？顶多刮花我的防滑链！",
		},
		{
			"variant_id": "a2_spider_queen", "boss_id": "pansidong_queen", "boss_name": "盘丝蛛母",
			"portrait_path": "res://assets/ui/bosses/a2_spider_queen.png",
			"boss_skill_config_path": "res://resources/boss/a2_spider_queen.tres",
			"boss_hp_mult": 2.4, "boss_affix": "giant", "boss_guard": "pansidong_scout", "boss_escorts": ["pansidong_spiderling", "frost_cone", "screendoor"],
			"boss_tip": "千丝缚阵远程封锁植物攻势并孵化蛛腿小鬼，需强力范围溅射与爆发清理。",
			"boss_taunt": "蛛网已覆满冻土。\n盘丝蛛母 将用千丝缚住你的植物，再让蛛腿小鬼群涌而上！",
		},
		{
			"variant_id": "a2_jack_overlord", "boss_id": "jackinthebox", "boss_name": "爆裂玩偶领主",
			"portrait_path": "res://assets/ui/bosses/a2_jack_overlord.png",
			"boss_skill_config_path": "res://resources/boss/a2_jack_overlord.tres",
			"boss_hp_mult": 13.2, "boss_speed_mult": 0.78, "boss_affix": "giant", "boss_guard": "frost_cone", "boss_escorts": ["football", "screendoor", "imp"],
			"boss_tip": "领主免疫自爆但极高血量逼近并频繁施放震荡与援军，务必早配控场与单体爆发！",
			"boss_taunt": "叮咚叮咚——摇响狂欢八音盒！\n爆裂玩偶领主 将踩着魔音践踏整条冻土战线！",
		},
	],
	3: [
		{
			"variant_id": "a3_gargantuar_king", "boss_id": "gargantuar", "boss_name": "红眼巨人霸主",
			"portrait_path": "res://assets/ui/bosses/a3_gargantuar_king.png",
			"boss_skill_config_path": "res://resources/boss/a3_gargantuar_king.tres",
			"boss_hp_mult": 1.8, "boss_speed_mult": 0.95, "boss_affix": "giant", "boss_guard": "night_sprinter", "boss_escorts": ["imp", "football", "screendoor"],
			"boss_tip": "红眼强化巨力双锤重砸摧毁前排并抛射小鬼雨！多带控制减速与灰烬爆发分担火力。",
			"boss_taunt": "荒墓大地在脚下震颤！\n红眼巨人霸主 将一棍砸碎你的所有防线——除非你能接住双倍重击！",
		},
		{
			"variant_id": "a3_baiguling_marshal", "boss_id": "baiguling_banner", "boss_name": "白骨元帅",
			"portrait_path": "res://assets/ui/bosses/a3_baiguling_marshal.png",
			"boss_skill_config_path": "res://resources/boss/a3_baiguling_marshal.tres",
			"boss_hp_mult": 16.8, "boss_speed_mult": 0.78, "boss_affix": "giant", "boss_guard": "baiguling_skull", "boss_escorts": ["baiguling_skull", "night_sprinter", "football"],
			"boss_tip": "阵亡僵尸提供骨令，白骨拒马挡直射；用穿透、投手绕过，或在碎骨预警时击破骨垒。",
			"boss_taunt": "白骨战旗不息，骸骨便是我的阵地！\n打碎拒马，才有机会破我的军阵。",
		},
		{
			"variant_id": "a3_baiguling_lord", "boss_id": "baiguling_lord", "boss_name": "白骨大将",
			"portrait_path": "res://assets/ui/bosses/a3_baiguling_lord.png",
			"boss_skill_config_path": "res://resources/boss/a3_baiguling_lord.tres",
			"boss_hp_mult": 3.0, "boss_speed_mult": 0.90, "boss_affix": "", "boss_guard": "baiguling_skull", "boss_escorts": ["baiguling_skull", "baiguling_acolyte", "bucket"],
			"boss_tip": "刀势三层后预警横扫或踏步重斩。错列布阵、坚果挡步、蓄力时集火破势；破甲后仅单路攻击。",
			"boss_taunt": "让你的防线见识白骨巨刃！",
		},
		{
			"variant_id": "a3_dancing_duke", "boss_id": "dancing", "boss_name": "永夜舞王统帅",
			"portrait_path": "res://assets/ui/bosses/a3_dancing_duke.png",
			"boss_skill_config_path": "res://resources/boss/a3_dancing_duke.tres",
			"boss_hp_mult": 12.5, "boss_affix": "giant", "boss_guard": "night_sprinter", "boss_escorts": ["backup_dancer", "jackinthebox", "football"],
			"boss_tip": "永夜华尔兹召唤伴舞海并震荡多路，优先忧郁菇/大喷菇/寒冰菇/灰烬大范围清场。",
			"boss_taunt": "灯光暗下，月华升起！\n永夜舞王统帅 邀请你的植物共赴最后一支永夜华尔兹——伴舞团永不落幕！",
		},
	],
}

# 追加单位禁止包含 EncounterSquadCatalog.HARD_MECHANIC_OF 中的单位，保持精英战硬机制 <= 2
const ELITE_VARIANTS := [
	{"id": "el_iron_guard", "name": "重甲督战队", "hp_mult": 1.15, "count_mult": 1.00, "speed_mult": 1.00, "affix": "armored_plus", "extra": "captain", "tip": "精英队长携带重装护甲词缀且整体血量 +15%，建议破甲或磁力针对。"},
	{"id": "el_swift_raider", "name": "疾风突击营", "hp_mult": 1.00, "count_mult": 1.05, "speed_mult": 1.08, "affix": "frenzied", "extra": "imps", "tip": "全队移速与啃食加快并附带小鬼前锋，开局优先减速与前排承伤。"},
	{"id": "el_swarm_vanguard", "name": "狂潮先遣团", "hp_mult": 0.95, "count_mult": 1.18, "speed_mult": 1.00, "affix": "", "extra": "cones", "tip": "敌军兵力明显扩编，优先范围穿透或溅射输出快速清场。"},
	{"id": "el_frost_rage", "name": "霜怒混合阵", "hp_mult": 1.08, "count_mult": 1.05, "speed_mult": 1.02, "affix": "frost_immune", "extra": "frost", "tip": "队长抗寒且配寒霜单位降攻速，建议搭配火炬供暖与强力点杀。"},
	{"id": "el_bounty_escort", "name": "赏金护卫队", "hp_mult": 1.12, "count_mult": 1.05, "speed_mult": 1.03, "affix": "giant", "extra": "yeti", "tip": "巨化队长压阵并额外护送 1 只宝藏雪人，击杀可赢高额额外金币！"},
]


static func get_bosses_for_act(act_index: int) -> Array[Dictionary]:
	var idx := clampi(act_index, 1, TowerActConfig.TOTAL_ACTS)
	var out: Array[Dictionary] = []
	for bv in (ACT_BOSSES.get(idx, []) as Array):
		out.append((bv as Dictionary).duplicate(true))
	return out


static func get_boss_by_id(variant_id: String) -> Dictionary:
	if variant_id == "":
		return {}
	for act_v in ACT_BOSSES:
		for bv in (ACT_BOSSES[act_v] as Array):
			var d := bv as Dictionary
			if str(d.get("variant_id", "")) == variant_id:
				return d.duplicate(true)
	return {}


static func get_boss_by_zombie_id(boss_id: String) -> Dictionary:
	if boss_id == "":
		return {}
	for act_v in ACT_BOSSES:
		for bv in (ACT_BOSSES[act_v] as Array):
			var d := bv as Dictionary
			if str(d.get("boss_id", "")) == boss_id:
				return d.duplicate(true)
	return {}


static func get_boss_portrait_path(id_or_variant: String) -> String:
	var d := get_boss_by_id(id_or_variant)
	if d.is_empty():
		d = get_boss_by_zombie_id(id_or_variant)
	return str(d.get("portrait_path", ""))


static func get_boss_config_path(id_or_variant: String) -> String:
	var d := get_boss_by_id(id_or_variant)
	if d.is_empty():
		d = get_boss_by_zombie_id(id_or_variant)
	return str(d.get("boss_skill_config_path", ""))


static func roll_boss_for_act(act_index: int, rng: RandomNumberGenerator = null, exclude_ids: Array = []) -> Dictionary:
	var list := get_bosses_for_act(act_index)
	if not ZombieNaturalPool.expanded():
		list = list.filter(func(d: Dictionary) -> bool: return ZombieNaturalPool.is_original(str(d.get("boss_id", ""))))
	if list.is_empty():
		return {}
	var pool: Array[Dictionary] = []
	for d in list:
		var vid := str(d.get("variant_id", ""))
		var bid := str(d.get("boss_id", ""))
		if not (vid in exclude_ids) and not (bid in exclude_ids):
			pool.append(d)
	if pool.is_empty():
		pool = list
	if rng == null:
		return pool[0]
	return pool[rng.randi() % pool.size()]


static func merge_into_act_cfg(act_cfg: Dictionary, variant: Dictionary) -> Dictionary:
	var out := act_cfg.duplicate(true)
	if not ZombieNaturalPool.allows(str(variant.get("boss_id", act_cfg.get("boss_id", "football")))):
		variant = roll_boss_for_act(int(act_cfg.get("act", 3)))
	if variant.is_empty():
		return out
	for k in ["variant_id", "boss_id", "boss_name", "portrait_path", "boss_skill_config_path", "boss_hp_mult", "boss_speed_mult", "boss_affix", "boss_guard", "boss_escorts", "boss_tip", "boss_taunt"]:
		if variant.has(k):
			out["boss_variant_id" if k == "variant_id" else ("boss_portrait_path" if k == "portrait_path" else k)] = variant[k]
	return out


static func resolve_boss_display(act_index: int, wave_mod: Dictionary = {}, act_boss_variant_id: String = "") -> Dictionary:
	var vid := str(wave_mod.get("boss_variant_id", act_boss_variant_id))
	var by_id := get_boss_by_id(vid)
	if not by_id.is_empty():
		return by_id
	var act_cfg := TowerActConfig.get_act(act_index)
	var fallback := get_bosses_for_act(act_index)
	if not fallback.is_empty():
		var first := fallback[0]
		if str(wave_mod.get("boss_id", "")) == "" or str(wave_mod.get("boss_id", "")) == str(first["boss_id"]):
			return first
	return {
		"variant_id": vid,
		"boss_id": str(wave_mod.get("boss_id", act_cfg.get("boss_id", "football"))),
		"boss_name": str(wave_mod.get("boss_name", act_cfg.get("boss_name", "阶段首领"))),
		"boss_tip": str(wave_mod.get("boss_tip", act_cfg.get("subtitle", ""))),
		"boss_taunt": str(wave_mod.get("boss_taunt", "")),
	}


static func populate_boss_entries(node: MapNode, act_index: int, act_cfg: Dictionary, ascension: int = 0) -> void:
	if node == null:
		return
	var b_id := str(act_cfg.get("boss_id", "football"))
	var b_affix := str(act_cfg.get("boss_affix", "giant" if act_index >= 2 else "armored_plus"))
	node.spawn_entries.append({"id": b_id, "golden": true, "boss": true, "affix": b_affix})
	var guard := str(act_cfg.get("boss_guard", "cone"))
	node.spawn_entries.append({"id": guard, "golden": false, "boss_escort": true})
	node.spawn_entries.append({"id": guard, "golden": false, "boss_escort": true})
	for esc in (act_cfg.get("boss_escorts", []) as Array):
		node.spawn_entries.append({"id": str(esc), "golden": act_index >= 2, "boss_escort": true})
	if ascension >= 4:
		var cap_id := "frost_bucket" if act_index == 2 else ("newspaper" if act_index >= 3 else "bucket")
		node.spawn_entries.append({"id": cap_id, "golden": true})
	node.wave_mod["boss_variant_id"] = str(act_cfg.get("boss_variant_id", ""))
	node.wave_mod["boss_id"] = b_id
	node.wave_mod["boss_name"] = str(act_cfg.get("boss_name", "阶段首领"))
	node.wave_mod["boss_portrait_path"] = str(act_cfg.get("boss_portrait_path", get_boss_portrait_path(str(act_cfg.get("boss_variant_id", b_id)))))
	node.wave_mod["boss_hp_mult"] = float(act_cfg.get("boss_hp_mult", 4.2))
	if act_cfg.has("boss_speed_mult"):
		node.wave_mod["boss_speed_mult"] = float(act_cfg["boss_speed_mult"])
	node.wave_mod["boss_tip"] = str(act_cfg.get("boss_tip", ""))
	if act_cfg.has("boss_taunt"):
		node.wave_mod["boss_taunt"] = str(act_cfg["boss_taunt"])


static func roll_elite_variant(rng: RandomNumberGenerator = null) -> Dictionary:
	var idx := (rng.randi() % ELITE_VARIANTS.size()) if rng != null else 0
	return (ELITE_VARIANTS[idx] as Dictionary).duplicate(true)


static func apply_elite_mod_defaults(wave_mod: Dictionary, ev: Dictionary) -> void:
	if ev.is_empty():
		return
	wave_mod["name"] = str(ev.get("name", "精英围城"))
	wave_mod["elite_variant_id"] = str(ev.get("id", ""))
	wave_mod["elite_hp_mult"] = float(ev.get("hp_mult", 1.0))
	wave_mod["elite_tip"] = str(ev.get("tip", ""))
	wave_mod["elite_affix"] = str(ev.get("affix", ""))
	wave_mod["elite_extra"] = str(ev.get("extra", ""))
	wave_mod["count_mult"] = float(wave_mod.get("count_mult", 1.25)) * float(ev.get("count_mult", 1.0))
	wave_mod["speed_mult"] = float(wave_mod.get("speed_mult", 1.06)) * float(ev.get("speed_mult", 1.0))


static func append_elite_entries(node: MapNode, act_index: int, ev: Dictionary = {}) -> void:
	if node == null:
		return
	var cap_id := "frost_bucket" if act_index == 2 else ("newspaper" if act_index >= 3 else "bucket")
	var cap_entry := {"id": cap_id, "golden": true, "elite_captain": true}
	var src := ev if not ev.is_empty() else node.wave_mod
	var affix := str(src.get("affix", src.get("elite_affix", "")))
	if affix != "":
		cap_entry["affix"] = affix
	node.spawn_entries.append(cap_entry)
	match str(src.get("extra", src.get("elite_extra", ""))):
		"captain":
			node.spawn_entries.append({"id": cap_id, "golden": false})
		"imps":
			node.spawn_entries.append({"id": "imp", "golden": false})
			node.spawn_entries.append({"id": "imp", "golden": false})
		"cones":
			node.spawn_entries.append({"id": "cone", "golden": false})
			node.spawn_entries.append({"id": "cone", "golden": false})
		"frost":
			node.spawn_entries.append({"id": "frost_bucket" if act_index >= 2 else "frost_cone", "golden": false})
		"yeti":
			node.spawn_entries.append({"id": "yeti_treasure", "golden": true, "yeti": true})
