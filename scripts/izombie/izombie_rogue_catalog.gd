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
]

const ARMORED_IDS: Array[String] = ["screendoor", "bucket", "ladder", "football", "zomboni", "catapult"]
const INFILTRATE_IDS: Array[String] = ["digger", "polevault", "pogo", "balloon"]
const SWARM_DISCOUNT_IDS: Array[String] = ["imp", "basic", "cone"]


static func get_extra_card(zombie_id: String) -> Dictionary:
	for c in EXTRA_CARDS:
		if str(c.get("zombie_id", "")) == zombie_id:
			return c.duplicate(true)
	return {}


static func get_any_card(zombie_id: String) -> Dictionary:
	if zombie_id == IZombieLabRuntime.FUSION_ID: return IZombieLabRuntime.get_card()
	var core: = IZombieCatalog.get_card(zombie_id)
	if not core.is_empty():
		return core
	return get_extra_card(zombie_id)


static func get_base_cost(zombie_id: String) -> int:
	if zombie_id == IZombieLabRuntime.FUSION_ID: return IZombieLabRuntime.FUSION_SUN
	for c in IZombieCatalog.CARDS:
		if str(c.get("zombie_id", "")) == zombie_id:
			return int(c.get("cost", 50))
	for c in EXTRA_CARDS:
		if str(c.get("zombie_id", "")) == zombie_id:
			return int(c.get("cost", 100))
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
