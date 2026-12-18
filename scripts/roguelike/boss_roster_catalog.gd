extends RefCounted
class_name BossRosterCatalog

## 每幕多 Boss 变体与多精英变体目录（零 Autoload 静态引用）

const ACT_BOSSES := {
	1: [
		{
			"variant_id": "a1_bucket_warlord", "boss_id": "bucket", "boss_name": "铁桶督军",
			"boss_hp_mult": 4.2, "boss_affix": "armored_plus", "boss_guard": "cone", "boss_escorts": ["polevault", "cone"],
			"boss_tip": "厚重铁桶护甲配撑杆先锋，备好磁力菇或穿透输出。",
			"boss_taunt": "别再躲在那些豌豆后面了！\n我是 铁桶督军，撑杆先锋与路障军团已经在前院外集结完毕——准备好交出脑子了吗？",
		},
		{
			"variant_id": "a1_football_captain", "boss_id": "football", "boss_name": "狂锋橄榄球长",
			"boss_hp_mult": 3.0, "boss_speed_mult": 0.82, "boss_affix": "frost_immune", "boss_guard": "cone", "boss_escorts": ["polevault", "imp"],
			"boss_tip": "高速抗寒冲锋！减速衰减显著，建议备齐高坚果、土豆雷或窝瓜点杀。",
			"boss_taunt": "哨声已经吹响！\n我是 狂锋橄榄球长，你那些冰豌豆拦不住我的抗寒冲锋——十秒内撞碎你的防线！",
		},
	],
	2: [
		{
			"variant_id": "a2_frost_lord", "boss_id": "frost_bucket", "boss_name": "极寒铁桶领主",
			"boss_hp_mult": 5.2, "boss_affix": "giant", "boss_guard": "frost_cone", "boss_escorts": ["football", "screendoor", "zomboni"],
			"boss_tip": "寒霜光环降攻速并伴随重甲护卫，优先火炬供暖与破甲穿透。",
			"boss_taunt": "寒风正在冻结你的阳光防线。\n极寒铁桶领主 将率领冰霜铁桶、冰车与橄榄重装踏平冻土，你的火炬能撑几轮？",
		},
		{
			"variant_id": "a2_zomboni_emperor", "boss_id": "zomboni", "boss_name": "霜碾冰车巨霸",
			"boss_hp_mult": 3.4, "boss_affix": "giant", "boss_guard": "frost_cone", "boss_escorts": ["bobsled", "frost_bucket", "screendoor"],
			"boss_tip": "全路碾压铺冰并伴随雪橇队！地刺可重创其 20% 血甲，火爆辣椒融冰极佳。",
			"boss_taunt": "引擎轰鸣，冰道铺就！\n霜碾冰车巨霸 将把你的草坪压成滑冰场——地刺？顶多刮花我的防滑链！",
		},
	],
	3: [
		{
			"variant_id": "a3_night_marshal", "boss_id": "newspaper", "boss_name": "永夜狂潮统帅",
			"boss_hp_mult": 12.5, "boss_affix": "giant", "boss_guard": "night_sprinter", "boss_escorts": ["football", "jackinthebox", "screendoor", "dancing"],
			"boss_tip": "破报后移速暴涨，配合小丑爆破手与暗夜疾跑，务必备好定身与爆发。",
			"boss_taunt": "房子里的守护者：\n你拒绝了我们的全部条件。永夜狂潮统帅 与小丑爆破手已兵临城下——把脑子与家园拱手献上吧！",
		},
		{
			"variant_id": "a3_dancing_duke", "boss_id": "dancing", "boss_name": "午夜舞王大公",
			"boss_hp_mult": 9.5, "boss_affix": "giant", "boss_guard": "night_sprinter", "boss_escorts": ["backup_dancer", "jackinthebox", "football"],
			"boss_tip": "持续召唤伴舞制造多路杂兵海，优先忧郁菇/大喷菇/寒冰菇/灰烬大范围清场。",
			"boss_taunt": "灯光暗下，舞步响起！\n午夜舞王大公 邀请你的植物共赴最后一支午夜华尔兹——伴舞团永不落幕！",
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


static func roll_boss_for_act(act_index: int, rng: RandomNumberGenerator = null) -> Dictionary:
	var list := get_bosses_for_act(act_index)
	if list.is_empty():
		return {}
	if rng == null:
		return list[0]
	return list[rng.randi() % list.size()]


static func merge_into_act_cfg(act_cfg: Dictionary, variant: Dictionary) -> Dictionary:
	var out := act_cfg.duplicate(true)
	if variant.is_empty():
		return out
	for k in ["variant_id", "boss_id", "boss_name", "boss_hp_mult", "boss_speed_mult", "boss_affix", "boss_guard", "boss_escorts", "boss_tip", "boss_taunt"]:
		if variant.has(k):
			out["boss_variant_id" if k == "variant_id" else k] = variant[k]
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
		"boss_id": str(wave_mod.get("boss_id", act_cfg.get("boss_id", "bucket"))),
		"boss_name": str(wave_mod.get("boss_name", act_cfg.get("boss_name", "阶段首领"))),
		"boss_tip": str(wave_mod.get("boss_tip", act_cfg.get("subtitle", ""))),
		"boss_taunt": str(wave_mod.get("boss_taunt", "")),
	}


static func populate_boss_entries(node: MapNode, act_index: int, act_cfg: Dictionary, ascension: int = 0) -> void:
	if node == null:
		return
	var b_id := str(act_cfg.get("boss_id", "bucket"))
	var b_affix := str(act_cfg.get("boss_affix", "giant" if act_index >= 2 else "armored_plus"))
	node.spawn_entries.append({"id": b_id, "golden": true, "boss": true, "affix": b_affix})
	var guard := str(act_cfg.get("boss_guard", "cone"))
	node.spawn_entries.append({"id": guard, "golden": false})
	node.spawn_entries.append({"id": guard, "golden": false})
	for esc in (act_cfg.get("boss_escorts", []) as Array):
		node.spawn_entries.append({"id": str(esc), "golden": act_index >= 2})
	if ascension >= 4:
		var cap_id := "frost_bucket" if act_index == 2 else ("newspaper" if act_index >= 3 else "bucket")
		node.spawn_entries.append({"id": cap_id, "golden": true})
	node.wave_mod["boss_variant_id"] = str(act_cfg.get("boss_variant_id", ""))
	node.wave_mod["boss_id"] = b_id
	node.wave_mod["boss_name"] = str(act_cfg.get("boss_name", "阶段首领"))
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
	var cap_entry := {"id": cap_id, "golden": true}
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
