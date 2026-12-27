extends RefCounted
class_name IZombieRogueCatalog



const HORN_BASE_CD: float = 18.0
const HORN_DURATION: float = 4.0
const HORN_SPEED_MULT: float = 1.35

const EXTRA_CARDS: Array[Dictionary] = [
	{
		"zombie_id": "flag", 
		"cost": 60, 
		"shop_price": 35, 
		"short_name": "摇旗", 
		"role": "先锋领跑", 
		"preview": "none", 
		"desc": "高移速先锋僵尸，适合快速抢吃孤立向日葵与空行脑子。", 
	}, 
	{
		"zombie_id": "newspaper", 
		"cost": 100, 
		"shop_price": 45, 
		"short_name": "读报", 
		"role": "碎报狂暴", 
		"preview": "none", 
		"desc": "报纸碎裂后大幅提速狂暴，适合强拆低血输出与向日葵。", 
	}, 
	{
		"zombie_id": "pogo", 
		"cost": 150, 
		"shop_price": 60, 
		"short_name": "跳跳", 
		"role": "连跃突围", 
		"preview": "vault", 
		"desc": "连续跳过常规植物与土豆雷，仅被高坚果/巨大坚果拦停。", 
	}, 
	{
		"zombie_id": "catapult", 
		"cost": 225, 
		"shop_price": 80, 
		"short_name": "投石", 
		"role": "远距拆后排", 
		"preview": "none", 
		"desc": "重型投石车远程砸击后排植物，可安全瓦解无防线产阳阵。", 
	}, 
	{
		"zombie_id": "zomboni", 
		"cost": 250, 
		"shop_price": 90, 
		"short_name": "冰车", 
		"role": "碾压铺冰", 
		"preview": "none", 
		"desc": "直接碾碎普通植物并留下加速冰道，注意避开地刺。", 
	}, 
	{
		"zombie_id": "gargantuar", 
		"cost": 300, 
		"shop_price": 110, 
		"short_name": "巨人", 
		"role": "终局重锤", 
		"preview": "none", 
		"desc": "超高血量一击砸扁前方植物，半血自动抛射小鬼突围。", 
	}, 
]

const V2_EXTRA_CARDS: Array[Dictionary] = [
	{
		"zombie_id": "dolphin_rider",
		"cost": 125,
		"shop_price": 65,
		"short_name": "海豚",
		"role": "水路突跃",
		"preview": "vault",
		"desc": "运河高速突击手，可跃过首株水路植物（仅限泳道）。",
	},
	{
		"zombie_id": "canal_harpooner",
		"cost": 150,
		"shop_price": 75,
		"short_name": "鱼叉手",
		"role": "水陆长叉",
		"preview": "none",
		"desc": "水陆两栖精锐，中远距鱼叉穿刺并拖拽防线植物。",
	},
	{
		"zombie_id": "pansidong_rappler",
		"cost": 140,
		"shop_price": 70,
		"short_name": "盘丝盗",
		"role": "空降荡索",
		"preview": "none",
		"desc": "高机动突袭单位，擅长切入陆地后排瓦解射手。",
	},
]

const DOCTRINES: Array[Dictionary] = [
	{
		"id": "swarm", 
		"name": "尸海增殖", 
		"accent": Color(0.56, 0.96, 0.48), 
		"desc": "小鬼/普僵/路障降费 10☀（下限15☀）；每投放第 3 只小鬼或普僵必额外双生 1 只。", 
	}, 
	{
		"id": "infiltrate", 
		"name": "奇兵绕后", 
		"accent": Color(0.42, 0.88, 1.0), 
		"desc": "矿工/撑杆/跳跳/气球移速 +25%，且入场获得 80 点临时护盾。", 
	}, 
	{
		"id": "armor", 
		"name": "重甲推进", 
		"accent": Color(1.0, 0.82, 0.34), 
		"desc": "每关每行首只投放僵尸获 150 点临时护盾；铁门/铁桶/扶梯/橄榄/冰车护甲 +25%。", 
	}, 
	{
		"id": "alchemy", 
		"name": "亡语炼金", 
		"accent": Color(0.76, 0.56, 1.0), 
		"desc": "每关药剂上限 +1、药剂冷却 -35%；每第 2 只阵亡的 ≥75☀ 付费僵尸原地腐蚀最近植物 18% 生命。", 
	}, 
]

