extends RefCounted
class_name GameModeCatalog

## 四大核心模式定义目录（单一数据源，零 Autoload 静态引用）
## - plant_tower: 邻居种植物肉鸽（已实装主线）
## - endless_travel: 跨主题无尽旅行肉鸽（已实装，通关第 3 幕开启）
## - challenge: 每日词条与预设种子挑战（已实装）
## - i_zombie: 僵王种僵尸肉鸽（规划中，后续实装，类似一代「我是僵尸」）

const MODE_PLANT_TOWER := "plant_tower"
const MODE_ENDLESS_TRAVEL := "endless_travel"
const MODE_CHALLENGE := "challenge"
const MODE_I_ZOMBIE := "i_zombie"

const MODES: Array[Dictionary] = [
	{
		"id": MODE_PLANT_TOWER,
		"name": "植物爬塔",
		"short_tag": "邻居肉鸽",
		"status": "ready",
		"faction": "plant",
		"summary": "扮演邻居部署植物防线，3 幕 36 层爬塔构筑，收集饰品、专精与圣物击溃僵王军团。",
		"tooltip": "邻居种植物肉鸽 · 3 幕 36 层主线",
	},
	{
		"id": MODE_ENDLESS_TRAVEL,
		"name": "无尽旅行",
		"short_tag": "跨图轮回",
		"status": "unlockable",
		"faction": "plant",
		"summary": "保留既有阵容跨主题迁徙，在草坪、泳池、屋顶与极寒洞穴间迎战无尽强化波次。",
		"tooltip": "通关第 3 幕后开启无尽旅行",
	},
	{
		"id": MODE_CHALLENGE,
		"name": "挑战模式",
		"short_tag": "每日词条",
		"status": "ready",
		"faction": "plant",
		"summary": "每日轮换随机规则与预设高难种子，考验极限卡组运营并赢取专属成就印章。",
		"tooltip": "每日挑战与预设词条种子",
	},
	{
		"id": MODE_I_ZOMBIE,
		"name": "我是僵尸",
		"short_tag": "反向肉鸽",
		"status": "ready",
		"faction": "zombie",
		"summary": "化身僵王博士，消耗脑子能量投放僵尸突破随机植物防线；吞吃全部 5 颗脑子过关，结转余阳并折算僵王币。",
		"pillars": [
			"反向塔防：吃掉最左侧全部 5 颗大脑即通关，啃食向日葵即时爆阳",
			"精选机制卡：12 张职能迥异僵尸卡（撑杆/矿工/扶梯/气球/玩偶匣/舞王）",
			"单行拼接与倍速：25 个乐高块拼装 + 1×/2×/3× 倍速与全局安全态一键收菜",
		],
		"tooltip": "僵王种僵尸肉鸽 · Phase 1 可玩（5 关连战）",
	},
]


static func get_all_modes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m in MODES:
		out.append(m.duplicate(true))
	return out


static func get_mode(mode_id: String) -> Dictionary:
	for m in MODES:
		if str(m.get("id", "")) == mode_id:
			return m.duplicate(true)
	return {}
