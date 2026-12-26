extends RefCounted
class_name SecretSeedCatalog

## 6+1 彩蛋种子目录、别名索引、复合种子解析、兼容互斥表与图鉴线索（零 Autoload 静态引用）

const CORE_IDS: Array[String] = [
	"painful",
	"blood_moon",
	"waterworld",
	"mirror_lawn",
	"party_time",
	"bowling_nuts",
]
const ALL_IDS: Array[String] = [
	"painful",
	"blood_moon",
	"waterworld",
	"mirror_lawn",
	"party_time",
	"bowling_nuts",
	"dave_chaos",
]

const SEEDS := {
	"painful": {
		"id": "painful",
		"name": "怕痛的僵尸",
		"canon": "PAINFUL",
		"aliases": ["PAINFUL", "GLASSARMOR", "怕痛的僵尸", "怕痛"],
		"color": Color(0.76, 0.80, 0.88),
		"accent": Color(0.45, 0.56, 0.72),
		"sticker_name": "怕痛铁锅章",
		"riddle": "那只僵尸把所有属性点都加在了防御上。",
		"summary": "全员披甲减伤20%（65%金属锅/35%陶瓷锅），破甲后进入怕痛状态：普怪承伤250%、首领140%、啃咬-30%，碎甲有概率爆+2G废铁。",
		"unlock_all_six": false,
		"upgrades": [
			{"id": "painful_shockwave", "title": "破甲冲击波", "desc": "破甲时以护甲量35%对110px内僵尸造成冲击伤害", "badge": "爆发"},
			{"id": "painful_scrap", "title": "废铁回收", "desc": "碎甲爆+2G概率提至40%，每战废铁上限提至45G", "badge": "经济"},
			{"id": "painful_magnet", "title": "磁力过载", "desc": "磁力菇冷却-35%，吸甲额外返+15☀并眩晕1.2s", "badge": "克制"},
		],
	},
	"blood_moon": {
		"id": "blood_moon",
		"name": "永夜血月",
		"canon": "DRACULA",
		"aliases": ["DRACULA", "VAMPIRE", "BLOODMOON", "吸血鬼", "永夜血月"],
		"color": Color(0.95, 0.34, 0.38),
		"accent": Color(0.58, 0.10, 0.16),
		"sticker_name": "银蒜驱魔章",
		"riddle": "今晚的大蒜卖得特别好。",
		"summary": "全程强制血月永夜，部分僵尸化为吸血鬼并随幕数增强吸血；大蒜造成真伤+8s禁疗，路灯花圣光灼烧并压制吸血，火焰-50%治疗。",
		"unlock_all_six": false,
		"upgrades": [
			{"id": "blood_holy_spread", "title": "圣光扩散", "desc": "路灯花光照半径+35%，圣光灼烧伤害+40%", "badge": "光照"},
			{"id": "blood_garlic_contagion", "title": "蒜毒传染", "desc": "大蒜反噬时将4s蒜毒厌食传染给120px内吸血鬼", "badge": "蒜毒"},
			{"id": "blood_hunter", "title": "血月猎手", "desc": "圣光或蒜毒击杀吸血鬼额外+2G并使全队4s攻速+10%", "badge": "猎杀"},
		],
	},
	"waterworld": {
		"id": "waterworld",
		"name": "疯狂水世界",
		"canon": "WATERWORLD",
		"aliases": ["WATERWORLD", "FLOODLAWN", "疯狂水世界", "水世界"],
		"color": Color(0.32, 0.78, 1.0),
		"accent": Color(0.10, 0.42, 0.72),
		"sticker_name": "泳池鸭圈章",
		"riddle": "戴夫好像又忘记关洒水器了。",
		"summary": "所有地图强制新增2条深水泳道，泳池升级为5条全水域；开局确定性预铺睡莲并享独立睡莲槽（15☀、冷却-40%），击杀水路怪概率掉漂流瓶。",
		"unlock_all_six": false,
		"upgrades": [
			{"id": "water_lily_bloom", "title": "睡莲繁殖", "desc": "每场额外在第二列铺设免费睡莲，睡莲上方植物攻速+12%", "badge": "载体"},
			{"id": "water_aquatic_surge", "title": "水生狂潮", "desc": "水生植物攻速增至+30%，且伤害+20%", "badge": "强攻"},
			{"id": "water_drift_treasure", "title": "漂流宝藏", "desc": "漂流瓶掉落率提至20%，每战上限提至15个", "badge": "寻宝"},
		],
	},
	"mirror_lawn": {
		"id": "mirror_lawn",
		"name": "镜像草坪",
		"canon": "ZOMBOTANY",
		"aliases": ["ZOMBOTANY", "MIRRORLAWN", "植物僵尸", "镜像草坪"],
		"color": Color(0.56, 0.94, 0.48),
		"accent": Color(0.24, 0.56, 0.22),
		"sticker_name": "植物镜面章",
		"riddle": "对面那颗豌豆，怎么朝着我们飞过来了？",
		"summary": "分幕按预算将敌军替换为植物头僵尸；保护伞3×3反弹敌弹（150%伤），高坚果/南瓜头减伤45%，击杀概率掉免费临时种子包（限3张）。",
		"unlock_all_six": false,
		"upgrades": [
			{"id": "mirror_reflect_plus", "title": "强化反射", "desc": "保护伞反弹伤害提升至210%，反射冷却降至0.18s", "badge": "反击"},
			{"id": "mirror_clone_echo", "title": "镜像复制", "desc": "开战双生沃土增至4块，模仿者冷却-25%", "badge": "阵地"},
			{"id": "mirror_temp_boost", "title": "临时卡强化", "desc": "掉落的临时种子包植物+1阶且掉落概率+6%", "badge": "空投"},
		],
	},
	"party_time": {
		"id": "party_time",
		"name": "草坪周年派对",
		"canon": "05052009",
		"aliases": ["05052009", "CRAZYDAVE", "PARTYTIME", "疯狂戴夫", "周年派对", "草坪周年派对"],
		"color": Color(1.0, 0.84, 0.30),
		"accent": Color(0.84, 0.46, 0.08),
		"sticker_name": "派对彩带章",
		"riddle": "还记得这一切开始的那一天吗？",
		"summary": "官方爽局：6格高稀商店+免费刷新、宝藏雪人倍率翻倍、每幕随机派对惊喜；每战预置礼仪金盏花（存活+20G），迪斯科舞王客串热场。",
		"unlock_all_six": false,
		"upgrades": [
			{"id": "party_super_shop", "title": "超级商店", "desc": "商店额外+1次免费刷新，全体商品再享9折", "badge": "商店"},
			{"id": "party_yeti_feast", "title": "雪人盛宴", "desc": "宝藏雪人出现倍率提升至4倍，击败雪人额外+10G", "badge": "赏金"},
			{"id": "party_legend_luck", "title": "传奇幸运", "desc": "商店与奖励高品质权重再+50%", "badge": "幸运"},
		],
	},
	"bowling_nuts": {
		"id": "bowling_nuts",
		"name": "坚果滚木保龄球",
		"canon": "BOWLING",
		"aliases": ["BOWLING", "WALLNUTBALL", "坚果保龄球", "保龄球"],
		"color": Color(0.92, 0.64, 0.32),
		"accent": Color(0.62, 0.34, 0.12),
		"sticker_name": "保龄全中章",
		"riddle": "坚果最近在申请加入职业联赛。",
		"summary": "坚果系耗阳-35%/冷却-40%，左3列种下直接滚球弹射；配备3格滚球储备栏（开局2球/15s补1球），敌量+40%血-20%，连撞结算阶梯赏金。",
		"unlock_all_six": false,
		"upgrades": [
			{"id": "bowling_split_bounce", "title": "弹射分裂", "desc": "普通滚球第3次命中时分裂出1颗斜向迷你滚球", "badge": "连击"},
			{"id": "bowling_blast_roll", "title": "爆破滚木", "desc": "爆炸坚果范围+35%，普通滚球每次连撞伤+25%", "badge": "重击"},
			{"id": "bowling_combo_master", "title": "连击大师", "desc": "滚球储备自动补球缩至10s，连击金币上限提至60G", "badge": "节奏"},
		],
	},
	"dave_chaos": {
		"id": "dave_chaos",
		"name": "戴夫忘吃药了",
		"canon": "DAVECHAOS",
		"aliases": ["DAVECHAOS", "戴夫忘吃药了"],
		"color": Color(0.86, 0.44, 1.0),
		"accent": Color(0.46, 0.14, 0.72),
		"sticker_name": "天顶平底锅章",
		"riddle": "集齐六枚神秘贴纸后，戴夫会在药瓶底写下第七个口令。",
		"summary": "终极混沌模式：每场战斗从兼容组合表中随机抽取2个彩蛋规则同时生效（自动避开水世界+保龄球冲突）。",
		"unlock_all_six": true,
		"upgrades": [
			{"id": "party_super_shop", "title": "超级商店", "desc": "商店额外+1次免费刷新，全体商品再享9折", "badge": "商店"},
			{"id": "painful_shockwave", "title": "破甲冲击波", "desc": "怕痛破甲时释放冲击波（兼容非怕痛局全队伤害+12%）", "badge": "混沌"},
			{"id": "water_drift_treasure", "title": "漂流宝藏", "desc": "漂流瓶掉落强化，非水世界局每战胜利额外+18G", "badge": "彩蛋"},
		],
	},
}

