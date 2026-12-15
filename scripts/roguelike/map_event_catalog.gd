extends RefCounted
class_name MapEventCatalog

## 地图奇遇、花园休整与秘藏宝箱事件配置目录（静态只读数据，供 MapEventService 读取）

const EVENTS: Array[Dictionary] = [
	{
		"id": "dave_pod",
		"title": "疯狂戴夫的神秘培养舱",
		"teaser": "舱内闪烁着超频光合能量，可尝试催熟现有植物或安全萃取脑细胞。",
		"desc": "戴夫把一台嗡嗡作响的实验培养舱留在了草坪边缘：你可以冒险将一株植物直接进化升星，或稳妥地提取其中的脑细胞能量。",
		"icon_path": "res://assets/ui/icon_upgrade.png",
		"choices": [
			{"label": "付费超频催熟（💰40G）", "effect_desc": "花费 40 金币，随机 1 张未满阶植物直接升 1 阶（全满则全队伤害 +18%）", "risk_tag": "金币进阶", "effect_type": "upgrade_card_cost_sun", "gold_cost": 40},
			{"label": "提取培养液金币（+45G）", "effect_desc": "稳妥回收培养舱稀有浓缩金液，立即获得 +45 金币", "risk_tag": "零风险", "effect_type": "add_gold", "amount": 45},
			{"label": "拆解储能罐", "effect_desc": "将能量罐转化为阳光储备，永久开局阳光 +40", "risk_tag": "零风险", "effect_type": "add_sun_bonus", "amount": 40},
		],
	},
	{
		"id": "abandoned_lab",
		"title": "废弃植物研究所",
		"teaser": "废墟中遗留了未知战术饰品、金币样本与完整基因样本。",
		"desc": "坍塌的温室实验室里还亮着备用电源，你可以付费开启封存饰品柜，或直接解析基因样本。",
		"icon_path": "res://assets/ui/icon_shop.png",
		"choices": [
			{"label": "解锁战备饰品柜（💰45G）", "effect_desc": "花费 45 金币，获得 1 件尚未拥有的强力饰品 + 30 脑细胞", "risk_tag": "装备强化", "effect_type": "paid_random_item", "gold_cost": 45, "cells": 30},
			{"label": "解析僵尸基因", "effect_desc": "免费获得 +120 脑细胞与 +20 金币", "risk_tag": "经验成长", "effect_type": "cells_and_gold", "cells": 120, "gold": 20},
		],
	},
	{
		"id": "star_sunfield",
		"title": "星辉向日葵花田",
		"teaser": "一片沐浴在奇异微光中的花田，可大幅强化阳光经济或植物根系。",
		"desc": "即使在浓云之下，这片向日葵依然散发着金色光晕。选择吸收它们的光合祝福还是坚韧根系力量？",
		"icon_path": "res://assets/effects/sun/frame_00.png",
		"choices": [
			{"label": "沐浴光合星辉", "effect_desc": "永久开局阳光 +45，且全队阳光效率 +10%", "risk_tag": "经济起飞", "effect_type": "sun_economy", "sun": 45, "eff": 0.10},
			{"label": "汲取坚韧根系", "effect_desc": "全队植物生命 +18%、植物伤害 +10%", "risk_tag": "攻防兼备", "effect_type": "stat_bundle", "stats": {"plant_hp_pct": 0.18, "damage_pct": 0.10}},
		],
	},
	{
		"id": "fungal_cellar",
		"title": "地下真菌秘窖",
		"teaser": "潮湿的地窖中生长着低温菌丝，可招募夜战菇类或提炼暴击毒素。",
		"desc": "推开隐蔽的木板门，里面满是散发幽蓝微光的蘑菇群落。它们天生适合对抗黑暗与冰霜尸潮。",
		"icon_path": "res://assets/plants/ice_shroom/frame_00.png",
		"choices": [
			{"label": "招募夜战菇类", "effect_desc": "将【小喷菇】与【寒冰菇】加入植物库（同卡转为经验进阶）", "risk_tag": "扩充阵容", "effect_type": "grant_cards", "cards": ["puff_shroom", "ice_shroom"]},
			{"label": "提炼孢子毒素", "effect_desc": "全队暴击率 +12%、攻击速度 +12%", "risk_tag": "爆发输出", "effect_type": "stat_bundle", "stats": {"crit_chance": 0.12, "attack_speed_pct": 0.12}},
		],
	},
	{
		"id": "ancient_grave",
		"title": "古老墓碑碑文",
		"teaser": "碑文记载着高风险战法，强行研读可换取巨额脑细胞与攻击力。",
		"desc": "一块刻满未知符号的黑石墓碑矗立在路边。强行破译禁术会消耗部分植物根基，但收益极为惊人。",
		"icon_path": "res://assets/ui/grave.png",
		"choices": [
			{"label": "强行破译禁术（风险）", "effect_desc": "立即获得 +120 脑细胞与 +65 金币（植物生命 -10%）", "risk_tag": "高风险高金", "effect_type": "grave_gamble"},
			{"label": "稳妥拓印碑文", "effect_desc": "无任何负面代价，获得 +40 金币与 +55 脑细胞经验", "risk_tag": "稳妥", "effect_type": "cells_and_gold", "cells": 55, "gold": 40},
		],
	},
	{
		"id": "lost_cart",
		"title": "迷路的戴夫推车",
		"teaser": "推车里塞着植物幼苗、备用卡槽支架和一箱闪亮的金币。",
		"desc": "路边停着一辆无人看管的绿色手推车，车兜里混放着生机勃勃的幼苗、可拆卸的种子槽支架与钱币。",
		"icon_path": "res://assets/ui/icon_gift.png",
		"choices": [
			{"label": "带走幼苗与笔记本", "effect_desc": "随机获得 1 张实用植物卡（同卡加经验进阶）+ 65 脑细胞经验", "risk_tag": "卡牌成长", "effect_type": "card_plus_cells"},
			{"label": "拆装手推车卡槽（+1卡槽）", "effect_desc": "永久出战卡槽上限 +1（最高 12 格；已满则改为 +45 金币）", "risk_tag": "卡槽扩容", "effect_type": "add_card_slots", "amount": 1},
			{"label": "拿走沉甸甸的钱箱", "effect_desc": "立即获得 +55 金币，用于商店高阶采购", "risk_tag": "财富补给", "effect_type": "add_gold", "amount": 55},
		],
	},
	{
		"id": "gold_gambler",
		"title": "草坪神秘黑市商",
		"teaser": "披着斗篷的神秘商贩正在兜售 2 阶植物苗与高息契约。",
		"desc": "一名戴着平底锅的神秘商贩悄然现身，他只认亮闪闪的金币。",
		"icon_path": "res://assets/ui/icon_shop.png",
		"choices": [
			{"label": "抢购 2 阶主力幼苗（💰50G）", "effect_desc": "花费 50 金币，随机获得 1 张 2 阶实用植物（同卡可直接 +2 经验！）", "risk_tag": "黑市直购", "effect_type": "buy_tier2_card", "gold_cost": 50},
			{"label": "签下血色赏金契约", "effect_desc": "牺牲 10% 植物生命上限，立刻换取 +80 金币", "risk_tag": "以血换金", "effect_type": "blood_for_gold"},
			{"label": "领取试吃金币袋", "effect_desc": "零风险免费领取 +35 金币", "risk_tag": "稳赚", "effect_type": "add_gold", "amount": 35},
		],
	},
	{
		"id": "seed_slot_workshop",
		"title": "戴夫的卡槽扩建工坊",
		"teaser": "工坊的种子槽模具正冒着热气，可永久扩展战斗卡槽上限（最高12格）！",
		"desc": "疯狂戴夫把旧木板和弹簧改造成了卡槽扩容工作台：扩充出战卡槽能让你在后期同时携带有针对性的全能阵容！",
		"icon_path": "res://assets/ui/seed_bank.png",
		"choices": [
			{"label": "扩建 1 格出战卡槽（💰35G）", "effect_desc": "花费 35 金币，出战卡槽上限 +1（最高 12 格；满槽则全队伤害 +15%）", "risk_tag": "卡槽扩容", "effect_type": "add_card_slots", "amount": 1, "gold_cost": 35},
			{"label": "改装双联卡槽（风险）", "effect_desc": "出战卡槽上限 +2（最高 12 格；满槽则 +60G），但植物生命 -10%", "risk_tag": "高收益扩容", "effect_type": "add_card_slots_risk", "amount": 2, "hp_penalty": -0.10},
			{"label": "拿走备用工具箱（+40G）", "effect_desc": "稳妥收下维修工具与金币，立即获得 +40 金币", "risk_tag": "零风险", "effect_type": "add_gold", "amount": 40},
		],
	},
	{
		"id": "star_greenhouse",
		"title": "群星温室秘境",
		"teaser": "温室中培育着大喷菇、杨桃与火炬树桩等稀有植株，可招募新援或锻造重装。",
		"desc": "推开覆满星尘的玻璃花房门，温热湿润的空气中浮着孢子与火光。挑选最契合你防线的增援吧！",
		"icon_path": "res://assets/plants/starfruit/frame_00.png",
		"choices": [
			{"label": "招募星焰火力组", "effect_desc": "获得【杨桃】与【火炬树桩】（同卡转为经验进阶）", "risk_tag": "扩充输出", "effect_type": "grant_cards", "cards": ["starfruit", "torchwood"]},
			{"label": "招募夜堡重装组", "effect_desc": "获得【大喷菇】与【高坚果】（同卡转为经验进阶）", "risk_tag": "攻守兼备", "effect_type": "grant_cards", "cards": ["fume_shroom", "tall_nut"]},
			{"label": "带走温室地雷匣（+35G）", "effect_desc": "获得【土豆地雷】与 +35 金币", "risk_tag": "性价比", "effect_type": "grant_cards_and_gold", "cards": ["potato_mine"], "gold": 35},
		],
	},
]