const RELICS: Array[Dictionary] = [
	{
		"id": "sun_glutton", 
		"name": "贪阳獠牙", 
		"price": 45, 
		"desc": "每咬死 1 株向日葵或阳光菇，额外立即 +25☀。", 
	}, 
	{
		"id": "first_free", 
		"name": "先遣征召", 
		"price": 50, 
		"desc": "每关第 1 只基础费 ≤ 75☀ 的僵尸免费投放。", 
	}, 
	{
		"id": "bone_rage", 
		"name": "断臂狂化", 
		"price": 40, 
		"desc": "所有投放的僵尸移速固定 +15%。", 
	}, 
	{
		"id": "thick_skull", 
		"name": "加固铁帽", 
		"price": 55, 
		"desc": "重甲单位（铁桶/铁门/扶梯/橄榄/冰车）入场额外 +120 护甲。", 
	}, 
	{
		"id": "blast_powder", 
		"name": "爆裂引信", 
		"price": 60, 
		"desc": "每第 2 只投放的玩偶匣降费 40☀。", 
	}, 
	{
		"id": "brain_greed", 
		"name": "贪婪脑宴", 
		"price": 75, 
		"desc": "每吞食 1 颗脑子额外 +10 僵王币。", 
	}, 
	{
		"id": "discount_horn", 
		"name": "兵粮统筹", 
		"price": 65, 
		"desc": "全卡阳光费用 -10☀（下限 15☀）。", 
	}, 
	{
		"id": "iron_horn", 
		"name": "战鼓充能", 
		"price": 45, 
		"desc": "主动技「狂暴号角」冷却缩短 30%（18s → 12.6s）。", 
	}, 
	{"id": "grave_amp", "name": "墓碑增幅器", "price": 50, "desc": "空降墓碑冷却 24s → 15s，诱饵持续 6s → 9s。"}, 
	{"id": "shroud_recycle", "name": "回收裹尸布", "price": 65, "desc": "每关每阵亡 5 只付费僵尸，立即返还 +45☀。"}, 
	{"id": "alchemy_buckle", "name": "炼金腰带扣", "price": 70, "desc": "药剂腰带上限 3 → 4 格，吞脑赠瓶里程碑 8 → 6 颗。"}, 
	{"id": "frost_cleats", "name": "防寒钉鞋", "price": 55, "desc": "所有僵尸受减速幅度减半，冰冻时长 -40%。"}, 
	{"id": "miner_lamp", "name": "矿道油灯", "price": 50, "desc": "矿工/爆破矿工每咬死 1 株产阳植物额外 +15☀。"}, 
	{"id": "disco_spotlight", "name": "伴舞聚光灯", "price": 60, "desc": "舞王阳光费用 -35☀，召唤的伴舞僵尸移速 +20%。"}, 
	{"id": "para_chute", "name": "空降降落伞", "price": 55, "desc": "撑杆/跳跳/气球/跃垒铁门入场 2.5s 内免疫减速。"}, 
	{"id": "acid_catalyst", "name": "蚀骨余毒", "price": 60, "desc": "腐蚀酸雾伤害额外 +10% 最大生命；催化液自爆伤害 150 → 220。"}, 
]

const ARMORED_IDS: Array[String] = ["screendoor", "bucket", "ladder", "football", "zomboni", "catapult"]
const INFILTRATE_IDS: Array[String] = ["digger", "polevault", "pogo", "balloon", "pansidong_rappler", "dolphin_rider"]
const SWARM_DISCOUNT_IDS: Array[String] = ["imp", "basic", "cone"]


static func get_all_extra_cards() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c in EXTRA_CARDS:
		out.append(c)
	for c in V2_EXTRA_CARDS:
		out.append(c)
	return out


static func get_extra_card(zombie_id: String) -> Dictionary:
	for c in EXTRA_CARDS:
		if str(c.get("zombie_id", "")) == zombie_id:
			return c.duplicate(true)
	for c in V2_EXTRA_CARDS:
		if str(c.get("zombie_id", "")) == zombie_id:
			return c.duplicate(true)
	return {}


static func get_any_card(zombie_id: String) -> Dictionary:
	if zombie_id == "duck_tube":
		return IZombieStageThemeHelper.AQUATIC_FREE_CARD.duplicate(true)
	if IZombieLabCatalog.is_fusion_id(zombie_id): return IZombieLabCatalog.get_card_dict(zombie_id)
	var core: = IZombieCatalog.get_card(zombie_id)
	if not core.is_empty():
		return core
	return get_extra_card(zombie_id)


static func get_base_cost(zombie_id: String) -> int:
	if zombie_id == "duck_tube":
		return int(IZombieStageThemeHelper.AQUATIC_FREE_CARD["cost"])
	if IZombieLabCatalog.is_fusion_id(zombie_id): return int(IZombieLabCatalog.get_fusion(zombie_id)["cost"])
	for c in IZombieCatalog.CARDS:
		if str(c.get("zombie_id", "")) == zombie_id:
			return int(c.get("cost", 50))
	for c in EXTRA_CARDS:
		if str(c.get("zombie_id", "")) == zombie_id:
			return int(c.get("cost", 100))
	for c in V2_EXTRA_CARDS:
		if str(c.get("zombie_id", "")) == zombie_id:
			return int(c.get("cost", 125))
	return 50


static func get_doctrine(doc_id: String) -> Dictionary:
	for d in DOCTRINES:
		if str(d.get("id", "")) == doc_id:
			return d.duplicate(true)
	return {}


static func get_relic(relic_id: String) -> Dictionary:
	for rel in RELICS:
		if str(rel.get("id", "")) == relic_id:
			return rel.duplicate(true)
	return {}