const CHAOS_INCOMPATIBLE := [["waterworld", "bowling_nuts"]]

const ALMANAC_CLUES := {
	"magnet_shroom": "“听说有只僵尸把属性点全加了防御，输入 PAINFUL 试试磁铁吸锅的滋味。”",
	"garlic": "“戴夫说血月升起时喊出 DRACULA，院子里的吸血鬼会突然挑食。”",
	"plantern": "“当永夜笼罩前院，DRACULA 怕的不仅是蒜味，还有这盏暖黄路灯。”",
	"lily_pad": "“戴夫上周忘关洒水器，嘴里还一直念叨着 WATERWORLD……”",
	"imitater": "“镜子那头传来豌豆声——敢不敢输入 ZOMBOTANY 迎战植物僵尸？”",
	"marigold": "“还记得 05052009 这个日子吗？戴夫把那天变成了草坪周年派对。”",
	"wallnut": "“坚果偷偷报了保龄球联赛，秘密口令据说是 BOWLING。”",
}


static func get_all_ids(include_chaos: bool = true) -> Array[String]:
	return ALL_IDS.duplicate() if include_chaos else CORE_IDS.duplicate()


static func get_def(secret_id: String) -> Dictionary:
	return (SEEDS.get(secret_id, {}) as Dictionary).duplicate(true) if SEEDS.has(secret_id) else {}