static func get_rest_event(run_data: Node = null) -> Dictionary:
	var cur_hp := int(run_data.get("run_lives")) if run_data else 5
	var max_hp := 5
	var dmg_rows: Array = run_data.get("damaged_mower_rows") if run_data and run_data.get("damaged_mower_rows") is Array else []
	var ok_mowers := 5 - dmg_rows.size()
	return {
		"id": "garden_rest",
		"title": "花园休整营地",
		"teaser": "难得的宁静后院，无僵尸滋扰。",
		"desc": "阳光温柔地洒在草坪上（大脑生命 ♥ %d/%d · 完好推车 %d/5）。选择修复防线与推车、为大脑充能，还是特训现有植物？" % [cur_hp, max_hp, ok_mowers],
		"icon_path": "res://assets/ui/icon_brain.png",
		"choices": [
			{"label": "修复防线 · 恢复生命与小推车", "effect_desc": "恢复 +2 点大脑生命并修满全部受损小推车（当前 ♥ %d/%d · 推车 %d/5；全满则改为 +45 金币与永久开局阳光 +30）" % [cur_hp, max_hp, ok_mowers], "risk_tag": "续航保命", "effect_type": "heal_lives", "amount": 2},
			{"label": "深度冥想充能", "effect_desc": "立即获得 +140 脑细胞经验（快速触发大脑升级 4 选 1）", "risk_tag": "经验成长", "effect_type": "add_cells", "amount": 140},
			{"label": "园丁进阶特训", "effect_desc": "随机 1 张未满阶植物直接升 1 阶（全满则伤害 +20%）", "risk_tag": "战力飞跃", "effect_type": "upgrade_card_cost_sun", "sun_delta": 0},
		],
	}


static func get_treasure_event() -> Dictionary:
	return {
		"id": "garden_treasure",
		"title": "后院秘藏宝箱",
		"teaser": "开启宝箱可免费获取巨额金币、稀有饰品或脑细胞结晶。",
		"desc": "藤蔓掩映下的铁皮宝箱正闪烁着金色微光，这是零消耗的中期财富与战力跃升补给点！",
		"icon_path": "res://assets/ui/icon_gift.png",
		"choices": [
			{"label": "洗劫戴夫金库（+75G）", "effect_desc": "立即获得 +75 金币，横扫下一座商店或黑市！", "risk_tag": "巨额财富", "effect_type": "add_gold", "amount": 75},
			{"label": "开启稀有饰品匣（+饰品 +25G）", "effect_desc": "免费获得 1 件尚未拥有的强力饰品并附赠 +25 金币", "risk_tag": "核心遗物", "effect_type": "item_plus_gold", "gold": 25},
			{"label": "吸收浓缩脑细胞结晶", "effect_desc": "立刻获得 +155 脑细胞经验，冲击更高等级芯片", "risk_tag": "经验跃升", "effect_type": "add_cells", "amount": 155},
		],
	}
