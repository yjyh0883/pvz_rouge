extends RefCounted
class_name MapEventService

## 地图奇遇与花园休整事件服务（全程零货币消耗，全部基于脑细胞/卡槽/6维属性）
## 注意：不直接引用 Autoload 全局符号，以兼容 --script 数据校验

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
			{"label": "招募夜战菇类", "effect_desc": "尝试将【小喷菇】与【寒冰菇】加入卡槽（同卡转为植物经验进阶）", "risk_tag": "扩充阵容", "effect_type": "grant_cards", "cards": ["puff_shroom", "ice_shroom"]},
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
		"teaser": "推车里塞着植物幼苗、改装弹药和一箱闪亮的金币。",
		"desc": "路边停着一辆无人看管的绿色手推车，车兜里混放着几株生机勃勃的幼苗、弹药箱与一袋钱币。",
		"icon_path": "res://assets/ui/icon_gift.png",
		"choices": [
			{"label": "带走幼苗与笔记本", "effect_desc": "随机获得 1 张实用植物卡（同卡加经验进阶）+ 65 脑细胞经验", "risk_tag": "卡牌成长", "effect_type": "card_plus_cells"},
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
]


static func _get_data_registry() -> Node:
	var loop := Engine.get_main_loop() as SceneTree
	return loop.root.get_node_or_null("DataRegistry") if loop else null


static func pick_random_event_id(rng: RandomNumberGenerator) -> String:
	var idx := rng.randi() % EVENTS.size()
	return str(EVENTS[idx]["id"])


static func get_event(event_id: String) -> Dictionary:
	for ev in EVENTS:
		if str(ev["id"]) == event_id:
			return ev.duplicate(true)
	return EVENTS[0].duplicate(true)


static func get_event_preview_text(event_id: String) -> String:
	var ev := get_event(event_id)
	return "%s\n%s" % [str(ev.get("title", "神秘奇遇")), str(ev.get("teaser", "无战斗事件：提供多选一风险或增益抉择。"))]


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
			{"label": "园丁进阶特训", "effect_desc": "随机 1 张未满阶卡槽植物直接升 1 阶（全满则伤害 +20%）", "risk_tag": "战力飞跃", "effect_type": "upgrade_card_cost_sun", "sun_delta": 0},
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


static func apply_choice(run_data: Node, event_data: Dictionary, choice_idx: int) -> Dictionary:
	var choices: Array = event_data.get("choices", [])
	if run_data == null or choice_idx < 0 or choice_idx >= choices.size():
		return {"summary": "未产生任何变化。", "gained_levels": 0}
	var ch: Dictionary = choices[choice_idx]
	var g_cost := int(ch.get("gold_cost", 0))
	if g_cost > 0 and not bool(run_data.call("spend_gold", g_cost)):
		return {"summary": "金币不足（需要 %dG），交易取消。" % g_cost, "gained_levels": 0}
	var etype := str(ch.get("effect_type", "add_cells"))
	var summary := ""
	var gained_levels := 0

	match etype:
		"add_gold":
			var ga := int(ch.get("amount", 45)); run_data.call("add_gold", ga)
			summary = "收获闪亮金币 +%dG！" % ga
		"cells_and_gold":
			var cg := int(ch.get("gold", 20)); var cc := int(ch.get("cells", 60))
			run_data.call("add_gold", cg); gained_levels = int(run_data.call("add_brain_cells", cc).get("gained_levels", 0))
			summary = "获得 +%d 金币与 +%d 脑细胞经验！" % [cg, cc]
		"paid_random_item":
			var p_cells := int(ch.get("cells", 30))
			gained_levels = int(run_data.call("add_brain_cells", p_cells).get("gained_levels", 0))
			summary = "花费 %dG：%s（并获得 +%d 脑细胞）" % [g_cost, _grant_random_item(run_data), p_cells]
		"item_plus_gold":
			var ig := int(ch.get("gold", 25)); run_data.call("add_gold", ig)
			summary = "%s 额外附赠 +%dG！" % [_grant_random_item(run_data), ig]
		"buy_tier2_card":
			var bpool := ["peashooter", "sunflower", "wallnut", "snow_pea", "repeater", "spikeweed", "cherry_bomb"]
			var bpid := str(bpool[randi() % bpool.size()])
			summary = "花费 %dG 购入 2 阶幼苗：%s" % [g_cost, _try_give_card(run_data, bpid, 2)]
		"blood_for_gold":
			run_data.call("apply_stat_deltas", {"plant_hp_pct": -0.10}); run_data.call("add_gold", 80)
			summary = "签下契约：植物生命 -10%，立刻获得 +80G！"
		"add_cells":
			var amt := int(ch.get("amount", 100))
			var res: Dictionary = run_data.call("add_brain_cells", amt)
			gained_levels = int(res.get("gained_levels", 0))
			summary = "成功萃取 +%d 脑细胞经验！" % amt
		"add_sun_bonus":
			var s_amt := int(ch.get("amount", 40))
			run_data.set("starting_sun_bonus", int(run_data.get("starting_sun_bonus")) + s_amt)
			summary = "整备完成！本局每战开局阳光永久 +%d。" % s_amt
		"upgrade_card_cost_sun":
			var sun_d := int(ch.get("sun_delta", 0))
			if sun_d != 0:
				run_data.set("starting_sun_bonus", maxi(-50, int(run_data.get("starting_sun_bonus")) + sun_d))
			summary = _upgrade_random_deck_card(run_data)
			if sun_d < 0:
				summary += "（开局阳光 %d）" % sun_d
		"random_item":
			summary = _grant_random_item(run_data)
		"sun_economy":
			run_data.set("starting_sun_bonus", int(run_data.get("starting_sun_bonus")) + int(ch.get("sun", 45)))
			run_data.call("apply_stat_deltas", {"sun_efficiency": float(ch.get("eff", 0.10))})
			summary = "吸收花田星辉！开局阳光 +45，阳光效率 +10%！"
		"stat_bundle":
			var st: Dictionary = ch.get("stats", {})
			run_data.call("apply_stat_deltas", st)
			summary = "属性永久强化已生效：%s" % str(ch.get("effect_desc", ""))
		"grant_cards":
			var ids: Array = ch.get("cards", [])
			var notes: Array[String] = []
			for pid in ids:
				notes.append(_try_give_card(run_data, str(pid)))
			summary = "地下秘窖收获：" + "；".join(notes)
		"grave_gamble":
			var gres: Dictionary = run_data.call("add_brain_cells", 120)
			gained_levels = int(gres.get("gained_levels", 0))
			run_data.call("add_gold", 65)
			run_data.call("apply_stat_deltas", {"plant_hp_pct": -0.10})
			summary = "破译禁术成功！获得 +120 脑细胞与 +65G（植物生命 -10%）。"
		"card_plus_cells":
			var pool := ["repeater", "snow_pea", "threepeater", "spikeweed", "jalapeno", "cherry_bomb", "sun_shroom"]
			var picked := str(pool[randi() % pool.size()])
			var c_note := _try_give_card(run_data, picked)
			var cres: Dictionary = run_data.call("add_brain_cells", 65)
			gained_levels = int(cres.get("gained_levels", 0))
			summary = "%s；同时研读笔记本获得 +65 脑细胞！" % c_note
		"rest_sun_hp":
			run_data.set("starting_sun_bonus", int(run_data.get("starting_sun_bonus")) + 50)
			run_data.call("apply_stat_deltas", {"plant_hp_pct": 0.15})
			summary = "休整蓄力完毕！永久开局阳光 +50，全队植物生命 +15%。"
		"heal_lives":
			var healed := int(run_data.call("heal_run_lives", int(ch.get("amount", 2))))
			var repaired := int(run_data.call("repair_all_mowers"))
			if healed > 0 or repaired > 0:
				summary = "防线修复完毕！大脑生命 +%d（当前 ♥ %d/5），修复小推车 %d 辆（现 5/5 辆）。" % [healed, int(run_data.get("run_lives")), repaired]
			else:
				run_data.call("add_gold", 45)
				run_data.set("starting_sun_bonus", int(run_data.get("starting_sun_bonus")) + 30)
				summary = "生命与推车均完好！改为获得 +45G 与永久开局阳光 +30。"

	if gained_levels > 0:
		summary += "\n★ 大脑升级 +%d 级！请在下方领取芯片强化！" % gained_levels
	return {"summary": summary, "gained_levels": gained_levels}


