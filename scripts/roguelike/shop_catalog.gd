extends RefCounted
class_name ShopCatalog

## 波次奇遇词条与大脑进化芯片静态目录（从 ShopService 拆出以保持脚本体积精简）

const WAVE_MODS := [
	{"id": "calm", "name": "常规进攻", "desc": "标准波次，无额外词条", "count_mult": 1.0, "exp_mult": 1.0, "speed_mult": 1.0},
	{"id": "horde", "name": "双倍狂潮", "desc": "僵尸数量+35%，脑细胞+25%", "count_mult": 1.35, "exp_mult": 1.25, "speed_mult": 1.0},
	{"id": "energy_surge", "name": "能量涌动", "desc": "随机生成2格能量砖(伤+25%/速+20%)", "count_mult": 1.05, "exp_mult": 1.10, "speed_mult": 1.0},
	{"id": "treasure", "name": "黄金突袭", "desc": "额外出现金光精英，脑细胞+35%", "count_mult": 1.0, "exp_mult": 1.35, "speed_mult": 1.0},
	{"id": "grave_ambush", "name": "墓碑突袭", "desc": "右侧临时冒出2座墓碑，战后送1次刷新", "count_mult": 1.10, "exp_mult": 1.25, "speed_mult": 1.0},
	{"id": "rush", "name": "急速先锋", "desc": "僵尸移速+20%，脑细胞+30%", "count_mult": 1.0, "exp_mult": 1.30, "speed_mult": 1.20},
	{"id": "conveyor", "name": "传送带奇袭", "desc": "原版传送带免费推送高阶植物(0阳光)，脑细胞+40%", "count_mult": 1.15, "exp_mult": 1.40, "speed_mult": 1.05},
]

const LEVEL_UP_POOL := [
	{"stat": "damage_pct", "title": "强力肥料", "val": 0.10, "rarity": "common", "min_wave": 1, "min_level": 1},
	{"stat": "attack_speed_pct", "title": "速效营养液", "val": 0.10, "rarity": "common", "min_wave": 1, "min_level": 1},
	{"stat": "crit_chance", "title": "精准瞄准镜", "val": 0.08, "rarity": "common", "min_wave": 1, "min_level": 1},
	{"stat": "plant_hp_pct", "title": "坚固根系", "val": 0.14, "rarity": "common", "min_wave": 1, "min_level": 1},
	{"stat": "sun_efficiency", "title": "光合增幅", "val": 0.12, "rarity": "common", "min_wave": 1, "min_level": 1},
	{"stat": "harvesting", "title": "神经突触增生", "val": 10.0, "rarity": "common", "min_wave": 1, "min_level": 1},
	{"stat": "damage_pct", "title": "高效肥料", "val": 0.16, "rarity": "rare", "min_wave": 3, "min_level": 3},
	{"stat": "attack_speed_pct", "title": "涡轮连发", "val": 0.16, "rarity": "rare", "min_wave": 3, "min_level": 3},
	{"stat": "sun_efficiency", "title": "高压储能", "val": 0.20, "rarity": "rare", "min_wave": 3, "min_level": 3},
	{"stat": "harvesting", "title": "超级脑细胞", "val": 18.0, "rarity": "rare", "min_wave": 3, "min_level": 3},
	{"stat": "damage_pct", "title": "超级阳光炮", "val": 0.30, "rarity": "epic", "min_wave": 5, "min_level": 4},
	{"stat": "all", "title": "全能进化核心", "val": 0.10, "rarity": "epic", "min_wave": 5, "min_level": 4},
]
