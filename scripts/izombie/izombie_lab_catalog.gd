extends RefCounted
class_name IZombieLabCatalog

## 「我是僵尸」V2-A 实验室实验与融合配方静态目录（零 Autoload 静态引用）

const EXP_INJECTION: String = "injection"
const EXP_CULTURE: String = "culture"
const EXP_ADVANCE_LINE: String = "advance_line"
const EXP_BERSERK: String = "berserk_serum"

const FUSE_VAULT_SHIELD: String = "iz_vault_shield"
const FUSE_BUCKET_CATAPULT: String = "iz_bucket_catapult"
const FUSE_DIGGER_JACK: String = "iz_digger_jack"

const EXPERIMENTS: Array[Dictionary] = [
	{
		"id": EXP_INJECTION,
		"name": "先手注射",
		"cost": 125,
		"gain": "下关开局 +35☀；首只付费僵尸 4s 移速 +25%",
		"drawback": "下关药剂最多使用 1 瓶",
		"sun_delta": 35,
	},
	{
		"id": EXP_CULTURE,
		"name": "分离培养",
		"cost": 90,
		"gain": "战前从本关药剂货架自选 1 瓶进腰带",
		"drawback": "下关吞食首颗脑的僵王币奖励 -20",
		"sun_delta": 0,
	},
	{
		"id": EXP_ADVANCE_LINE,
		"name": "前推防线",
		"cost": 110,
		"gain": "下关白色投放线左移 1 格（第 5 列起可投）",
		"drawback": "下关暂停流派被动 1 关",
		"sun_delta": 0,
	},
	{
		"id": EXP_BERSERK,
		"name": "死士血清",
		"cost": 140,
		"gain": "下关所有投放僵尸血量与护甲 +22%",
		"drawback": "下关开局底薪 -35☀",
		"sun_delta": -35,
	},
]

const FUSIONS: Array[Dictionary] = [
	{
		"zombie_id": FUSE_VAULT_SHIELD,
		"name": "跃垒铁门",
		"short_name": "跃垒铁门",
		"materials": ["polevault", "screendoor"],
		"template": "polevault",
		"coin_cost": 180,
		"cost": 135,
		"role": "翻越护甲",
		"preview": "vault",
		"desc": "跳过普通植物，落地获得 180 金属护甲，可被磁力菇吸走。",
	},
	{
		"zombie_id": FUSE_BUCKET_CATAPULT,
		"name": "抱桶投掷手",
		"short_name": "抱桶投石",
		"materials": ["bucket", "catapult"],
		"template": "catapult",
		"coin_cost": 220,
		"cost": 235,
		"role": "重甲远拆",
		"preview": "none",
		"desc": "进场自带 180 金属护甲（可被磁力菇吸走），投掷间隔 +25%，稳定远程拆后排。",
	},
	{
		"zombie_id": FUSE_DIGGER_JACK,
		"name": "地裂玩偶矿工",
		"short_name": "爆破矿工",
		"materials": ["digger", "jackinthebox"],
		"template": "digger",
		"coin_cost": 210,
		"cost": 225,
		"role": "破土爆破",
		"preview": "digger",
		"desc": "掘地至第 1 列破土瞬间引爆 2×2 范围（900 伤），随后继续向右清场，不吞脑。",
	},
]


static func get_experiment(exp_id: String) -> Dictionary:
	for entry: Dictionary in EXPERIMENTS:
		if str(entry.get("id", "")) == exp_id:
			return entry.duplicate(true)
	return {}


static func get_fusion(fid: String) -> Dictionary:
	for entry: Dictionary in FUSIONS:
		if str(entry.get("zombie_id", "")) == fid:
			return entry.duplicate(true)
	return {}


static func is_fusion_id(zid: String) -> bool:
	for entry: Dictionary in FUSIONS:
		if str(entry.get("zombie_id", "")) == zid:
			return true
	return false


static func get_card_dict(fid: String) -> Dictionary:
	var f: Dictionary = get_fusion(fid)
	if f.is_empty():
		return {}
	return {
		"zombie_id": str(f["zombie_id"]),
		"short_name": str(f["short_name"]),
		"cost": int(f["cost"]),
		"role": str(f["role"]),
		"preview": str(f["preview"]),
		"desc": str(f["desc"]),
	}


static func get_template_id(zid: String) -> String:
	var f: Dictionary = get_fusion(zid)
	return str(f["template"]) if not f.is_empty() else zid
