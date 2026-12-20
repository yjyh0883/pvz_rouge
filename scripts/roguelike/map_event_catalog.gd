extends RefCounted
class_name MapEventCatalog

## 地图奇遇、花园休整与秘藏宝箱事件配置目录（静态只读数据，供 MapEventService 读取）

const EVENTS: Array[Dictionary] = [
	{
		"id": "dave_pod",
		"title": "疯狂戴夫的培养舱",
		"teaser": "可付费催熟植物升星，或获取金币/初阳",
		"desc": "选择强化植物、回收金币或补充初阳。",
		"icon_path": "res://assets/ui/icon_upgrade.png",
		"choices": [
			{"label": "付费超频催熟（35/60/95G）", "effect_desc": "按当前阶数付费（1→2:35G / 2→3:60G / 3→4:95G）指定 1 张未满阶植物 +1 阶（全满 40G 转伤+18%）", "risk_tag": "金币进阶", "effect_type": "upgrade_plant_tier_pick", "gold_cost": 0, "tiered_cost": true},
			{"label": "提取培养液（+45G）", "effect_desc": "获得 +45 金币", "risk_tag": "零风险", "effect_type": "add_gold", "amount": 45},
			{"label": "拆解储能罐", "effect_desc": "永久开局阳光 +40", "risk_tag": "零风险", "effect_type": "add_sun_bonus", "amount": 40},
		],
	},
	{
		"id": "abandoned_lab",
		"title": "废弃植物研究所",
		"teaser": "解锁饰品或获取脑细胞与金币",
		"desc": "选择付费开饰品柜，或直接解析基因样本。",
		"icon_path": "res://assets/ui/icon_shop.png",
		"choices": [
			{"label": "解锁饰品柜（45G）", "effect_desc": "花 45G 获得 1 件未拥有饰品 + 30 脑细胞", "risk_tag": "装备强化", "effect_type": "paid_random_item", "gold_cost": 45, "cells": 30},
			{"label": "解析僵尸基因", "effect_desc": "获得 +120 脑细胞 + 20 金币", "risk_tag": "经验成长", "effect_type": "cells_and_gold", "cells": 120, "gold": 20},
		],
	},
	{
		"id": "star_sunfield",
		"title": "星辉向日葵花田",
		"teaser": "强化阳光经济或植物生命与伤害",
		"desc": "选择强化阳光经济或植物攻防。",
		"icon_path": "res://assets/effects/sun/frame_00.png",
		"choices": [
			{"label": "沐浴光合星辉", "effect_desc": "永久开局阳光 +35，全队产阳 +12%", "risk_tag": "经济起飞", "effect_type": "sun_economy", "sun": 35, "eff": 0.12},
			{"label": "汲取坚韧根系", "effect_desc": "全队植物生命 +15%、伤害 +8%", "risk_tag": "攻防兼备", "effect_type": "stat_bundle", "stats": {"plant_hp_pct": 0.15, "damage_pct": 0.08}},
		],
	},
	{
		"id": "fungal_cellar",
		"title": "地下真菌秘窖",
		"teaser": "招募夜战菇类或提升暴击攻速",
		"desc": "选择招募夜战蘑菇或强化暴击攻速。",
		"icon_path": "res://assets/plants/ice_shroom/frame_00.png",
		"choices": [
			{"label": "招募夜战菇类", "effect_desc": "获得【小喷菇】与【寒冰菇】（同卡转经验）", "risk_tag": "扩充阵容", "effect_type": "grant_cards", "cards": ["puff_shroom", "ice_shroom"]},
			{"label": "提炼孢子毒素", "effect_desc": "全队暴击 +8%、攻速 +8%，产阳效率 -5%", "risk_tag": "带代价的输出", "effect_type": "stat_bundle", "stats": {"crit_chance": 0.08, "attack_speed_pct": 0.08, "sun_efficiency": -0.05}},
		],
	},
	{
		"id": "ancient_grave",
		"title": "古老墓碑碑文",
		"teaser": "高风险换取巨额脑细胞与金币",
		"desc": "选择冒险破译禁术或稳妥拓印碑文。",
		"icon_path": "res://assets/ui/grave.png",
		"choices": [
			{"label": "强行破译禁术（-1生命）", "effect_desc": "生命 -1，获得 +75G +85 脑细胞（至少保留 1 命）", "risk_tag": "生命献祭", "effect_type": "grave_gamble", "life_cost": 1, "cells": 85, "gold": 75, "requires": {"min_lives": 2, "hint": "至少需 2 点生命"}},
			{"label": "稳妥拓印碑文", "effect_desc": "无代价，+30 金币 + 45 脑细胞", "risk_tag": "稳妥", "effect_type": "cells_and_gold", "cells": 45, "gold": 30},
		],
	},
	{
		"id": "lost_cart",
		"title": "迷路的戴夫推车",
		"teaser": "获取植物卡、扩展卡槽或金币",
		"desc": "从手推车中选择植物、卡槽或金币。",
		"icon_path": "res://assets/ui/icon_gift.png",
		"choices": [
			{"label": "带走幼苗与笔记本", "effect_desc": "随机 1 张植物卡 + 65 脑细胞", "risk_tag": "卡牌成长", "effect_type": "card_plus_cells"},
			{"label": "拆装手推车卡槽（+1卡槽）", "effect_desc": "卡槽上限 +1（上限12；满则合并为 +55G）", "risk_tag": "卡槽扩容", "effect_type": "add_card_slots", "amount": 1, "full_slot_gold": 55},
			{"label": "拿走钱箱（+55G）", "effect_desc": "获得 +55 金币", "risk_tag": "财富补给", "effect_type": "add_gold", "amount": 55},
		],
	},
	{
		"id": "gold_gambler",
		"title": "草坪神秘黑市商",
		"teaser": "直购 2 阶植物、卖血换金或领金币",
		"desc": "按金币交易获取 2 阶植物或换取资金。",
		"icon_path": "res://assets/ui/icon_shop.png",
		"choices": [
			{"label": "选购 2 阶幼苗（45G）", "effect_desc": "花 45G 展示 3 张候选，任选 1 张 2 阶植物（同卡+2经验）", "risk_tag": "黑市三选一", "effect_type": "buy_tier2_card_pick", "gold_cost": 45},
			{"label": "签下赏金契约（-1生命）", "effect_desc": "消耗 1 点生命（至少留 1 命），获得 +95 金币", "risk_tag": "生命换金", "effect_type": "life_for_gold", "life_cost": 1, "gold": 95, "cells": 0, "requires": {"min_lives": 2, "hint": "至少需 2 点生命"}},
			{"label": "领取试吃金币袋", "effect_desc": "免费获得 +35 金币", "risk_tag": "稳赚", "effect_type": "add_gold", "amount": 35},
		],
	},
	{
		"id": "seed_slot_workshop",
		"title": "戴夫的卡槽扩建工坊",
		"teaser": "永久扩展战斗卡槽上限（最高12格）",
		"desc": "扩展出战卡槽上限或直接领取金币。",
		"icon_path": "res://assets/ui/seed_bank.png",
		"choices": [
			{"label": "扩建 1 格卡槽（50G）", "effect_desc": "花 50G 卡槽 +1（上限12；满则全队伤+15%）", "risk_tag": "卡槽扩容", "effect_type": "add_card_slots", "amount": 1, "gold_cost": 50},
			{"label": "改装血契卡槽（-1生命 / +20G）", "effect_desc": "消耗 1 点生命（至少留 1 命），卡槽 +1 并获 +20G（满则 +60G）", "risk_tag": "血契扩容", "effect_type": "add_card_slots_risk", "amount": 1, "life_cost": 1, "gold_bonus": 20, "requires": {"min_lives": 2, "hint": "至少需 2 点生命"}},
			{"label": "拿走工具箱（+40G）", "effect_desc": "获得 +40 金币", "risk_tag": "零风险", "effect_type": "add_gold", "amount": 40},
		],
	},
	{
		"id": "star_greenhouse",
		"title": "群星温室秘境",
		"min_act": 2, "max_act": 3,
		"teaser": "招募杨桃/火炬/大喷菇/高坚果等稀有植株",
		"desc": "选择所需植物组合扩充战力。",
		"icon_path": "res://assets/plants/starfruit/frame_00.png",
		"choices": [
			{"label": "招募星焰火力组", "effect_desc": "获得【杨桃】与【火炬树桩】（同卡转经验）", "risk_tag": "扩充输出", "effect_type": "grant_cards", "cards": ["starfruit", "torchwood"]},
			{"label": "招募夜堡重装组", "effect_desc": "获得【大喷菇】与【高坚果】（同卡转经验）", "risk_tag": "攻守兼备", "effect_type": "grant_cards", "cards": ["fume_shroom", "tall_nut"]},
			{"label": "带走地雷匣（+35G）", "effect_desc": "获得【土豆地雷】与 +35 金币", "risk_tag": "性价比", "effect_type": "grant_cards_and_gold", "cards": ["potato_mine"], "gold": 35},
		],
	},
	{
		"id": "dave_slot_machine",
		"title": "疯狂戴夫的摇奖机",
		"interactive_kind": "slot_machine",
		"teaser": "互动老虎机：首摇免费，三连触发太阳/金币/2阶植物/饰品大奖！",
		"desc": "拉动摇杆碰碰运气！首次免费，最多可摇 3 次，随时可带走收获离开。",
		"icon_path": "res://assets/ui/events/slot_machine_overlay.png",
		"choices": [],
	},
	{
		"id": "vase_breaker",
		"title": "神秘砸罐子",
		"interactive_kind": "vase_breaker",
		"teaser": "互动砸罐博弈：砸开绿罐与问号罐赢取植物/饰品/金币，小心潜伏僵尸！",
		"desc": "点击陶罐敲碎寻宝（最多砸 3 个，可随时见好就收）。绿罐必出植物，小心暗藏僵尸！",
		"icon_path": "res://assets/ui/events/vase_mystery.png",
		"choices": [],
	},
	{
		"id": "gene_anvil",
		"title": "基因铭文铁砧",
		"teaser": "免费为 1 株植物刻录前哨/狙击/殉爆铭文，或回收 65G",
		"desc": "为 1 张植物卡槽免费刻录 1 条专属基因铭文（单株限 1 条，重刻会覆盖旧铭文）：",
		"icon_path": "res://assets/ui/icon_upgrade.png",
		"choices": [
			{"label": "免费刻录基因铭文", "effect_desc": "任选前哨（前排增伤）/ 狙击（后排暴击穿透）/ 殉爆（亡语自爆）", "risk_tag": "构筑质变", "effect_type": "inscribe_plant_pick"},
			{"label": "拆解稀有矿砧（+65G）", "effect_desc": "放弃刻录，改为获得 +65 金币", "risk_tag": "稳健变现", "effect_type": "add_gold", "amount": 65},
		],
	},
	{
		"id": "gene_mutation",
		"title": "转基因实验室",
		"teaser": "付费强化脑核，或抽取未拥有的植株样本",
		"desc": "选择稳定的经验强化，或尝试获取随机植物卡。",
		"icon_path": "res://assets/ui/icon_upgrade.png",
		"choices": [
			{"label": "改装基因序列（35G）", "effect_desc": "花 35G 获得 +150 脑细胞经验", "risk_tag": "付费成长", "effect_type": "add_cells", "gold_cost": 35, "amount": 150},
			{"label": "抽取未解锁植物样本", "effect_desc": "随机获得 1 张植物卡（以战养战禁用产阳植物）", "risk_tag": "样本收集", "effect_type": "random_card"},
		],
	},
]


