extends RefCounted
class_name BrainTraitCatalog

## 十套校准后的大脑倾向静态目录与植物池顺序（统一金币选卡逻辑已迁至 StarterShopService）

const PLANT_POOL_ORDER := [
	"puff_shroom", "sun_shroom", "lily_pad", "flower_pot", "sea_shroom", "sunflower", "wallnut", "potato_mine",
	"peashooter", "plantern", "garlic", "spikeweed", "fume_shroom", "ice_shroom", "umbrella_leaf", "blover",
	"tall_nut", "kernel_pult", "squash", "snow_pea", "chomper", "magnet_shroom", "starfruit",
	"repeater", "torchwood", "cherry_bomb", "jalapeno", "imitater", "marigold", "pumpkin", "melon_pult", "cattail", "threepeater",
	"gloom_shroom", "winter_melon",
]

const TRAITS: Array[Dictionary] = [
	{
		"id": "ocd", "name": "强迫症大脑", "tag": "空间对称", "icon_plant_id": "snow_pea",
		"accent": Color(0.42, 0.90, 1.0, 1.0),
		"recommended": ["sunflower", "snow_pea", "ice_shroom"],
		"pros": "上下镜像同株伤+8%/速+6%；对称与无伤过波持续叠层",
		"cons": "单边伤-12%；超时不对称或阵亡清层减速，掉血降永久层",
		"summary": "对称共鸣 · 无伤滚雪球",
		"stat_mods": {}, "xp_mult": 1.0, "starting_sun_bonus": 0, "starting_gold_bonus": 0,
	},
	{
		"id": "minimalist", "name": "极简主义大脑", "tag": "少株精英", "icon_plant_id": "threepeater",
		"accent": Color(0.96, 0.80, 0.28, 1.0),
		"recommended": ["sunflower", "threepeater", "wallnut"],
		"pros": "全队伤+25%/速+14%/血+30%，升级-10%；≤8株(不含载具)暴击+12%",
		"cons": "全场最多存活 12 株植物(不含载具)",
		"summary": "精英上限12株 · 单体高额增幅",
		"stat_mods": {"damage_pct": 0.25, "attack_speed_pct": 0.14, "plant_hp_pct": 0.30},
		"xp_mult": 0.90, "starting_sun_bonus": 0, "starting_gold_bonus": 0, "max_plants": 12,
	},
	{
		"id": "monochrome", "name": "纯色偏执大脑", "tag": "同族邻接", "icon_plant_id": "repeater",
		"accent": Color(0.55, 0.96, 0.48, 1.0),
		"recommended": ["peashooter", "repeater", "sunflower"],
		"pros": "开局可重选同卡；四邻接同族触发共振（豌豆伤速、蘑菇伤血、投掷重炮、坚壁叠血、向阳增产）",
		"cons": "场上超 2 个家族(不含载具/爆破)时，每多 1 族全队伤-12%",
		"summary": "同族邻接共振 · ≤2族免罚",
		"stat_mods": {}, "xp_mult": 1.0, "starting_sun_bonus": 0, "starting_gold_bonus": 0,
		"allow_duplicate_pick": true,
	},
	{
		"id": "miser", "name": "守财奴大脑", "tag": "囤阳复利", "icon_plant_id": "sun_shroom",
		"accent": Color(1.0, 0.84, 0.20, 1.0),
		"recommended": ["sun_shroom", "repeater", "wallnut"],
		"pros": "每100☀伤+4.5%(上限36%，与阳能增伤合计封顶1.9×)；结转上限125☀，余阳转金(上限20G)",
		"cons": "种植后全队萎靡1.2s(速-20%)；初阳-25，商店+10%价",
		"summary": "囤阳增伤 · 高结转高利息",
		"stat_mods": {}, "xp_mult": 1.0, "starting_sun_bonus": -25, "starting_gold_bonus": 0,
		"shop_price_mult": 1.10, "carryover_cap": 125, "sun_gold_rate": 4, "sun_gold_cap": 20,
	},
	{
		"id": "hyperactive", "name": "暴躁多动大脑", "tag": "高频种铲", "icon_plant_id": "puff_shroom",
		"accent": Color(0.84, 0.56, 1.0, 1.0),
		"recommended": ["puff_shroom", "sun_shroom", "imitater"],
		"pros": "冷却-25%，铲返70%☀；种/铲叠攻速伤并放追踪孢子",
		"cons": "6s未操作走神(伤-18%/速-12%)；产阳-15%",
		"summary": "快冷高返 · 操作连击放孢子",
		"stat_mods": {"sun_efficiency": -0.15}, "xp_mult": 1.0, "starting_sun_bonus": 0, "starting_gold_bonus": 0,
		"cd_mult": 0.75, "shovel_refund": 0.70,
	},
	{
		"id": "warlord", "name": "以战养战大脑", "tag": "杀敌爆阳", "icon_plant_id": "spikeweed",
		"accent": Color(1.0, 0.44, 0.26, 1.0),
		"recommended": ["peashooter", "spikeweed", "wallnut"],
		"pros": "开局+100☀、伤+10%；攻击汲阳+2☀(单僵0.35s冷却/限速)；击杀爆实体阳光球(10/20/35☀)",
		"cons": "禁用产阳植物，关闭天降阳光；战利阳光上限 999☀(升级可扩容)",
		"summary": "攻击汲阳+击杀爆球 · 阳光上限999☀",
		"stat_mods": {"damage_pct": 0.10}, "xp_mult": 1.0, "starting_sun_bonus": 100, "starting_gold_bonus": 0,
		"ban_tags": ["producer"], "disable_sky_sun": true,
	},
	{
		"id": "masochist", "name": "受虐狂大脑", "tag": "承伤反击", "icon_plant_id": "wallnut",
		"accent": Color(0.95, 0.52, 0.34, 1.0),
		"recommended": ["wallnut", "spikeweed", "sun_shroom"],
		"pros": "生命+30%，被啃反伤；承伤/环境伤充能，阵亡防御植物+2层，掉血永久增幅",
		"cons": "直射/爆炸伤-10%，控制时长-10%",
		"summary": "荆棘反伤 · 承伤充能越咬越强",
		"stat_mods": {"plant_hp_pct": 0.30, "damage_pct": -0.10}, "xp_mult": 1.0,
		"starting_sun_bonus": 0, "starting_gold_bonus": 0, "cc_dur_mult": 0.90,
	},
	{
		"id": "gambler", "name": "偏执赌徒大脑", "tag": "破限暴击", "icon_plant_id": "peashooter",
		"accent": Color(1.0, 0.72, 0.24, 1.0),
		"recommended": ["repeater", "spikeweed", "sunflower"],
		"pros": "暴击+10%(上限90%, 2.25×)可掉金/阳；每波赠能量砖，刷新-20%",
		"cons": "非暴击伤-22%；10%走火随机卡(免高费紫卡)；商店禁锁",
		"summary": "90%暴击上限 · 走火盲盒豪赌",
		"stat_mods": {"crit_chance": 0.10}, "xp_mult": 1.0, "starting_sun_bonus": 0, "starting_gold_bonus": 0,
		"crit_cap": 0.90, "crit_mult": 2.25, "non_crit_mult": 0.78, "disable_shop_lock": true, "shop_reroll_mult": 0.80,
	},
	{
		"id": "bipolar", "name": "双相躁郁大脑", "tag": "姿态切换", "icon_plant_id": "cherry_bomb",
		"accent": Color(0.62, 0.68, 1.0, 1.0),
		"recommended": ["sunflower", "peashooter", "cherry_bomb"],
		"pros": "[R]切蓝/红态(4s冷却)：蓝态产阳+35%/冷-20%，红态伤+32%/速+15%",
		"cons": "蓝态伤-20%；红态停产阳且僵尸提速+15%/啃伤+25%",
		"summary": "蓝态蓄能产阳 ↔ 红态爆发清场",
		"stat_mods": {}, "xp_mult": 1.0, "starting_sun_bonus": 0, "starting_gold_bonus": 0,
	},
	{
		"id": "tactician", "name": "战术大师大脑", "tag": "机动微操", "icon_plant_id": "jalapeno",
		"accent": Color(0.32, 0.92, 0.86, 1.0),
		"recommended": ["snow_pea", "repeater", "sun_shroom"],
		"pros": "手套6s移位赐超频并击退；集火8.4s、增伤+28%(全队刷新15s静止)",
		"cons": "攻击/陷阱静止超35s伤-12%",
		"summary": "手套6s超频 · 强集火精兵调度",
		"stat_mods": {}, "xp_mult": 1.0, "starting_sun_bonus": 0, "starting_gold_bonus": 0,
		"glove_cd": 6.0, "focus_cd": 8.4, "focus_dmg_mult": 1.28,
	},
]


static func get_all_traits() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for t in TRAITS:
		out.append(t.duplicate(true))
	return out


static func get_trait(trait_id: String) -> Dictionary:
	for t in TRAITS:
		if str(t["id"]) == trait_id:
			return t.duplicate(true)
	return {}


static func is_plant_allowed(trait_id: String, pd: PlantData) -> bool:
	if pd == null:
		return false
	var t := get_trait(trait_id)
	var bans: Array = t.get("ban_tags", [])
	for bt in bans:
		if str(bt) in pd.tags:
			return false
	return true


static func allows_duplicate_pick(trait_id: String) -> bool:
	return bool(get_trait(trait_id).get("allow_duplicate_pick", false))


static func resolve_display_name(brain_id: String, hero_id: String = "", dr: Node = null) -> String:
	if brain_id != "":
		var bt := get_trait(brain_id)
		if not bt.is_empty():
			return str(bt["name"])
	if dr != null and hero_id != "":
		var hr: Resource = dr.call("get_hero", hero_id) as Resource
		if hr != null:
			return str(hr.get("hero_name"))
	if hero_id != "":
		var bt2 := get_trait(hero_id)
		if not bt2.is_empty():
			return str(bt2["name"])
	return "经典园丁"
