extends RefCounted
class_name IZombieCatalog

## 「我是僵尸」Phase 1 精选 12 张核心机制卡静态目录（严守 ZombieData .tres 只读，零 Autoload 引用）

const CARDS: Array[Dictionary] = [
	{
		"zombie_id": "imp",
		"cost": 25,
		"short_name": "小鬼",
		"role": "骗雷/收阳",
		"preview": "none",
		"key": "1",
		"keycode": KEY_1,
		"desc": "最廉价炮灰：适合触发土豆雷、骗窝瓜，或补刀收割残血向日葵与空行脑子。",
	},
	{
		"zombie_id": "basic",
		"cost": 50,
		"short_name": "普僵",
		"role": "炮灰/破消化",
		"preview": "none",
		"key": "2",
		"keycode": KEY_2,
		"desc": "标准步兵：性价比均衡，适合垫刀大嘴花或填补防线空缺。",
	},
	{
		"zombie_id": "cone",
		"cost": 75,
		"short_name": "路障",
		"role": "性价比承伤",
		"preview": "none",
		"key": "3",
		"keycode": KEY_3,
		"desc": "经济型前排：能顶住单株豌豆或小喷菇并推进啃咬。",
	},
	{
		"zombie_id": "polevault",
		"cost": 75,
		"short_name": "撑杆",
		"role": "越雷/跃前排",
		"preview": "vault",
		"key": "4",
		"keycode": KEY_4,
		"desc": "高速撑杆：可直接跳过首株植物（含土豆雷/坚果），但会被高坚果拦下。",
	},
	{
		"zombie_id": "screendoor",
		"cost": 100,
		"short_name": "铁门",
		"role": "抗直射盾兵",
		"preview": "none",
		"key": "5",
		"keycode": KEY_5,
		"desc": "正面减伤盾：克制豌豆/双发/寒冰直射，但怕穿透（大喷/忧郁）与投掷及磁力菇。",
	},
	{
		"zombie_id": "bucket",
		"cost": 125,
		"short_name": "铁桶",
		"role": "主力重甲",
		"preview": "none",
		"key": "6",
		"keycode": KEY_6,
		"desc": "高性价比重甲突破手；注意避开磁力菇（我是僵尸下会全额吸甲）。",
	},
	{
		"zombie_id": "digger",
		"cost": 125,
		"short_name": "矿工",
		"role": "掘地绕后切阳",
		"preview": "digger",
		"key": "7",
		"keycode": KEY_7,
		"desc": "地下潜行至第 1 列破土并向右清场拆向日葵；自身不吞脑，出右屏即消失。",
	},
	{
		"zombie_id": "ladder",
		"cost": 150,
		"short_name": "扶梯",
		"role": "搭梯废坚果",
		"preview": "ladder",
		"key": "8",
		"keycode": KEY_8,
		"desc": "遇到坚果/高坚果自动搭梯，令后续僵尸直接翻越防线。",
	},
	{
		"zombie_id": "football",
		"cost": 175,
		"short_name": "橄榄",
		"role": "高速重甲冲锋",
		"preview": "none",
		"key": "9",
		"keycode": KEY_9,
		"desc": "高速厚甲强冲：能在火力成型前抢破防线或压制单株威胁。",
	},
	{
		"zombie_id": "balloon",
		"cost": 175,
		"short_name": "气球",
		"role": "空中直通偷脑",
		"preview": "balloon",
		"key": "0",
		"keycode": KEY_0,
		"desc": "无视地面植物飞越偷脑；注意避开杨桃、香蒲、寒冰射手与火球等防空火力。",
	},
	{
		"zombie_id": "jackinthebox",
		"cost": 200,
		"short_name": "玩偶匣",
		"role": "3×3定向爆破",
		"preview": "jack_3x3",
		"key": "-",
		"keycode": KEY_MINUS,
		"desc": "确定性引爆：触植 1.2s / 残血 <=40% / 点击手爆，3×3 范围 1800+ 伤害秒杀坚果与密集阵。",
	},
	{
		"zombie_id": "dancing",
		"cost": 250,
		"short_name": "舞王",
		"role": "十字召唤一打三",
		"preview": "dancing_cross",
		"key": "=",
		"keycode": KEY_EQUAL,
		"desc": "十字格召唤伴舞僵尸，同时施压上中下三路薄弱防线与后排向日葵。",
	},
]


static func get_all_cards() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c in CARDS:
		out.append(c.duplicate(true))
	return out


static func get_card(zombie_id: String) -> Dictionary:
	for c in CARDS:
		if str(c.get("zombie_id", "")) == zombie_id:
			return c.duplicate(true)
	return {}


static func get_cost(zombie_id: String) -> int:
	for c in CARDS:
		if str(c.get("zombie_id", "")) == zombie_id:
			return int(c.get("cost", 50))
	return 50


static func get_min_cost(card_ids: Array[String]) -> int:
	if card_ids.is_empty():
		return 25
	var best := 999999
	for zid in card_ids:
		best = mini(best, get_cost(zid))
	return 25 if best == 999999 else best


static func get_default_hand() -> Array[String]:
	var out: Array[String] = []
	for c in CARDS:
		out.append(str(c.get("zombie_id", "")))
	return out