static func get_display_name(secret_id: String) -> String:
	return str((SEEDS.get(secret_id, {}) as Dictionary).get("name", secret_id))


static func get_color(secret_id: String) -> Color:
	return (SEEDS.get(secret_id, {}) as Dictionary).get("color", Color(1.0, 0.9, 0.45)) as Color


static func get_almanac_clue(plant_id: String) -> String:
	return str(ALMANAC_CLUES.get(plant_id, ""))


static func get_chaos_compat_pairs() -> Array:
	var out: Array = []
	for i in range(CORE_IDS.size()):
		for j in range(i + 1, CORE_IDS.size()):
			var a := CORE_IDS[i]
			var b := CORE_IDS[j]
			if _is_incompatible(a, b):
				continue
			out.append([a, b])
	return out


static func _is_incompatible(a: String, b: String) -> bool:
	for p in CHAOS_INCOMPATIBLE:
		var pair := p as Array
		if (str(pair[0]) == a and str(pair[1]) == b) or (str(pair[0]) == b and str(pair[1]) == a):
			return true
	return false


static func match_alias(token: String) -> String:
	var key := token.strip_edges().to_upper()
	if key == "":
		return ""
	for sid: String in ALL_IDS:
		var d: Dictionary = SEEDS[sid]
		for av in (d.get("aliases", []) as Array):
			if str(av).strip_edges().to_upper() == key:
				return sid
	return ""


static func parse_input(raw: String, cached_random_seed: int = 0, allow_locked: bool = false) -> Dictionary:
	var s := raw.strip_edges()
	var norm := s.replace("：", ":")
	if norm == "":
		return {"is_secret": false, "secret_id": "", "map_seed": 0, "fixed_map": false, "display_seed": "", "locked": false, "raw": ""}
	var colon := norm.find(":")
	var prefix := norm.substr(0, colon).strip_edges() if colon >= 0 else norm
	var suffix := norm.substr(colon + 1).strip_edges() if colon >= 0 else ""
	if colon >= 0 and prefix.to_upper() == "SEED":
		var forced_val := RunRngService.parse_seed(suffix)
		return {"is_secret": false, "secret_id": "", "map_seed": forced_val, "fixed_map": forced_val > 0, "display_seed": RunRngService.format_seed(forced_val), "locked": false, "raw": s}
	var matched := match_alias(prefix)
	if matched != "":
		var def := SEEDS[matched] as Dictionary
		if bool(def.get("unlock_all_six", false)) and not allow_locked and not SecretSeedMetaService.is_dave_chaos_unlocked():
			return {"is_secret": false, "secret_id": matched, "map_seed": 0, "fixed_map": false, "display_seed": "", "locked": true, "raw": s}
		var fixed := (colon >= 0 and suffix != "")
		var ms := RunRngService.parse_seed(suffix) if fixed else (cached_random_seed if cached_random_seed > 0 else RunRngService.generate_random_seed())
		ms = RunRngService.normalize_seed(ms)
		return {
			"is_secret": true,
			"secret_id": matched,
			"map_seed": ms,
			"fixed_map": fixed,
			"display_seed": "%s:%d" % [str(def["canon"]), ms],
			"locked": false,
			"raw": s,
		}
	var plain := RunRngService.parse_seed(s)
	return {"is_secret": false, "secret_id": "", "map_seed": plain, "fixed_map": plain > 0, "display_seed": RunRngService.format_seed(plain), "locked": false, "raw": s}
