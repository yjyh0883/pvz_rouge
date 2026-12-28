extends RefCounted
class_name BossRosterCatalog

## 每幕多 Boss 变体与多精英变体目录（零 Autoload 静态引用）

const ACT3_ELITE_CAPTAINS: Array[String] = ["newspaper", "bucket", "frost_bucket"]

const ACT_BOSSES := {
	1: [
		{
			"variant_id": "a2_spider_queen", "boss_id": "pansidong_queen", "boss_name": "盘丝蛛母",
			"portrait_path": "res://assets/ui/bosses/a2_spider_queen.png",
			"boss_skill_config_path": "res://resources/boss/a2_spider_queen.tres",
			"boss_hp_mult": 2.0, "boss_speed_mult": 0.90, "boss_affix": "", "boss_guard": "cone", "boss_escorts": ["pansidong_spiderling", "cone"],
			"boss_tip": "千丝缚阵远程封锁植物攻势并孵化蛛腿小鬼，需强力范围溅射与爆发清理。",
			"boss_taunt": "蛛网已覆满前院。\n盘丝蛛母 将用千丝缚住你的植物，再让蛛腿小鬼群涌而上！",
		},
	],
	2: [
		{
			"variant_id": "a3_baiguling_marshal", "boss_id": "baiguling_banner", "boss_name": "白骨元帅",
			"portrait_path": "res://assets/ui/bosses/a3_baiguling_marshal.png",
			"boss_skill_config_path": "res://resources/boss/a3_baiguling_marshal.tres",
			"boss_hp_mult": 14.0, "boss_speed_mult": 0.78, "boss_affix": "giant", "boss_guard": "baiguling_skull", "boss_escorts": ["baiguling_skull", "cone", "screendoor"],
			"boss_tip": "阵亡僵尸提供骨令，白骨拒马挡直射；用穿透、投手绕过，或在碎骨预警时击破骨垒。",
			"boss_taunt": "白骨战旗不息，骸骨便是我的阵地！\n打碎拒马，才有机会破我的军阵。",
		},
	],
	3: [
		{
			"variant_id": "a3_baiguling_lord", "boss_id": "baiguling_lord", "boss_name": "白骨大将",
			"portrait_path": "res://assets/ui/bosses/a3_baiguling_lord.png",
			"boss_skill_config_path": "res://resources/boss/a3_baiguling_lord.tres",
			"boss_hp_mult": 3.0, "boss_speed_mult": 0.90, "boss_affix": "", "boss_guard": "baiguling_skull", "boss_escorts": ["baiguling_skull", "baiguling_acolyte", "bucket"],
			"boss_tip": "刀势三层后预警横扫或踏步重斩。错列布阵、坚果挡步、蓄力时集火破势；破甲后仅单路攻击。",
			"boss_taunt": "让你的防线见识白骨巨刃！",
		},
		{
			"variant_id": "a3_red_eye_tyrant", "boss_id": "red_eye_tyrant", "boss_name": "红眼暴君",
			"portrait_path": "res://assets/ui/bosses/a3_red_eye_tyrant.png",
			"boss_skill_config_path": "res://resources/boss/a3_red_eye_tyrant.tres",
			"boss_hp_mult": 3.0, "boss_speed_mult": 0.88, "boss_affix": "", "boss_guard": "bucket", "boss_escorts": ["bucket", "imp"],
			"boss_tip": "双锤蓄势三层后释放双锤连砸或裂地重锤；蓄力时集火打断触发破势踉跄。",
			"boss_taunt": "双锤落地，防线粉碎！",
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
	{"id": "el_disco_troupe", "name": "炫彩迪斯科舞团", "hp_mult": 1.05, "count_mult": 1.00, "speed_mult": 1.00, "affix": "", "extra": "disco_troupe", "min_act": 2, "min_col": 4, "tip": "巨人级迪斯科舞王领队开台增援并脉冲鼓舞全队！优先高爆发或冰晕打断，击杀领队可触发断电冷场反制伴舞。"},
	{"id": "el_bucket_breaker", "name": "铁桶破阵队", "hp_mult": 1.02, "count_mult": 1.00, "speed_mult": 1.00, "affix": "armored_plus", "extra": "bucket_breaker", "min_act": 1, "min_col": 4, "max_act": 1, "tip": "T3 精英铁桶破阵手压阵，重击前有预警；冰控、磁力拆甲可打断其蓄力。"},
	{"id": "el_tackle_captain", "name": "冲阵队长突击组", "hp_mult": 1.02, "count_mult": 1.00, "speed_mult": 1.00, "affix": "", "extra": "tackle_captain", "min_act": 1, "min_col": 5, "max_act": 1, "tip": "T3 精英橄榄球冲阵队长领衔，冲锋预警时硬控可打断并制造易伤窗口。"},
	{"id": "el_rime_guard", "name": "冰甲禁卫阵", "hp_mult": 1.05, "count_mult": 1.00, "speed_mult": 1.00, "affix": "frost_immune", "extra": "rime_guard", "min_act": 2, "min_col": 4, "tip": "T3 精英冰甲守卫释放三行霜息；火焰高效破甲，打破冰甲后霜息永久停止。"},
	{"id": "el_ice_roller", "name": "冰辙碾压队", "hp_mult": 1.05, "count_mult": 1.00, "speed_mult": 1.00, "affix": "tenacious", "extra": "ice_roller", "min_act": 2, "min_col": 4, "tip": "T3 精英冰辙压路王铺设临时冰辙并碾压前排；钢轮免地刺爆胎并会一次性碾毁地刺/地刺王，建议靠高火力或爆破击破。"},
]


static func get_bosses_for_act(act_index: int) -> Array[Dictionary]:
	var idx := clampi(act_index, 1, TowerActConfig.TOTAL_ACTS)
	var out: Array[Dictionary] = []
	for bv in (ACT_BOSSES.get(idx, []) as Array):
		out.append((bv as Dictionary).duplicate(true))
	return out


static func get_boss_by_id(variant_id: String) -> Dictionary:
	var early:=EarlyBossCatalog.lookup(variant_id)
	if not early.is_empty():return early
	if variant_id == "":
		return {}
	for act_v in ACT_BOSSES:
		for bv in (ACT_BOSSES[act_v] as Array):
			var d := bv as Dictionary
			if str(d.get("variant_id", "")) == variant_id:
				return d.duplicate(true)
	return {}


static func get_boss_by_zombie_id(boss_id: String) -> Dictionary:
	var early:=EarlyBossCatalog.lookup(boss_id)
	if not early.is_empty():return early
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
	list = list.filter(func(d: Dictionary) -> bool: return ZombieNaturalPool.allows_boss(str(d.get("boss_id", ""))))
	if list.is_empty():
		list = get_bosses_for_act(act_index)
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
	if not ZombieNaturalPool.allows_boss(str(variant.get("boss_id", act_cfg.get("boss_id", "pansidong_queen")))):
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
		"boss_id": str(wave_mod.get("boss_id", act_cfg.get("boss_id", "pansidong_queen"))),
		"boss_name": str(wave_mod.get("boss_name", act_cfg.get("boss_name", "阶段首领"))),
		"boss_tip": str(wave_mod.get("boss_tip", act_cfg.get("subtitle", ""))),
		"boss_taunt": str(wave_mod.get("boss_taunt", "")),
	}


static func populate_boss_entries(node: MapNode, act_index: int, act_cfg: Dictionary, ascension: int = 0) -> void:
	if node == null:
		return
	var b_id := str(act_cfg.get("boss_id", "pansidong_queen"))
	var b_affix := str(act_cfg.get("boss_affix", "giant" if act_index >= 2 else "armored_plus"))
	node.spawn_entries.append({"id": b_id, "golden": true, "boss": true, "affix": b_affix})
	var guard := str(act_cfg.get("boss_guard", "cone"))
	node.spawn_entries.append({"id": guard, "golden": false, "boss_escort": true})
	node.spawn_entries.append({"id": guard, "golden": false, "boss_escort": true})
	for esc in (act_cfg.get("boss_escorts", []) as Array):
		node.spawn_entries.append({"id": str(esc), "golden": act_index >= 2, "boss_escort": true})
	if ascension >= 4:
		var cap_id := "frost_bucket" if act_index == 2 else (ACT3_ELITE_CAPTAINS[posmod(node.col, ACT3_ELITE_CAPTAINS.size())] if act_index >= 3 else "bucket")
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


static func roll_elite_variant(rng: RandomNumberGenerator = null, act_index: int = 2, col: int = 4, seen_ids: Array = []) -> Dictionary:
	var pool: Array[Dictionary] = []
	for ev_v in ELITE_VARIANTS:
		var ev := ev_v as Dictionary
		var min_act := int(ev.get("min_act", 1))
		var max_act := int(ev.get("max_act", 99))
		var min_col := int(ev.get("min_col", 1))
		if act_index <= max_act and (act_index > min_act or (act_index == min_act and col >= min_col)):
			pool.append(ev)
	if pool.is_empty():
		return (ELITE_VARIANTS[0] as Dictionary).duplicate(true)
	if not seen_ids.is_empty():
		var fresh: Array[Dictionary] = pool.filter(func(d: Dictionary) -> bool: return not (str(d.get("id", "")) in seen_ids))
		if fresh.is_empty() and pool.size() > 1:
			var last_id: String = str(seen_ids[seen_ids.size() - 1])
			fresh = pool.filter(func(d: Dictionary) -> bool: return str(d.get("id", "")) != last_id)
		if not fresh.is_empty():
			pool = fresh
	var idx := (rng.randi() % pool.size()) if rng != null else 0
	return (pool[idx] as Dictionary).duplicate(true)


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
	var cap_id := "frost_bucket" if act_index == 2 else (ACT3_ELITE_CAPTAINS[posmod(node.col, ACT3_ELITE_CAPTAINS.size())] if act_index >= 3 else "bucket")
	var src := ev if not ev.is_empty() else node.wave_mod
	var extra := str(src.get("extra", src.get("elite_extra", "")))
	var disco_ok := extra == "disco_troupe" and (act_index >= 3 or (act_index == 2 and node.col >= 4))
	var demoted_map := {"bucket_breaker": "frontyard_bucket_breaker", "tackle_captain": "frontyard_tackle_captain", "rime_guard": "frost_rime_guard", "ice_roller": "frost_ice_roller"}
	var demoted_id := str(demoted_map.get(extra, ""))
	if disco_ok:
		cap_id = "disco_dancing"
	elif demoted_id != "" and CombatPoolHelper.is_demoted_elite_legal(demoted_id, act_index, node.col):
		cap_id = demoted_id
	var cap_entry := {"id": cap_id, "golden": true, "elite_captain": true}
	var affix := str(src.get("affix", src.get("elite_affix", "")))
	if affix != "":
		cap_entry["affix"] = affix
	node.spawn_entries.append(cap_entry)
	match extra:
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
		"disco_troupe":
			node.spawn_entries.append({"id": "disco_backup_dancer" if disco_ok else "cone", "golden": false})
		"bucket_breaker", "rime_guard", "ice_roller":
			node.spawn_entries.append({"id": "cone", "golden": false})
		"tackle_captain":
			node.spawn_entries.append({"id": "imp", "golden": false})
