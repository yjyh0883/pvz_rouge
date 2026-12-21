extends RefCounted
class_name IZombiePotionCatalog

const RAGE: String = "rage_serum"
const GEL: String = "bone_gel"
const ACID: String = "acid_mist"
const CLOAK: String = "mist_cloak"
const ELIXIR: String = "brain_elixir"
const CATALYST: String = "catalyst_vial"
const IDS: Array[String] = [RAGE, GEL, ACID, CLOAK, ELIXIR, CATALYST]
const OFFERS: Dictionary = {
	RAGE: {"id": RAGE, "name": "狂热肾上腺", "short": "肾上腺", "price": 40, "color": Color("ffad77"), 
		"desc": "最多 3 只地面僵尸移速 +40%、攻速 +50%，持续 5 秒。随后移速 -20%，持续 2 秒。"}, 
	GEL: {"id": GEL, "name": "防腐骨胶", "short": "骨胶", "price": 45, "color": Color("91e7d7"), 
		"desc": "单体获得 220 非金属护盾，清除减速和冰冻。护盾取高值，免疫磁力菇。"}, 
	ACID: {"id": ACID, "name": "腐蚀酸雾", "short": "酸雾", "price": 55, "color": Color("b6e77e"), 
		"desc": "三个相邻格内的植物失去 25% 最大生命，坚果、高坚果和南瓜失去 40%，最低保留 1 HP。Tab 切换方向。"}, 
	CLOAK: {"id": CLOAK, "name": "隐雾潜行瓶", "short": "隐雾", "price": 50, "color": Color("cec2ff"), 
		"desc": "单体隐身 3.5 秒，气球减半。躲避射手索敌，开始啃咬时显形。仍受陷阱与范围伤害。"}, 
	ELIXIR: {"id": ELIXIR, "name": "回春脑液", "short": "脑液", "price": 35, "color": Color("ffa8cc"), 
		"desc": "恢复主体 45% 最大生命。下次咬死一株产阳植物额外获得 25 阳光。"}, 
	CATALYST: {"id": CATALYST, "name": "过载催化液", "short": "催化液", "price": 65, "color": Color("ffd773"), 
		"desc": "移速 +30%，持续 6 秒。期间每秒流失 6% 最大生命，最低 1 HP。期间死亡或吞脑时，对原地及上下各一格的植物造成 150 伤害。"}, 
}


static func get_offer(id: String) -> Dictionary:
	return (OFFERS.get(id, {}) as Dictionary).duplicate()


static func roll_offers(stage: int, seed_value: int) -> Array[Dictionary]:
	var rng: = RandomNumberGenerator.new()
	rng.seed = seed_value ^ stage
	var available: Array[String] = IDS.duplicate()
	if stage < 4:
		available.erase(CATALYST)
	var result: Array[Dictionary] = []
	for _slot: int in range(2):
		var index: int = rng.randi_range(0, available.size() - 1)
		result.append(get_offer(available[index]))
		available.remove_at(index)
	return result
