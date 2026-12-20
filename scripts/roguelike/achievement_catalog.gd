extends RefCounted
class_name AchievementCatalog

## 零数值肝度成就与纯内容/外观解锁目录（严禁包含任何永久属性增益，零 Autoload 静态引用）

const ACHIEVEMENTS := [
	{
		"id": "first_clear", "name": "初次守夜", "desc": "以任意大脑与难度通关一次三幕远征",
		"unlock_kind": "challenge", "unlock_id": "ch_iron_road", "unlock_label": "解锁挑战种子「无车铁道」",
		"icon_path": "res://assets/ui/icon_trophy.png",
	},
	{
		"id": "clear_3_brains", "name": "三脑同鸣", "desc": "使用至少 3 种不同大脑各通关一次",
		"unlock_kind": "cosmetic", "unlock_id": "frame_gold", "unlock_label": "解锁便利贴边框「金边古纸」",
		"icon_path": "res://assets/ui/icon_brain.png",
	},
	{
		"id": "clear_6_brains", "name": "群脑荟萃", "desc": "使用至少 6 种不同大脑各通关一次",
		"unlock_kind": "cosmetic", "unlock_id": "frame_crimson", "unlock_label": "解锁便利贴边框「赤漆印笺」",
		"icon_path": "res://assets/ui/icon_brain.png",
	},
	{
		"id": "clear_hard", "name": "铁血防线", "desc": "在困难或噩梦难度通关三幕远征",
		"unlock_kind": "challenge", "unlock_id": "ch_elite_hunt", "unlock_label": "解锁挑战种子「猎魔远征」",
		"icon_path": "res://assets/ui/icon_trophy.png",
	},
	{
		"id": "clear_nightmare", "name": "噩梦征服", "desc": "在噩梦难度通关三幕远征",
		"unlock_kind": "cosmetic", "unlock_id": "frame_night", "unlock_label": "解锁便利贴边框「暗夜星笺」",
		"icon_path": "res://assets/ui/icon_trophy.png",
	},
	{
		"id": "clear_asc1", "name": "进阶启程", "desc": "在进阶 A1 或更高阶通关",
		"unlock_kind": "badge", "unlock_id": "badge_asc1", "unlock_label": "解锁印记「铜星徽章」",
		"icon_path": "res://assets/ui/icon_upgrade.png",
	},
	{
		"id": "clear_asc5", "name": "巅峰值守", "desc": "在最高进阶 A5 通关三幕远征",
		"unlock_kind": "cosmetic", "unlock_id": "frame_crown", "unlock_label": "解锁便利贴边框「王冠金箔」",
		"icon_path": "res://assets/ui/icon_trophy.png",
	},
	{
		"id": "first_duo", "name": "双核共鸣", "desc": "携带至少 1 组双核共振芯片完成一局远征",
		"unlock_kind": "challenge", "unlock_id": "ch_chaos_draft", "unlock_label": "解锁挑战种子「盲盒狂潮」",
		"icon_path": "res://assets/ui/icon_upgrade.png",
	},
	{
		"id": "first_inscription", "name": "基因刻录", "desc": "携带至少 1 张铭文植物完成一局远征",
		"unlock_kind": "badge", "unlock_id": "badge_anvil", "unlock_label": "解锁印记「铁砧印章」",
		"icon_path": "res://assets/ui/icon_upgrade.png",
	},
	{
		"id": "drawback_victor", "name": "破釜之胜", "desc": "携带至少 1 件代价型 Boss 圣物并获得最终胜利",
		"unlock_kind": "badge", "unlock_id": "badge_drawback", "unlock_label": "解锁印记「破釜勋章」",
		"icon_path": "res://assets/ui/icon_gift.png",
	},
	{
		"id": "event_chain_done", "name": "跨幕收获", "desc": "单局内完成「神秘古种」三幕跨幕事件链",
		"unlock_kind": "badge", "unlock_id": "badge_seed", "unlock_label": "解锁印记「古种印章」",
		"icon_path": "res://assets/ui/icon_gift.png",
	},
	{
		"id": "daily_clear", "name": "今日先锋", "desc": "通关任意一期每日挑战",
		"unlock_kind": "badge", "unlock_id": "badge_daily", "unlock_label": "解锁印记「日晷徽章」",
		"icon_path": "res://assets/ui/icon_shop.png",
	},
	{
		"id": "challenge_clear", "name": "试炼大师", "desc": "通关任意 1 个预设挑战种子",
		"unlock_kind": "badge", "unlock_id": "badge_challenge", "unlock_label": "解锁印记「试炼勋章」",
		"icon_path": "res://assets/ui/icon_trophy.png",
	},
	{
		"id": "ending_spider_egg", "name": "焚丝破茧", "desc": "携带「玄丝蛛卵」并赢得最终胜利",
		"unlock_kind": "badge", "unlock_id": "badge_spider_egg", "unlock_label": "解锁印记「玄丝徽章」",
		"icon_path": "res://assets/items/ending/ending_spider_egg.png",
	},
	{
		"id": "ending_bone_banner", "name": "碎骨镇魂", "desc": "携带「白骨令旗」并赢得最终胜利",
		"unlock_kind": "badge", "unlock_id": "badge_bone_banner", "unlock_label": "解锁印记「白骨徽章」",
		"icon_path": "res://assets/items/ending/ending_bone_banner.png",
	},
	{
		"id": "ending_scorch_tile", "name": "屋顶守望者", "desc": "携带「焦黑瓦片」通关第 IV 幕【月夜终顶】",
		"unlock_kind": "badge", "unlock_id": "badge_scorch_tile", "unlock_label": "解锁印记「焦瓦徽章」",
		"icon_path": "res://assets/items/ending/ending_scorch_tile.png",
	},
	{
		"id": "ending_rift_conqueror", "name": "裂界征服者", "desc": "单局同时携带 ≥2 枚结局印记并赢得最终胜利",
		"unlock_kind": "cosmetic", "unlock_id": "frame_rift", "unlock_label": "解锁印记「裂界征服者」",
		"icon_path": "res://assets/ui/icon_trophy.png",
	},
]


static func get_all() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for a in ACHIEVEMENTS:
		out.append((a as Dictionary).duplicate(true))
	return out


static func get_by_id(ach_id: String) -> Dictionary:
	for a in ACHIEVEMENTS:
		if str((a as Dictionary).get("id", "")) == ach_id:
			return (a as Dictionary).duplicate(true)
	return {}


static func get_required_achievement_for_challenge(ch_id: String) -> String:
	for a in ACHIEVEMENTS:
		var d := a as Dictionary
		if str(d.get("unlock_kind", "")) == "challenge" and str(d.get("unlock_id", "")) == ch_id:
			return str(d.get("id", ""))
	return ""
