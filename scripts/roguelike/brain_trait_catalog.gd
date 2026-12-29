extends RefCounted
class_name BrainTraitCatalog



const PLANT_POOL_ORDER: = [
	"puff_shroom", "sun_shroom", "lily_pad", "flower_pot", "sea_shroom", "sunflower", "wallnut", "potato_mine", 
	"peashooter", "plantern", "garlic", "spikeweed", "fume_shroom", "ice_shroom", "umbrella_leaf", "blover", 
	"tall_nut", "explode_o_nut", "giant_wallnut", "kernel_pult", "squash", "snow_pea", "chomper", "magnet_shroom", "starfruit", 
	"repeater", "torchwood", "cherry_bomb", "jalapeno", "imitater", "marigold", "pumpkin", "melon_pult", "cattail", "threepeater", 
	"gloom_shroom", "winter_melon", "doom_shroom", "cabbage_pult", "cactus", "gatling_pea", "twin_sunflower", "spikerock", "scaredy_shroom", "split_pea", "tangle_kelp", "hypno_shroom", "grave_buster", "gold_magnet", "coffee_bean",
]

const TRAITS: Array[Dictionary] = [
	{
		"id": "ocd", "name": "强迫症患者大脑", "tag": "空间对称", "icon_plant_id": "snow_pea",
		"icon_path": "res://assets/ui/brains/brain_ocd.png",
		"accent": Color(0.42, 0.9, 1.0, 1.0), 
		"recommended": ["sunflower", "snow_pea", "ice_shroom"], 
		"pros": "上下镜像同株伤+8%/速+6%；对称与无伤过波持续叠层；宽限随卡冷却延长且前排坚果阵亡不断无伤", 
		"cons": "单边伤-12%；超时不对称或非坚果阵亡清层减速，掉血降1层永久层", 
		"summary": "对称共鸣 · 无伤滚雪球", 
		"stat_mods": {}, "xp_mult": 1.0, "starting_sun_bonus": 0, "starting_gold_bonus": 0, 
	}, 
	{
		"id": "minimalist", "name": "极简主义大脑", "tag": "少株精英", "icon_plant_id": "threepeater",
		"icon_path": "res://assets/ui/brains/brain_minimalist.png",
		"accent": Color(0.96, 0.8, 0.28, 1.0), 
		"recommended": ["sunflower", "threepeater", "wallnut"], 
		"pros": "初阳+50，全队伤+25%/速+15%/血+30%；自带同名叠种✦2；暴击触发金环爆裂(95px 45%溅射)；每空1位+2.5%暴/+3%速(上限6空位)", 
		"cons": "全场最多存活 12 株植物(不含载具，叠种不占上限)", 
		"summary": "精英12株 · 自带叠种✦2 · 暴击爆裂清群", 
		"stat_mods": {"damage_pct": 0.25, "attack_speed_pct": 0.15, "plant_hp_pct": 0.3}, 
		"xp_mult": 1.0, "starting_sun_bonus": 50, "starting_gold_bonus": 0, "max_plants": 12, 
	}, 
	{
		"id": "monochrome", "name": "种族主义大脑", "tag": "同族邻接", "icon_plant_id": "repeater",
		"icon_path": "res://assets/ui/brains/brain_monochrome.png",
		"accent": Color(0.55, 0.96, 0.48, 1.0), 
		"recommended": ["peashooter", "repeater", "sunflower"], 
		"pros": "开局可重选同卡；四邻接同族触发共振（豌豆伤速、蘑菇伤血、投掷重炮、坚壁叠血、向阳增产）", 
		"cons": "场上超 2 个家族(不含载具/爆破)时，每多 1 族全队伤-12%", 
		"summary": "同族邻接共振 · ≤2族免罚", 
		"stat_mods": {}, "xp_mult": 1.0, "starting_sun_bonus": 0, "starting_gold_bonus": 0, 
		"allow_duplicate_pick": true, 
	}, 
	{
		"id": "miser", "name": "铁公鸡大脑", "tag": "囤阳复利", "icon_plant_id": "sun_shroom",
		"icon_path": "res://assets/ui/brains/brain_miser.png",
		"accent": Color(1.0, 0.84, 0.2, 1.0), 
		"recommended": ["sun_shroom", "repeater", "wallnut"], 
		"pros": "每75☀伤+4.5%(上限36%，与阳能增伤合计封顶1.9×)；结转125☀，余阳每100☀换5G(限25G)，波末3%利息(限8G)", 
		"cons": "种植后全队萎靡0.8s(速-12%)；商店+5%价", 
		"summary": "囤阳增伤 · 高结转高利息", 
		"stat_mods": {}, "xp_mult": 1.0, "starting_sun_bonus": 0, "starting_gold_bonus": 0, 
		"shop_price_mult": 1.05, "carryover_cap": 125, "sun_gold_rate": 5, "sun_gold_cap": 25, 
	}, 
	{
		"id": "hyperactive", "name": "多动症大脑", "tag": "高频种铲", "icon_plant_id": "puff_shroom",
		"icon_path": "res://assets/ui/brains/brain_hyperactive.png",
		"accent": Color(0.84, 0.56, 1.0, 1.0), 
		"recommended": ["puff_shroom", "sun_shroom", "imitater"], 
		"pros": "冷却-25%，开局阳光铲(铲返50%☀)；种/铲叠攻速伤并放追踪孢子(随幕成长)", 
		"cons": "6s后每2s掉1层，8s未操作走神(伤-12%/速-8%)；产阳-10%", 
		"summary": "快冷高返 · 操作连击放孢子", 
		"stat_mods": {"sun_efficiency": -0.10}, "xp_mult": 1.0, "starting_sun_bonus": 0, "starting_gold_bonus": 0, 
		"cd_mult": 0.75, "shovel_refund": 0.5, 
	}, 
	{
		"id": "warlord", "name": "战斗狂大脑", "tag": "杀敌爆阳", "icon_plant_id": "spikeweed",
		"icon_path": "res://assets/ui/brains/brain_warlord.png",
		"accent": Color(1.0, 0.44, 0.26, 1.0), 
		"recommended": ["scaredy_shroom", "peashooter", "spikeweed", "wallnut"], 
		"pros": "开局+100☀、伤+10%；攻击汲阳+2☀(单僵0.35s冷却/限速)；击杀爆阳光球(速杀返剩额40%)", 
		"cons": "禁用产阳植物，关闭天降阳光；战利阳光上限 999☀(升级可扩容)", 
		"summary": "攻击汲阳+击杀爆球 · 阳光上限999☀", 
		"stat_mods": {"damage_pct": 0.1}, "xp_mult": 1.0, "starting_sun_bonus": 100, "starting_gold_bonus": 0, 
		"ban_tags": ["producer"], "disable_sky_sun": true, 
	}, 
	{
		"id": "masochist", "name": "M大脑", "tag": "承伤反击", "icon_plant_id": "wallnut", 
		"icon_path": "res://assets/ui/brains/brain_masochist.png", 
		"accent": Color(0.95, 0.52, 0.34, 1.0), 
		"recommended": ["wallnut", "spikeweed", "sun_shroom"], 
		"pros": "生命+40%，被啃反伤1.2%最大生命(10~140)；承伤300/防御株阵亡叠战意(+6%伤/层，上限6层)；扣血/血祭可充入血怒过载(上限+4层，每层+6%伤/+3%速)", 
		"cons": "全队攻速-8%", 
		"summary": "厚血荆棘反伤 · 承伤震击叠战意", 
		"stat_mods": {"plant_hp_pct": 0.4, "attack_speed_pct": -0.08}, "xp_mult": 1.0, 
		"starting_sun_bonus": 0, "starting_gold_bonus": 0, 
	}, 
	{
		"id": "chaos_seed", "name": "赌狗大脑", "tag": "随机突变", "icon_plant_id": "imitater",
		"icon_path": "res://assets/ui/brains/brain_chaos_seed.png",
		"accent": Color(0.98, 0.58, 0.92, 1.0), 
		"recommended": ["peashooter", "wallnut", "sunflower"], 
		"pros": "按原卡阳光开盒(最低25☀，-25至+50☀，8%奇迹+100☀)，产物伤/速/血+15%；产阳45%保底且非爆破防空爆", 
		"cons": "赌定离手（盲盒铲除不退阳，可改铸筹码/改命铲）；商店禁用锁定", 
		"summary": "按阳光随机出强力植物 · 产物全属性+15%", 
		"stat_mods": {}, "xp_mult": 1.0, "starting_sun_bonus": 0, "starting_gold_bonus": 0, 
		"disable_shop_lock": true, 
	}, 
	{
		"id": "bipolar", "name": "两面派大脑", "tag": "姿态切换", "icon_plant_id": "cherry_bomb", 
		"icon_path": "res://assets/ui/brains/brain_bipolar.png", 
		"accent": Color(0.45, 0.78, 1.0, 1.0), 
		"recommended": ["sunflower", "peashooter", "cherry_bomb"], 
		"pros": "[R]切寒冰/烈焰态(3.5s冷)：寒冰态全攻击25%减速+全卡CD-20%；烈焰态伤+35%/速+15%且切入引爆减速僵尸(45伤害)", 
		"cons": "寒冰态伤-15%；烈焰态产阳-30%", 
		"summary": "寒冰控场减冷 ↔ 烈焰融爆清场", 
		"stat_mods": {}, "xp_mult": 1.0, "starting_sun_bonus": 0, "starting_gold_bonus": 0, 
	}, 
	{
		"id": "tactician", "name": "战术大师大脑", "tag": "时域操盘", "icon_plant_id": "jalapeno", 
		"icon_path": "res://assets/ui/brains/brain_tactician.png", 
		"accent": Color(0.32, 0.92, 0.86, 1.0), 
		"recommended": ["snow_pea", "repeater", "sun_shroom"], 
		"pros": "手套双株互换+十字超频；集火破甲35%/斩杀爆破；缓时我方90%速；5格连携释放完美指挥", 
		"cons": "植物生命-12%（Lv.5全域指令解除）", 
		"summary": "双株换位 · 歼灭集火 · 时域压制", 
		"stat_mods": {"plant_hp_pct": -0.12}, "xp_mult": 1.0, "starting_sun_bonus": 0, "starting_gold_bonus": 0, 
		"glove_cd": 5.0, "focus_cd": 8.0, "focus_dmg_mult": 1.3, 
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
	var t: = get_trait(trait_id)
	var bans: Array = t.get("ban_tags", [])
	for bt in bans:
		if str(bt) in pd.tags:
			return false
	return true


static func allows_duplicate_pick(trait_id: String) -> bool:
	return bool(get_trait(trait_id).get("allow_duplicate_pick", false))


static func resolve_display_name(brain_id: String, hero_id: String = "", dr: Node = null) -> String:
	if brain_id != "":
		var bt: = get_trait(brain_id)
		if not bt.is_empty():
			return str(bt["name"])
	if dr != null and hero_id != "":
		var hr: Resource = dr.call("get_hero", hero_id) as Resource
		if hr != null:
			return str(hr.get("hero_name"))
	if hero_id != "":
		var bt2: = get_trait(hero_id)
		if not bt2.is_empty():
			return str(bt2["name"])
	return "经典园丁"
