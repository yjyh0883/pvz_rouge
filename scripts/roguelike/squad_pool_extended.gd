extends RefCounted
class_name SquadPoolExtended

## 扩展主题编队（9 套，补齐水路/盘丝/白骨/古园/雨林/魔匣/报社）、跨界标签与统一轻重怪分级（零 Autoload 静态引用）

const OUTWORLD_POOL_TAGS := ["pansidong", "baiguling", "chinese_garden", "rainforest"]
const EARLY_SCOUT_IDS := ["imp", "newspaper"]
const ACT1_COL2_ALLOW_IDS := [
	"basic", "cone", "bucket", "polevault",
	"imp", "newspaper", "sun_thief", "paint_vandal", "garden_official",
]
const BOSS_ONLY_IDS := ["frontyard_bucket_breaker","frontyard_tackle_captain","frost_rime_guard","frost_ice_roller","pansidong_queen", "red_eye_tyrant", "dr_zomboss"]

const LIGHT_EXPLICIT := ["basic", "cone", "frost_cone", "imp", "pansidong_spiderling", "rainforest_scout", "pansidong_scout", "baiguling_banner", "night_sprinter", "backup_dancer", "disco_backup_dancer"]
const HEAVY_EXPLICIT := ["football", "jackinthebox", "zomboni", "dancing", "disco_dancing", "gargantuar", "baiguling_lord", "catapult", "ladder", "frost_bucket", "bobsled", "pansidong_guard", "pansidong_cocoon", "pansidong_shaman", "canal_sailor", "garden_lantern"]

const HARD_MECHANIC_EXT := {
	"canal_sailor": "aquatic",
	"canal_diver": "aquatic",
	"canal_harpooner": "aquatic",
	"canal_netter": "aquatic",
	"pansidong_webber": "web_control",
	"pansidong_spinner": "web_control",
	"pansidong_rappler": "web_control",
	"pansidong_cocoon": "summon",
	"pansidong_shaman": "summon",
	"baiguling_banner": "summon",
	"garden_lantern": "metal",
}

const PREVIEW_SCOUT_ALLOW := ["rainforest_scout", "pansidong_scout", "newspaper", "garden_official", "rainforest_totem", "baiguling_banner", "cone"]

const MECHANIC_COUNTERS_EXT := {
	"aquatic": ["cattail", "lily_pad", "threepeater", "tall_nut"],
	"web_control": ["tall_nut", "fume_shroom", "cherry_bomb", "jalapeno"],
	"chaos": ["ice_shroom", "snow_pea", "cherry_bomb", "squash"],
}

const MECHANIC_LABELS_EXT := {
	"aquatic": "制水",
	"web_control": "解缠",
	"chaos": "控场",
}