static func get_rest_event(run_data: Node = null) -> Dictionary:
	var cur_hp := int(run_data.get("run_lives")) if run_data else 5
	var max_hp := RunModifierHelper.get_max_lives(run_data)
	var dmg_rows: Array = run_data.get("damaged_mower_rows") if run_data and run_data.get("damaged_mower_rows") is Array else []
	var rem_rows := RunModifierHelper.get_removed_mower_rows(run_data)
	var max_mowers := maxi(0, 5 - rem_rows.size())
	var ok_mowers := maxi(0, max_mowers - dmg_rows.size())
	var heal_off := RunModifierHelper.is_rest_heal_disabled(run_data)
	var act := clampi(int(run_data.get("current_act")) if run_data else 1, 1, 3)
	var heal_amt := BalanceCurveService.get_rest_heal(act, max_hp, AscensionConfig.get_level(run_data))
	return {
		"id": "garden_rest",
		"title": "花园休整营地",
		"teaser": "安全休整节点",
		"desc": "当前 ♥ %d/%d · 推车 %d/%d。选择回血修车、脑充能或指定植物特训：" % [cur_hp, max_hp, ok_mowers, max_mowers],
		"icon_path": "res://assets/ui/icon_brain.png",
		"choices": [
			{"label": "修复防线 · 回血修车", "effect_desc": "【过度施肥】禁用休整营回血与修车" if heal_off else "恢复 +%d 生命并修满推车（全满转 +25G）" % heal_amt, "risk_tag": "圣物禁用" if heal_off else "续航保命", "effect_type": "heal_lives", "amount": heal_amt, "disabled": heal_off, "disabled_reason": "过度施肥禁用"},
			{"label": "深度冥想充能", "effect_desc": "获得 +%d 脑细胞经验" % BalanceCurveService.get_rest_cells(act), "risk_tag": "经验成长", "effect_type": "add_cells", "amount": BalanceCurveService.get_rest_cells(act)},
			{"label": "园丁进阶特训（指定 +1 经验）", "effect_desc": "指定 +1 EXP；绿/蓝品质额外 +1 EXP（全满则伤+12%）", "risk_tag": "精准培养", "effect_type": "grant_plant_exp_pick", "exp_amount": 1, "rarity_exp_bonus": true},
		],
	}


