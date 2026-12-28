extends RefCounted
class_name MapEventCatalogExt



const EVENTS: = [
	{
		"id": "star_align", "title": "五星连线", "min_act": 1, "max_act": 3, 
		"teaser": "五颗流星悬于草尖，排成一线可借用星光；孤星则可换取补给。", 
		"desc": "选择稳定的资源补给，或承受失配风险追求永久暴击。", 
		"icon_path": "res://assets/ui/icon_trophy.png", 
		"choices": [
			{"label": "摘下孤星", "effect_desc": "获得 +35G 与 +80 脑细胞经验。", "risk_tag": "稳定资源", "effect_type": "cells_and_gold", "gold": 35, "cells": 80}, 
			{"label": "五星连线", "effect_desc": "40% 概率获得全队永久暴击 +12% 与 +30G；未共鸣获得 +35G。", "risk_tag": "概率爆发", "effect_type": "crit_or_gold", "amount": 35, "chance": 0.4, "crit": 0.12, "success_gold": 30}, 
		], 
	}, 
	{
		"id": "fungal_residue", "title": "菌毯残迹", "min_act": 1, "max_act": 3, 
		"teaser": "战场残留活性菌丝，可萃取经验，或放任其附着强化下一次生长。", 
		"desc": "稳定获取经验，或以少量产阳效率换取攻速与冷却。", 
		"icon_path": "res://assets/ui/icon_brain.png", 
		"choices": [
			{"label": "萃取养分", "effect_desc": "获得 +150 脑细胞经验。", "risk_tag": "稳定经验", "effect_type": "add_cells", "amount": 150}, 
			{"label": "让菌毯附着", "effect_desc": "全队攻击速度 +8%、冷却缩减 8%；阳光效率永久 -5%。", "risk_tag": "产阳代价", "effect_type": "stat_bundle", 
				"stats": {"attack_speed_pct": 0.08, "cooldown_reduction": 0.08, "sun_efficiency": -0.05}, 
				"atk_mult": 1.08, "cd_mult": 0.92, "sun_mult": 0.92, "stat_key": "sun_efficiency"}, 
		], 
	}, 
	{
		"id": "frozen_chest", 
		"title": "冰封秘藏箱", 
		"min_act": 1, "max_act": 3, 
		"teaser": "厚冰封锁了蓝紫品质遗物匣，持有火系植物可免费融冰开启", 
		"desc": "一具散发寒气的冰封宝匣横在路边，表面凝结着不化坚冰：", 
		"icon_path": "res://assets/ui/icon_gift.png", 
		"choices": [
			{
				"label": "火炬融冰开启", "risk_tag": "条件免费", "effect_type": "item_plus_gold_rarity", 
				"min_rarity": "rare", "gold": 40, 
				"effect_desc": "【条件：持有火炬树桩或火爆辣椒】免费获得稀有/史诗饰品 + 40G", 
				"requires": {"any_plant": ["torchwood", "jalapeno"], "hint": "需持有火炬树桩或火爆辣椒"}, 
			}, 
			{"label": "热能工具撬锁", "risk_tag": "稳健淘金", "gold_cost": 35, "effect_type": "random_item", "effect_desc": "花费 35G 撬开冰匣，获得 1 件未拥有饰品"}, 
			{"label": "敲下外层冰晶", "risk_tag": "零风险", "effect_type": "add_gold", "amount": 20, "effect_desc": "不强行开匣，收集碎冰晶兑换 +20G"}, 
		], 
	}, 
	{
		"id": "mech_wreckage", 
		"title": "失事机械残骸", 
		"min_act": 2, "max_act": 3, 
		"teaser": "残破僵尸机甲中嵌着精密零件，可用磁力菇无损拆解或付出血价硬取", 
		"desc": "冒烟的冰车与铁梯残骸堆在路旁，内部还有微弱蓝光闪烁：", 
		"icon_path": "res://assets/ui/icon_shop.png", 
		"choices": [
			{
				"label": "磁力无损拆解", "risk_tag": "条件大赚", "effect_type": "tier2_plus_gold", 
				"gold": 55, 
				"effect_desc": "【条件：持有磁力菇】无伤回收 1 张 2 阶植物卡 + 55G", 
				"requires": {"any_plant": ["magnet_shroom"], "hint": "需持有磁力菇"}, 
			}, 
			{
				"label": "强行徒手拆核", "risk_tag": "真代价换遗物", "effect_type": "life_for_item", 
				"life_cost": 1, 
				"effect_desc": "承受 1 点大脑生命伤害，换取 1 件未拥有饰品", 
				"requires": {"min_lives": 2}, 
			}, 
			{"label": "捡拾外围废铁", "risk_tag": "保守撤离", "effect_type": "add_gold", "amount": 30, "effect_desc": "不冒风险，拆下外围齿轮变卖 +30G"}, 
		], 
	}, 
	{
		"id": "moonlit_greenhouse", 
		"title": "月光菌丝温室", 
		"min_act": 1, "max_act": 3, 
		"teaser": "地下菌菇秘室，持有 2 种以上菌菇可免费共鸣获大幅加速", 
		"desc": "一扇爬满荧光菌丝的地下铁门正随你的孢子气息微微震动：", 
		"icon_path": "res://assets/ui/icon_brain.png", 
		"choices": [
			{
				"label": "菌丝共鸣免费潜入", "risk_tag": "标签共鸣", "effect_type": "cells_and_stat", 
				"cells": 150, "stats": {"attack_speed_pct": 0.12}, 
				"effect_desc": "【条件：拥有 ≥2 种菌菇标签植物】免费获得 +150 脑细胞与全队攻速 +12%", 
				"requires": {"tag": "mushroom", "min": 2, "hint": "需拥有至少 2 种菌菇植物"}, 
			}, 
			{"label": "向守门灵购买幼苗", "risk_tag": "补强菌潮", "gold_cost": 25, "effect_type": "grant_cards", "cards": ["puff_shroom"], "effect_desc": "花费 25G 获得 1 张小喷菇卡"}, 
			{"label": "采摘荧光孢子", "risk_tag": "稳妥换钱", "effect_type": "add_gold", "amount": 35, "effect_desc": "收获门廊孢子变现 +35G"}, 
		], 
	}, 
	{
		"id": "mystery_seed_1", 
		"title": "神秘古种 · 萌芽", 
		"min_act": 1, "max_act": 1, 
		"teaser": "【跨幕链 I】一枚沉睡的金色古种，若在第 I 幕埋下将于第 II 幕抽枝", 
		"desc": "戴夫从旧花盆泥土里翻出一颗刻有太阳纹路的奇异古种，但还需要些土壤营养：", 
		"icon_path": "res://assets/ui/icon_upgrade.png", 
		"choices": [
			{
				"label": "买下营养土埋入古种", "risk_tag": "跨幕伏笔", "gold_cost": 20, 
				"effect_type": "advance_chain", "chain_id": "mystery_seed", "next_stage": 1, 
				"summary": "古种已在随行花盆中苏醒，将于第 II 幕继续生长！", 
				"effect_desc": "花费 20G 开启「神秘古种」跨幕事件链（第 II 幕触发抽枝奇遇）", 
			}, 
			{"label": "当成古董豆直接售出", "risk_tag": "落袋为安", "effect_type": "add_gold", "amount": 45, "effect_desc": "放弃培育，立刻卖出获得 +45G"}, 
		], 
	}, 
	{
		"id": "mystery_seed_2", 
		"title": "神秘古种 · 抽枝", 
		"min_act": 2, "max_act": 2, "chain_req": {"id": "mystery_seed", "stage": 1}, 
		"teaser": "【跨幕链 II】第 I 幕埋下的古种破土抽枝，需要生命精华与金粉催熟", 
		"desc": "你在第 I 幕带在身边的神秘古种已经抽出晶莹嫩枝，第 III 幕即将迎来盛放：", 
		"icon_path": "res://assets/ui/icon_upgrade.png", 
		"choices": [
			{
				"label": "灌注生命精华催熟", "risk_tag": "跨幕深耕", "gold_cost": 15, 
				"effect_type": "advance_chain", "chain_id": "mystery_seed", "next_stage": 2, 
				"life_cost": 1, "stats": {"damage_pct": 0.12}, 
				"summary": "嫩枝泛起夺目金光（全队伤害 +12%），将在第 III 幕迎来终极盛放！", 
				"effect_desc": "消耗 1 点生命与 15G：全队伤害 +12%，并在第 III 幕触发终极盛放事件", 
				"requires": {"min_lives": 2}, 
			}, 
			{
				"label": "提前采摘药用嫩芽", "risk_tag": "提前套现", 
				"effect_type": "advance_chain", "chain_id": "mystery_seed", "next_stage": -1, "gold": 85, 
				"summary": "采摘嫩芽制成药剂出售，获利 +85G（古种链完结）。", 
				"effect_desc": "立即获得 +85G 并结束本条事件链", 
			}, 
		], 
	}, 
	{
		"id": "mystery_seed_3", 
		"title": "神秘古种 · 盛放", 
		"min_act": 3, "max_act": 3, "chain_req": {"id": "mystery_seed", "stage": 2}, 
		"teaser": "【跨幕链 III】历经三幕悉心培育，神秘古种终于在永夜下绽放出传奇果核", 
		"desc": "随行花盆骤然绽放金色光华！三幕以来倾注的心血结出了一枚传奇晶果：", 
		"icon_path": "res://assets/ui/icon_trophy.png", 
		"choices": [
			{
				"label": "采摘传奇晶果", "risk_tag": "终局硕果", 
				"effect_type": "chain_seed_bloom", "gold": 50, 
				"effect_desc": "获得 1 件史诗饰品 + 指定 1 张植物 +2 EXP + 50G（计入跨幕成就）", 
			}, 
			{
				"label": "委托黑市拍卖珍稀花朵", "risk_tag": "财富与续航", 
				"effect_type": "advance_chain", "chain_id": "mystery_seed", "next_stage": 3, "complete": true, 
				"gold": 220, "cells": 180, "heal_lives": 1, 
				"summary": "稀世金花拍出天价！获得 +220G、+180 脑细胞并恢复 +1♥！", 
				"effect_desc": "立即获得 +220G、+180 脑细胞经验并恢复 +1 生命，完成事件链", 
			}, 
		], 
	}, 
	{
		"id": "ending_omen_spider", 
		"title": "裂隙蛛丝", 
		"min_act": 1, "max_act": 2, 
		"teaser": "【结局印记】玄紫蛛卵在暗隙悸动，收容后第 III 幕将转向【盘丝洞幽谷】", 
		"desc": "地缝深处垂下泛着紫光的蛛丝，包裹着一枚温热的【玄丝蛛卵】：", 
		"icon_path": "res://assets/items/ending/ending_spider_egg.png", 
		"choices": [
			{
				"label": "以生命上限收容玄丝蛛卵", "risk_tag": "结局印记", 
				"effect_type": "grant_ending_item", "item_id": "ending_spider_egg", "max_lives_penalty": 1, 
				"effect_desc": "禁天阳（禁阳大脑改涨价15%）；脑细胞+35%、菌菇/火焰伤+18%，第III幕转向盘丝洞", 
			}, 
			{
				"label": "购置封匣安全收容", "risk_tag": "结局印记", "gold_cost": 45, 
				"effect_type": "grant_ending_item", "item_id": "ending_spider_egg", 
				"effect_desc": "禁天阳（禁阳大脑改涨价15%）；脑细胞+35%、菌菇/火焰伤+18%，第III幕转向盘丝洞", 
			}, 
			{
				"label": "焚毁蛛丝撤离", "risk_tag": "保持主线", "effect_type": "add_gold", "amount": 45, 
				"effect_desc": "不沾染异界印记，立即获得 +45G", 
			}, 
		], 
	}, 
	{
		"id": "ending_omen_bone", 
		"title": "无主骨冢", 
		"min_act": 2, "max_act": 2, 
		"teaser": "【结局印记】白骨战旗斜插荒冢，拔旗后第 III 幕将转向【白骨岭荒冢】", 
		"desc": "一面燃着青白幽火的【白骨令旗】在风中猎猎作响，旗面印满骷髅军纹：", 
		"icon_path": "res://assets/items/ending/ending_bone_banner.png", 
		"choices": [
			{
				"label": "强行拔旗", "risk_tag": "结局印记", 
				"effect_type": "grant_ending_item", "item_id": "ending_bone_banner", 
				"life_cost": 1, "remove_mower_rows": [4], 
				"requires": {"min_lives": 2}, 
				"effect_desc": "每战+2墓碑且回血费+25%；爆破/穿透伤+20%、击杀+2G(上限24)，第III幕转向白骨岭", 
			}, 
			{
				"label": "稳妥拓印碑文", "risk_tag": "保持主线", 
				"effect_type": "cells_and_gold", "gold": 50, "cells": 60, 
				"effect_desc": "不触动骨旗，获得 +50G 与 +60 脑细胞经验", 
			}, 
		], 
	}, 
	{
		"id": "ending_omen_roof", 
		"title": "倾覆的梯子", 
		"min_act": 1, "max_act": 2, 
		"teaser": "【结局印记】带余烬的屋顶焦瓦，持有后追加 5 层第 IV 幕【月夜终顶】", 
		"desc": "一架通往屋顶的木梯轰然倒塌，碎瓦中静静躺着一块发烫的【焦黑瓦片】：", 
		"icon_path": "res://assets/items/ending/ending_scorch_tile.png", 
		"choices": [
			{
				"label": "重金买下焦瓦", "risk_tag": "结局印记", "gold_cost": 65, 
				"effect_type": "grant_ending_item", "item_id": "ending_scorch_tile", 
				"effect_desc": "敌血+12%、首波-1.0s；投掷伤+15%、精英多掉2阶卡，并追加第IV幕【月夜终顶】", 
			}, 
			{
				"label": "徒手硬取余烬", "risk_tag": "结局印记", 
				"effect_type": "grant_ending_item", "item_id": "ending_scorch_tile", "life_cost": 1, 
				"requires": {"min_lives": 2}, 
				"effect_desc": "敌血+12%、首波-1.0s；投掷伤+15%、精英多掉2阶卡，并追加第IV幕【月夜终顶】", 
			}, 
			{
				"label": "绕开倒梯", "risk_tag": "保持主线", 
				"effect_type": "cells_and_gold", "gold": 35, "cells": 40, 
				"effect_desc": "不进入加赛幕，获得 +35G 与 +40 脑细胞经验", 
			}, 
		], 
	}, 
	{
		"id": "time_sundial", "title": "日晷祭坛", "min_act": 1, "max_act": 3, 
		"teaser": "石晷指针悬停半空，可主动拨转昼夜并换取战备补给", 
		"desc": "刻满四季纹路的古日晷散发微光，拨动指针将改变抵达下一战的时刻：", 
		"icon_path": "res://assets/ui/icon_trophy.png", 
		"choices": [
			{"label": "拨向正午", "risk_tag": "时间调谐", "effect_type": "time_shift_sun", "target_hour": 12, "sun_bonus": 45, "effect_desc": "推进至最近 12:00 白昼，且下战初阳 +45☀。"}, 
			{"label": "拨入午夜", "risk_tag": "夜战收益", "effect_type": "time_shift_cells", "target_hour": 22, "cells": 110, "effect_desc": "推进至最近 22:00 黑夜，并获得 +110 脑细胞经验。"}, 
			{"label": "静观晷影", "risk_tag": "零风险", "effect_type": "add_gold", "amount": 35, "effect_desc": "保持当前时辰，拾取晷座碎金 +35G。"}, 
		], 
	}, 
	{
		"id": "blood_furnace", "title": "余烬血炉", "min_act": 1, "max_act": 3, 
		"teaser": "以生命为薪可锻造全队伤害与暴击，亦可借炉稳步整备", 
		"desc": "赤红炉火在石臼中低鸣，能将一缕生机淬炼成决死锋芒：", 
		"icon_path": "res://assets/ui/icon_upgrade.png", 
		"choices": [
			{"label": "献血铸锋", "risk_tag": "重伤控血", "effect_type": "blood_stat_pact", "life_cost": 1, "stats": {"damage_pct": 0.16, "crit_chance": 0.08}, "requires": {"min_lives": 2}, "effect_desc": "消耗 1♥，可触发重伤；全队伤害 +16%、暴击 +8%。"}, 
			{"label": "借炉休整", "risk_tag": "稳健补给", "effect_type": "cells_and_gold", "gold": 40, "cells": 60, "effect_desc": "不耗生命，获得 +40G 与 +60 脑细胞经验。"}, 
		], 
	}, 
	{
		"id": "midnight_pact", "title": "守夜契约", "min_act": 2, "max_act": 3, 
		"teaser": "暗夜使者愿以重金与初阳收购你的生命与时间", 
		"desc": "提灯的守夜人立于雾中，开出了一笔极具诱惑的深夜交易：", 
		"icon_path": "res://assets/ui/icon_brain.png", 
		"choices": [
			{"label": "以血换时", "risk_tag": "高危收益", "effect_type": "blood_wait_pact", "life_cost": 1, "hours_delta": 6, "gold": 95, "sun_bonus": 50, "requires": {"min_lives": 2}, "effect_desc": "消耗 1 点生命并推进 +6h，获得 +95G 与下战初阳 +50☀。"}, 
			{"label": "夜行补给", "risk_tag": "保守交易", "effect_type": "cells_and_gold", "gold": 35, "cells": 90, "effect_desc": "稳妥收下 +35G 与 +90 脑细胞经验。"}, 
		], 
	}, 
	{
		"id": "black_market_pact", "title": "黑市契约", "min_act": 1, "max_act": 3, 
		"teaser": "黑市商人兜售稀世神器，代价是一道随机诅咒", 
		"desc": "掀开破布箱的瞬间，金光与紫雾一同涌出：", 
		"icon_path": "res://assets/items/generated/collector_crown.png", 
		"choices": [
			{"label": "签契约", "risk_tag": "稀世换咒", "effect_type": "black_market_pact", "effect_desc": "免费获得 1 件未拥有稀世爽剧饰品，同时挂载 1 道随机未拥有诅咒。"}, 
			{"label": "拒绝交易", "risk_tag": "零风险", "effect_type": "add_gold", "amount": 25, "effect_desc": "不沾染诅咒，顺手收下 +25G。"}, 
		], 
	}, 
	{
		"id": "frozen_lake_expedition", "title": "冰封湖面奇遇", "min_act": 2, "max_act": 3, 
		"teaser": "【特殊挑战】厚冰覆盖的湖面下暗流涌动，可踏冰迎战赢取重赏，或沿湖岸采集冰晶。", 
		"desc": "冰层下暗流涌动，重击与火焰会令冰面开裂变水：", 
		"icon_path": "res://assets/ui/icon_trophy.png", 
		"choices": [
			{"label": "踏冰迎战（冰封湖面）", "risk_tag": "特殊战斗", "effect_type": "launch_frozen_lake", "effect_desc": "进入 2 波【冰封湖面】特殊战斗；通关获 +85G 与圣物/脑细胞（失败仅 +25G）。"}, 
			{"label": "沿湖岸采集冰晶", "risk_tag": "稳健绕行", "effect_type": "cells_and_gold", "gold": 30, "cells": 60, "effect_desc": "不进入湖面战斗，获得 +30G 与 +60 脑细胞经验。"}, 
		], 
	}, 
]
