extends RefCounted
class_name ExtendedPlantTraitsHelper

## 10 株新增 PvZ1 植物的 3/4 阶特性展示文案（与运行时脚本保持一致，零 Autoload 静态引用）

const TIER_TRAITS: Dictionary = {
	"cabbage_pult": {
		3: {"title": "破甲高抛", "desc": "3阶：对护甲×1.25，屋顶/能量砖上再+15%伤"},
		4: {"title": "双叶连投", "desc": "4阶：30%概率追加投掷1枚卷心菜"},
	},
	"cactus": {
		3: {"title": "重刺贯通", "desc": "3阶：尖刺穿2敌(后续65%伤)，反伤×1.45"},
		4: {"title": "破甲金针", "desc": "4阶：对护甲×1.40，穿2敌65%伤"},
	},
	"doom_shroom": {
		3: {"title": "裂谷核爆", "desc": "3阶：范围×1.15，伤害×1.18"},
		4: {"title": "末日灾核", "desc": "4阶：范围×1.28，伤害×1.35"},
	},
	"gatling_pea": {
		3: {"title": "穿甲弹幕", "desc": "3阶：机枪豌豆穿透1敌(后续65%伤)"},
		4: {"title": "五连狂潮", "desc": "4阶：25%概率5连发，穿透后续75%伤"},
	},
	"hypno_shroom": {
		3: {"title": "深度魅惑", "desc": "3阶：魅惑体生命×1.4/攻55，免疫怪伤×1.35且晕2.8s"},
		4: {"title": "狂热催眠", "desc": "4阶：魅惑体生命×1.4/攻55，免疫怪伤×1.35且晕2.8s"},
	},
	"scaredy_shroom": {
		3: {"title": "胆气渐壮", "desc": "3阶：缩头警戒半径由160px缩至110px"},
		4: {"title": "临危不惧", "desc": "4阶：警戒半径110px，25%概率双发孢子"},
	},
	"spikerock": {
		3: {"title": "锯齿钢岩", "desc": "3阶：减速25%(1.5s)，对护甲×1.35"},
		4: {"title": "碎岩重刺", "desc": "4阶：减速35%(2.0s)，对护甲×1.65"},
	},
	"split_pea": {
		3: {"title": "三联背射", "desc": "3阶：后方豌豆升级为3连发"},
		4: {"title": "双向压制", "desc": "4阶：后方3连发，前方25%概率双发"},
	},
	"tangle_kelp": {
		3: {"title": "深渊回流", "desc": "3阶：拖杀后返还15☀"},
		4: {"title": "急流回涌", "desc": "4阶：拖杀返15☀且冷却缩短"},
	},
	"twin_sunflower": {
		3: {"title": "双生辉光", "desc": "3阶：每次产阳45%额外+1颗"},
		4: {"title": "双阳盛放", "desc": "4阶：每次产阳80%额外+1颗"},
	},
}


static func get_tier_trait(plant_id: String, tier: int) -> Dictionary:
	if not TIER_TRAITS.has(plant_id):
		return {}
	var t: int = clampi(tier, 1, 4)
	var entry: Dictionary = TIER_TRAITS[plant_id] as Dictionary
	if entry.has(t):
		return entry[t] as Dictionary
	if t >= 3 and entry.has(3):
		return entry[3] as Dictionary
	return {}
