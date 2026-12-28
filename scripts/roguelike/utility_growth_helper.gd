extends RefCounted
class_name UtilityGrowthHelper

## 功能与承载植物轻量化升阶表及 2–4 阶全图通用特性（零 Autoload 静态引用）

const UTILITY_PLANT_IDS: Array[String] = [
	"lily_pad", "flower_pot", "plantern", "umbrella_leaf", "blover", "magnet_shroom",
]
const UTILITY_EXP_TO_NEXT: Dictionary = {1: 1, 2: 2, 3: 3}
const STD_EXP_TO_NEXT: Dictionary = {1: 1, 2: 3, 3: 4}
const UTILITY_POD_COSTS: Dictionary = {1: 25, 2: 45, 3: 70}
const STD_POD_COSTS: Dictionary = {1: 35, 2: 60, 3: 95}

const UTILITY_TIER_TRAITS: Dictionary = {
	"lily_pad": {
		2: {"title": "露莲疾风", "desc": "2阶：全图上方植物攻速+10%，水膜护盾升至80"},
		3: {"title": "生机托莲", "desc": "3阶：全图上方攻速+18%、每2s回血4%，护盾升至100"},
		4: {"title": "碧波圣莲", "desc": "4阶：150点可再生护盾(脱战8s缓回)，种植返+10☀"},
	},
	"flower_pot": {
		2: {"title": "高台沃土", "desc": "2阶：全图上方伤害+10%(屋顶/险砖+18%)，套底净化负面生态"},
		3: {"title": "沃土滋养", "desc": "3阶：全图上方直伤/爆破伤+16%(屋顶+22%)"},
		4: {"title": "聚财盆栽", "desc": "4阶：种植/套底返15☀，上方植物暴击伤害+20%"},
	},
	"plantern": {
		2: {"title": "聚光增幅", "desc": "2阶：3×3内友方暴击+8%、攻速+8%(同类不叠加)"},
		3: {"title": "灼目强光", "desc": "3阶：照明圈破雾320px，圈内僵尸全图易伤+15%"},
		4: {"title": "耀光圣灯", "desc": "4阶：每15s产25☀并触发3×3耀光闪(晕怪0.8s+净化友方)"},
	},
	"umbrella_leaf": {
		2: {"title": "甘露护伞", "desc": "2阶：3×3友方被啃减伤升至18%，每3s回复2%生命(不叠加)"},
		3: {"title": "弹叶反击", "desc": "3阶：3×3友方攻速+8%；挡雹/弹反向160px弹射80伤叶刃"},
		4: {"title": "巨伞穹顶", "desc": "4阶：庇护扩至3×5，触发格挡/弹反返+10☀(1.5s冷却)"},
	},
	"blover": {
		2: {"title": "疾风号角", "desc": "2阶：6s顺风期额外赋予全队攻速+12%"},
		3: {"title": "飓风强推", "desc": "3阶：击退+40%，附带2.0s 35%减速"},
		4: {"title": "瑞风赐福", "desc": "4阶：顺风期全队暴击+12%，释放时其余冷却卡槽缩冷2s"},
	},
	"grave_buster": {
		2: {"title": "青苔石像", "desc": "2阶：空地石像十字+10%伤/+6%速"},
		3: {"title": "能源碑阵", "desc": "3阶：石像3×3+12%伤/+10%速，吞碑转能量砖(限2/战)"},
		4: {"title": "丰碑赐福", "desc": "4阶：吞碑返还升至40☀"},
	},
	"gold_magnet": {
		2: {"title": "磁流加速", "desc": "2阶：0.55s自动吸附并额外+15%"},
		3: {"title": "聚财磁环", "desc": "3阶：额外收集收益提升至+20%"},
		4: {"title": "黄金漩涡", "desc": "4阶：额外收集收益提升至+25%"},
	},
	"coffee_bean": {
		2: {"title": "醇香唤醒", "desc": "2阶：目标攻速+35%/伤+15%(蘑菇14s)"},
		3: {"title": "浓香扩散", "desc": "3阶：波及十字邻格享55%效果"},
		4: {"title": "极品特浓", "desc": "4阶：波及3×3全邻格享75%效果"},
	},
}


static func is_utility_plant(plant_id: String) -> bool:
	return plant_id in UTILITY_PLANT_IDS


static func get_exp_to_next(tier: int, plant_id: String = "") -> int:
	var t: int = clampi(tier, 1, 4)
	var tbl: Dictionary = UTILITY_EXP_TO_NEXT if is_utility_plant(plant_id) else STD_EXP_TO_NEXT
	return int(tbl.get(t, 0))


static func get_pod_upgrade_cost(tier: int, plant_id: String = "") -> int:
	if tier >= 4:
		return 40
	var t: int = maxi(1, tier)
	var tbl: Dictionary = UTILITY_POD_COSTS if is_utility_plant(plant_id) else STD_POD_COSTS
	return int(tbl.get(t, 40))


static func get_tier_trait(plant_id: String, tier: int) -> Dictionary:
	if not UTILITY_TIER_TRAITS.has(plant_id):
		return {}
	var t: int = clampi(tier, 1, 4)
	var entry: Dictionary = UTILITY_TIER_TRAITS[plant_id] as Dictionary
	if entry.has(t):
		return entry[t] as Dictionary
	if t >= 3 and entry.has(3):
		return entry[3] as Dictionary
	return {}


static func get_preview_trait(plant_id: String, cur_tier: int) -> Dictionary:
	if cur_tier <= 2 and UTILITY_TIER_TRAITS.has(plant_id):
		var entry: Dictionary = UTILITY_TIER_TRAITS[plant_id] as Dictionary
		if entry.has(2):
			return entry[2] as Dictionary
	return PlantGrowthService.get_tier_trait(plant_id, maxi(3, cur_tier))