const EXTENDED_SQUADS := [
	{"id": "canal_fleet", "name": "运河水师", "mechanic": "aquatic", "min_act": 1, "min_col": 1, "requires_water": true, "core": ["canal_sailor", "canal_diver", "canal_harpooner", "canal_lifeguard", "canal_netter", "whirlpool_diver"], "fodder": ["basic", "cone"], "tip": "建议：水路撒网封口配漩涡蛙人，备香蒲/睡莲/三叶草并集火哨手"},
	{"id": "amphibious_raid", "name": "水陆两栖", "mechanic": "aquatic", "min_act": 1, "min_col": 2, "requires_water": true, "core": ["dolphin_rider", "canal_harpooner", "whirlpool_diver", "bucket", "cone"], "fodder": ["basic", "cone"], "tip": "建议：水陆同步突袭，水路配香蒲、三叶草与高坚果拦截"},
	{"id": "silk_ambush", "name": "盘丝伏兵", "mechanic": "web_control", "min_act": 1, "min_col": 3, "required_tag": "pansidong", "core": ["pansidong_webber", "pansidong_spinner", "pansidong_scout", "pansidong_rappler"], "fodder": ["basic", "pansidong_spiderling", "cone"], "tip": "建议：缠丝滞攻与悬丝越前排，用远程集火与高坚果护住主C"},
	{"id": "silk_brood", "name": "蛛巢母阵", "mechanic": "summon", "min_act": 2, "min_col": 1, "required_tag": "pansidong", "core": ["pansidong_cocoon", "pansidong_guard", "pansidong_shaman", "pansidong_spiderling"], "fodder": ["pansidong_spiderling", "cone"], "tip": "建议：破茧孵虫配灯巫回血，优先范围穿透或灰烬清场"},
	{"id": "bone_procession", "name": "白骨百鬼", "mechanic": "summon", "min_act": 2, "min_col": 2, "required_tag": "baiguling", "core": ["baiguling_skull", "baiguling_banner", "baiguling_acolyte", "baiguling_lord", "night_sprinter", "cone"], "fodder": ["basic", "cone", "night_sprinter"], "tip": "建议：长颈骨盔配招魂旗、法冠与白骨大将；错开同种植物、优先破冠"},
	{"id": "jade_dynasty", "name": "古园符甲", "mechanic": "metal", "min_act": 1, "min_col": 3, "required_tag": "chinese_garden", "core": ["garden_lantern", "garden_official", "garden_fire_breather", "garden_face_changer", "garden_stilt_walker", "garden_tanghulu", "garden_taiji"], "fodder": ["basic", "cone"], "tip": "建议：古园百戏联袂压阵，备高坚果/三叶草断高跷、寒冰断吐火、穿透破变脸、保护伞挡糖葫芦"},
	{"id": "jungle_tribe", "name": "雨林部族", "mechanic": "rush", "min_act": 1, "min_col": 2, "required_tag": "rainforest", "core": ["rainforest_totem", "rainforest_scout", "polevault", "pogo"], "fodder": ["basic", "cone", "rainforest_scout"], "tip": "建议：羽旗疾冲与图腾推进，早放减速或高坚果阻截"},
	{"id": "carnival_chaos", "name": "狂欢魔匣", "mechanic": "summon", "min_act": 2, "min_col": 4, "core": ["disco_dancing", "jackinthebox", "imp", "cone"], "fodder": ["basic", "cone", "imp"], "tip": "建议：巨人级迪斯科舞王脉冲增益配魔匣压境，优先集火/冰晕打断领队，击杀触发断电冷场"},
	{"id": "news_mob", "name": "暴走报社", "mechanic": "rush", "min_act": 1, "min_col": 1, "core": ["newspaper", "cone", "night_sprinter", "imp"], "fodder": ["basic", "cone"], "tip": "建议：破报后极速狂暴，备坚果阻挡或爆发集火速杀"},
	{"id": "trickster_crew", "name": "诡术扰阵", "mechanic": "chaos", "min_act": 1, "min_col": 4, "core": ["sun_thief", "paint_vandal", "leaf_blower", "mirror_magician"], "fodder": ["basic", "cone"], "tip": "建议：食阳/封砖/逆风/折弹扰阵，善用集火、三叶草与穿透/抛投"},
	{"id": "storm_cult", "name": "雷雾教团", "mechanic": "chaos", "min_act": 2, "min_col": 1, "core": ["fog_sprayer", "lightning_rod", "cleanser_monk", "pot_mover"], "fodder": ["basic", "cone"], "tip": "建议：移动雾霾配避雷伞与净音驱散，备磁力菇、路灯花与前排坚果"},
]