static func get_treasure_event(run_data: Node = null) -> Dictionary:
	var act := clampi(int(run_data.get("current_act")) if run_data else 1, 1, 3)
	var rewards := BalanceCurveService.get_treasure_rewards(act)
	var gold_amt := int(rewards["gold"])
	var cell_amt := int(rewards["cells"])
	return {
		"id": "garden_treasure",
		"title": "后院秘藏宝箱",
		"teaser": "免费三选一：金币、饰品或按幕成长的脑细胞",
		"desc": "免费任选一项补给：",
		"icon_path": "res://assets/ui/icon_gift.png",
		"choices": [
			{"label": "洗劫戴夫金库（+%dG）" % gold_amt, "effect_desc": "获得 +%d 金币" % gold_amt, "risk_tag": "巨额财富", "effect_type": "add_gold", "amount": gold_amt},
			{"label": "开启饰品匣（+未拥有饰品）", "effect_desc": "获得 1 件未拥有饰品，无额外金币", "risk_tag": "核心遗物", "effect_type": "item_plus_gold", "gold": 0},
			{"label": "吸收脑细胞结晶（+%d）" % cell_amt, "effect_desc": "获得 +%d 脑细胞经验" % cell_amt, "risk_tag": "经验跃升", "effect_type": "add_cells", "amount": cell_amt},
		],
	}