static func _upgrade_random_deck_card(run_data: Node) -> String:
	var deck: Array = run_data.get("deck")
	var dr := _get_data_registry()
	var indices: Array[int] = []
	for i in range(deck.size()):
		if int(deck[i].get("star", 1)) < PlantGrowthService.MAX_TIER:
			indices.append(i)
	if indices.is_empty():
		run_data.call("apply_stat_deltas", {"damage_pct": 0.20})
		return "全卡槽均已满阶！转化为全队植物伤害 +20%！"
	var pick_idx := indices[randi() % indices.size()]
	deck[pick_idx] = PlantGrowthService.upgrade_slot_tier(deck[pick_idx], 1)
	var new_tier := int(deck[pick_idx].get("star", 1))
	var pid := str(deck[pick_idx].get("plant_id", ""))
	var pd: PlantData = dr.call("get_plant", pid) as PlantData if dr else null
	var pname := pd.plant_name if pd else pid
	return "进阶成功！【%s】晋升至 %d阶！" % [pname, new_tier]


static func _try_give_card(run_data: Node, plant_id: String, tier: int = 1) -> String:
	var dr := _get_data_registry()
	var pd: PlantData = dr.call("get_plant", plant_id) as PlantData if dr else null
	var pname := pd.plant_name if pd else plant_id
	var res := str(run_data.call("add_plant_card", plant_id, tier, true))
	match res:
		"upgraded": return "【%s】吸收经验完成进阶" % pname
		"exp_added": return "【%s】植物经验 +%d" % [pname, PlantGrowthService.get_card_exp_value(tier)]
		"max_overflow": return "【%s】已满阶，溢出转化为 +%d 脑细胞与 +%dG" % [pname, PlantGrowthService.MAX_OVERFLOW_BRAIN_CELLS, EconomyService.MAX_OVERFLOW_GOLD]
		"added": return "【%s】加入卡槽" % pname
	run_data.call("add_brain_cells", 45)
	return "卡槽已满，【%s】分解为 +45 脑细胞" % pname


static func _grant_random_item(run_data: Node) -> String:
	var dr := _get_data_registry()
	if dr == null:
		run_data.call("add_brain_cells", 120)
		return "研究所转化 +120 脑细胞。"
	var items: Array = dr.call("get_all_items")
	var owned: Array = run_data.get("owned_items")
	var pool: Array = []
	for it in items:
		if it is ItemData and not (it.item_id in owned):
			pool.append(it)
	if pool.is_empty():
		pool = items
	if pool.is_empty():
		run_data.call("add_brain_cells", 120)
		return "转化 +120 脑细胞。"
	var picked: ItemData = pool[randi() % pool.size()]
	owned.append(picked.item_id)
	run_data.call("apply_stat_deltas", picked.stat_mods)
	return "获得战备饰品【%s】！（%s）" % [picked.item_name, picked.description]