static func get_all_squads(base_squads: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in base_squads:
		out.append(s as Dictionary)
	for s in EXTENDED_SQUADS:
		out.append(s as Dictionary)
	return out


static func get_hard_mechanic(zid: String, base_map: Dictionary) -> String:
	if base_map.has(zid):
		return str(base_map[zid])
	return str(HARD_MECHANIC_EXT.get(zid, ""))


static func get_mechanic_label(mech: String, base_labels: Dictionary) -> String:
	if base_labels.has(mech):
		return str(base_labels[mech])
	return str(MECHANIC_LABELS_EXT.get(mech, mech))


static func get_mechanic_counters(mech: String, base_counters: Dictionary) -> Array:
	if base_counters.has(mech):
		return base_counters[mech] as Array
	return MECHANIC_COUNTERS_EXT.get(mech, []) as Array


static func classify_tier(zid: String, threat_cost: float) -> String:
	if zid in HEAVY_EXPLICIT or threat_cost >= 44.0:
		return "heavy"
	if zid in LIGHT_EXPLICIT or threat_cost <= 24.0:
		return "light"
	return "mid"


static func get_trait_label_ext(zid: String) -> String:
	match zid:
		"garden_lantern": return "铜笠重甲"
		"garden_official": return "符箓疾行"
		"garden_fire_breather": return "吐火融冰"
		"garden_face_changer": return "川剧变脸"
		"garden_stilt_walker": return "高跷跨阵"
		"garden_tanghulu": return "糖浆标枪"
		"garden_taiji": return "阴阳分劲"
		"rainforest_scout": return "羽旗先锋"
		"rainforest_totem": return "图腾面甲"
		"baiguling_skull": return "长脖骨盔"
		"baiguling_banner": return "招魂引军"
		"baiguling_acolyte": return "同根骨火"
		"baiguling_lord": return "骨刀破阵"
		"sun_thief": return "吸阳·击杀双返"
		"mirror_magician": return "镜盾·四发折射"
		"leaf_blower": return "逆风·爆裂反推"
		"fog_sprayer": return "移动薄雾"
		"lightning_rod": return "吸雷护盾·畏磁"
		"paint_vandal": return "刷漆封砖"
		"cleanser_monk": return "净音驱控·畏磁"
		"pot_mover": return "扛移非防植物"
		"whirlpool_diver": return "漩涡降速·潜浮"
		_: return ""


static func append_outworld_tags(q_tags: Array[String]) -> Array[String]:
	var out: Array[String] = q_tags.duplicate()
	for t in OUTWORLD_POOL_TAGS:
		if not (t in out):
			out.append(t)
	return out


static func append_act_outworld_tags(q_tags: Array[String], act_index: int, _col: int) -> Array[String]:
	if act_index >= 2:
		return append_outworld_tags(q_tags)
	return q_tags.duplicate()


static func get_extended_level_cap(zid: String, act: int, is_elite: bool, _is_boss: bool = false) -> int:
	match zid:
		"dancing":
			return (2 if act <= 1 else (3 if act == 2 else 4)) + (1 if (is_elite or _is_boss) else 0)
		"sun_thief", "pot_mover", "paint_vandal", "fog_sprayer", "cleanser_monk", "mirror_magician", "leaf_blower", "lightning_rod", "whirlpool_diver":
			return (2 if act <= 1 else 3) + (1 if (is_elite or _is_boss) else 0)
		"pansidong_shaman", "pansidong_cocoon", "baiguling_banner", "canal_netter", "canal_lifeguard":
			return (2 if act <= 1 else (3 if act == 2 else 4)) + (1 if is_elite else 0)
		"digger", "balloon", "pogo", "ladder", "bobsled":
			return (3 if act <= 1 else (4 if act == 2 else 5)) + (1 if is_elite else 0)
		"football":
			return (2 if act <= 1 else (4 if act == 2 else 5)) + (1 if is_elite else 0)
		"garden_lantern", "garden_fire_breather", "garden_face_changer", "garden_stilt_walker", "garden_tanghulu", "garden_taiji":
			return (2 if act <= 1 else (3 if act == 2 else 4)) + (1 if (is_elite or _is_boss) else 0)
		_:
			return 999


static func trim_preserving_variety(entries: Array, max_total: int, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var all_d: Array[Dictionary] = []
	for e_v in entries:
		all_d.append((e_v as Dictionary).duplicate(true))
	if max_total <= 0 or all_d.size() <= max_total:
		return all_d
	var kept: Array[Dictionary] = []
	var dups: Array[Dictionary] = []
	var seen: Dictionary = {}
	for d in all_d:
		var zid := str(d.get("id", "basic"))
		if not seen.has(zid) and kept.size() < max_total:
			seen[zid] = true
			kept.append(d)
		else:
			dups.append(d)
	RunRngService.shuffle_array(dups, rng)
	var need := max_total - kept.size()
	for i in range(mini(need, dups.size())):
		kept.append(dups[i])
	return kept


static func pick_affordable_under_cap(arr: Array, rem: int, cap_counts: Dictionary, cap_fn: Callable, rng: RandomNumberGenerator) -> ZombieData:
	if arr.is_empty() or rem < 8:
		return null
	var first := arr[rng.randi() % arr.size()] as ZombieData
	if first != null:
		var fc := maxi(8, first.threat_cost)
		if fc <= rem and int(cap_counts.get(first.zombie_id, 0)) < int(cap_fn.call(first.zombie_id)):
			return first
	var valid: Array[ZombieData] = []
	for z_v in arr:
		var zd := z_v as ZombieData
		if zd != null and maxi(8, zd.threat_cost) <= rem and int(cap_counts.get(zd.zombie_id, 0)) < int(cap_fn.call(zd.zombie_id)):
			valid.append(zd)
	return valid[rng.randi() % valid.size()] if not valid.is_empty() else null


static func pick_outworld_ids(pool: Array, exclude_ids: Array[String], count: int, rng: RandomNumberGenerator) -> Array[String]:
	var cands: Array[String] = []
	for item in pool:
		var zd := item as ZombieData
		if zd == null or zd.zombie_id in BOSS_ONLY_IDS or zd.zombie_id in ["flag", "basic", "cone", "yeti_treasure"]:
			continue
		if zd.zombie_id in exclude_ids or zd.zombie_id in cands:
			continue
		if zd.threat_cost <= 55:
			cands.append(zd.zombie_id)
	if cands.is_empty():
		return []
	var picked: Array[String] = []
	var work := cands.duplicate()
	RunRngService.shuffle_array(work, rng)
	for i in range(mini(count, work.size())):
		picked.append(work[i])
	return picked
