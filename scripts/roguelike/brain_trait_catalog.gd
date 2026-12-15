extends RefCounted
class_name BrainTraitCatalog

## 十套校准后的大脑倾向静态目录、5 点种子预算选卡与软防呆体检服务（无 Autoload 直接引用）

const DRAFT_BUDGET := 5
const DRAFT_PICK_COUNT := 3
const REBATE_SUN_PER_PT := 15
const REBATE_GOLD_PER_PT := 8

const PLANT_DRAFT_COSTS := {
	"sunflower": 1, "sun_shroom": 1, "peashooter": 1, "puff_shroom": 1, "wallnut": 1, "potato_mine": 1,
	"lily_pad": 1, "flower_pot": 1, "sea_shroom": 1, "plantern": 1, "blover": 1,
	"snow_pea": 2, "repeater": 2, "spikeweed": 2, "ice_shroom": 2, "imitater": 2,
	"fume_shroom": 2, "tall_nut": 2, "starfruit": 2, "chomper": 2, "torchwood": 2,
	"umbrella_leaf": 2, "magnet_shroom": 2, "cattail": 2,
	"threepeater": 3, "cherry_bomb": 3, "jalapeno": 3,
}

const PLANT_POOL_ORDER := [
	"sunflower", "sun_shroom", "peashooter", "puff_shroom", "wallnut", "potato_mine",
	"lily_pad", "flower_pot", "sea_shroom", "plantern", "blover",
	"snow_pea", "repeater", "spikeweed", "ice_shroom", "imitater",
	"fume_shroom", "tall_nut", "starfruit", "chomper", "torchwood",
	"umbrella_leaf", "magnet_shroom", "cattail",
	"threepeater", "cherry_bomb", "jalapeno",
]

const TRAITS: Array[Dictionary] = [
	{
		"id": "ocd", "name": "强迫症大脑", "tag": "空间对称", "icon_plant_id": "snow_pea",
		"accent": Color(0.42, 0.90, 1.0, 1.0),
		"recommended": ["sunflower", "snow_pea", "ice_shroom"],
		"pros": "上下镜像同株伤+8%/速+6%；对称与无伤过波持续叠层",
		"cons": "单边伤-12%；超时不对称或阵亡清层减速，掉血降永久层",
		"summary": "对称共鸣 · 无伤滚雪球",
		"stat_mods": {}, "xp_mult": 1.0, "starting_sun_bonus": 0, "starting_gold_bonus": 0,
	},
	{
		"id": "minimalist", "name": "极简主义大脑", "tag": "少株精英", "icon_plant_id": "threepeater",
		"accent": Color(0.96, 0.80, 0.28, 1.0),
		"recommended": ["sunflower", "threepeater", "wallnut"],
		"pros": "全队伤+35%/速+20%/血+40%，升级-15%；≤8株暴击+12%",
		"cons": "全场最多存活 12 株植物",
		"summary": "精英上限12株 · 单体高额增幅",
		"stat_mods": {"damage_pct": 0.35, "attack_speed_pct": 0.20, "plant_hp_pct": 0.40},
		"xp_mult": 0.85, "starting_sun_bonus": 0, "starting_gold_bonus": 0, "max_plants": 12,
	},
	{
		"id": "monochrome", "name": "纯色偏执大脑", "tag": "同名集群", "icon_plant_id": "repeater",
		"accent": Color(0.55, 0.96, 0.48, 1.0),
		"recommended": ["repeater", "repeater", "sunflower"],
		"pros": "开局可重选 1 次同卡；四邻接每株同名伤+5%/速+6%",
		"cons": "场上超 2 种植物时，每多 1 种全队伤-12%",
		"summary": "允许开局重选 · 邻接同名共鸣",
		"stat_mods": {}, "xp_mult": 1.0, "starting_sun_bonus": 0, "starting_gold_bonus": 0,
		"allow_duplicate_pick": true,
	},
	{
		"id": "miser", "name": "守财奴大脑", "tag": "囤阳复利", "icon_plant_id": "sun_shroom",
		"accent": Color(1.0, 0.84, 0.20, 1.0),
		"recommended": ["sun_shroom", "repeater", "wallnut"],
		"pros": "每100☀伤+6%(上限48%)；结转上限125☀，余阳转金",
		"cons": "种植后全队萎靡1.5s(速-20%)；初阳-25，商店+10%价",
		"summary": "囤阳增伤 · 高结转高利息",
		"stat_mods": {}, "xp_mult": 1.0, "starting_sun_bonus": -25, "starting_gold_bonus": 0,
		"shop_price_mult": 1.10, "carryover_cap": 125, "sun_gold_rate": 4, "sun_gold_cap": 25,
	},
	{
		"id": "hyperactive", "name": "暴躁多动大脑", "tag": "高频种铲", "icon_plant_id": "puff_shroom",
		"accent": Color(0.84, 0.56, 1.0, 1.0),
		"recommended": ["puff_shroom", "sun_shroom", "imitater"],
		"pros": "冷却-25%，铲返70%☀；种/铲叠攻速伤并放追踪孢子",
		"cons": "6s未操作走神(伤-18%/速-12%)；产阳-15%",
		"summary": "快冷高返 · 操作连击放孢子",
		"stat_mods": {"sun_efficiency": -0.15}, "xp_mult": 1.0, "starting_sun_bonus": 0, "starting_gold_bonus": 0,
		"cd_mult": 0.75, "shovel_refund": 0.70,
	},
	{
		"id": "warlord", "name": "以战养战大脑", "tag": "杀敌爆阳", "icon_plant_id": "spikeweed",
		"accent": Color(1.0, 0.44, 0.26, 1.0),
		"recommended": ["snow_pea", "spikeweed", "wallnut"],
		"pros": "开局+75☀、伤+12%；击杀僵尸按体型产阳",
		"cons": "禁用产阳植物，关闭天降阳光",
		"summary": "禁产阳禁用天阳 · 击杀即经济",
		"stat_mods": {"damage_pct": 0.12}, "xp_mult": 1.0, "starting_sun_bonus": 75, "starting_gold_bonus": 0,
		"ban_tags": ["producer"], "disable_sky_sun": true,
	},
	{
		"id": "masochist", "name": "受虐狂大脑", "tag": "承伤反击", "icon_plant_id": "wallnut",
		"accent": Color(0.95, 0.52, 0.34, 1.0),
		"recommended": ["wallnut", "spikeweed", "sun_shroom"],
		"pros": "生命+30%，被啃反伤；承伤叠伤缩CD，掉血永久增幅",
		"cons": "直射/爆炸伤-18%，控制时长-20%",
		"summary": "荆棘反伤 · 承伤充能越咬越强",
		"stat_mods": {"plant_hp_pct": 0.30, "damage_pct": -0.18}, "xp_mult": 1.0,
		"starting_sun_bonus": 0, "starting_gold_bonus": 0, "cc_dur_mult": 0.80,
	},
	{
		"id": "gambler", "name": "偏执赌徒大脑", "tag": "破限暴击", "icon_plant_id": "peashooter",
		"accent": Color(1.0, 0.72, 0.24, 1.0),
		"recommended": ["repeater", "spikeweed", "sunflower"],
		"pros": "暴击+10%(上限90%, 2.25×)可掉金/阳；每波赠能量砖，刷新-20%",
		"cons": "非暴击伤-22%；12%走火随机卡；商店禁锁",
		"summary": "90%暴击上限 · 走火盲盒豪赌",
		"stat_mods": {"crit_chance": 0.10}, "xp_mult": 1.0, "starting_sun_bonus": 0, "starting_gold_bonus": 0,
		"crit_cap": 0.90, "crit_mult": 2.25, "non_crit_mult": 0.78, "disable_shop_lock": true, "shop_reroll_mult": 0.80,
	},
	{
		"id": "bipolar", "name": "双相躁郁大脑", "tag": "姿态切换", "icon_plant_id": "cherry_bomb",
		"accent": Color(0.62, 0.68, 1.0, 1.0),
		"recommended": ["sunflower", "peashooter", "cherry_bomb"],
		"pros": "[R]切蓝/红态：蓝态产阳+35%/冷-20%，红态伤+40%/速+15%",
		"cons": "蓝态伤-20%；红态停产阳且僵尸提速+15%/啃伤+40%",
		"summary": "蓝态蓄能产阳 ↔ 红态爆发清场",
		"stat_mods": {}, "xp_mult": 1.0, "starting_sun_bonus": 0, "starting_gold_bonus": 0,
	},
	{
		"id": "tactician", "name": "战术大师大脑", "tag": "机动微操", "icon_plant_id": "jalapeno",
		"accent": Color(0.32, 0.92, 0.86, 1.0),
		"recommended": ["snow_pea", "repeater", "sun_shroom"],
		"pros": "手套6s移位赐超频并击退；集火8.4s、增伤+28%",
		"cons": "卡槽-1(5格)；攻击/陷阱静止超25s伤-12%",
		"summary": "手套6s超频 · 强集火精兵调度",
		"stat_mods": {}, "xp_mult": 1.0, "starting_sun_bonus": 0, "starting_gold_bonus": 0,
		"card_slot_delta": -1, "glove_cd": 6.0, "focus_cd": 8.4, "focus_dmg_mult": 1.28,
	},
]


static func get_all_traits() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for t in TRAITS:
		out.append(t.duplicate(true))
	return out


static func get_trait(trait_id: String) -> Dictionary:
	for t in TRAITS:
		if str(t["id"]) == trait_id:
			return t.duplicate(true)
	return {}


static func get_plant_draft_cost(plant_id: String) -> int:
	return int(PLANT_DRAFT_COSTS.get(plant_id, 1))


static func is_plant_allowed(trait_id: String, pd: PlantData) -> bool:
	if pd == null:
		return false
	var t := get_trait(trait_id)
	var bans: Array = t.get("ban_tags", [])
	for bt in bans:
		if str(bt) in pd.tags:
			return false
	return true


static func allows_duplicate_pick(trait_id: String) -> bool:
	return bool(get_trait(trait_id).get("allow_duplicate_pick", false))


static func get_spent_budget(selected_plants: Array) -> int:
	var spent := 0
	for pid_v in selected_plants:
		spent += get_plant_draft_cost(str(pid_v))
	return spent


static func can_add_draft_plant(trait_id: String, current_picks: Array, plant_id: String, pd: PlantData) -> Dictionary:
	if current_picks.size() >= DRAFT_PICK_COUNT:
		return {"ok": false, "reason": "已满 3 株"}
	if not is_plant_allowed(trait_id, pd):
		return {"ok": false, "reason": "当前大脑禁用产阳"}
	var same_cnt := 0
	for p_v in current_picks:
		if str(p_v) == plant_id:
			same_cnt += 1
	if same_cnt >= 1:
		if not allows_duplicate_pick(trait_id):
			return {"ok": false, "reason": "不可重复选同名卡"}
		if same_cnt >= 2:
			return {"ok": false, "reason": "同名卡最多 2 张"}
	var cost := get_plant_draft_cost(plant_id)
	var left := DRAFT_BUDGET - get_spent_budget(current_picks)
	if cost > left:
		return {"ok": false, "reason": "预算不足（需 %d / 剩 %d 点）" % [cost, left]}
	return {"ok": true, "reason": ""}


static func calc_draft_rebate(selected_plants: Array) -> Dictionary:
	var spent := get_spent_budget(selected_plants)
	var left := maxi(0, DRAFT_BUDGET - spent)
	return {
		"spent": spent,
		"left": left,
		"sun_bonus": left * REBATE_SUN_PER_PT,
		"gold_bonus": left * REBATE_GOLD_PER_PT,
	}


static func evaluate_draft_health(trait_id: String, selected_plants: Array, diff_id: String, dr: Node = null) -> Dictionary:
	if selected_plants.size() < DRAFT_PICK_COUNT:
		return {"level": "pending", "color": Color(0.95, 0.85, 0.45), "text": "还需选 %d 株初始植物" % (DRAFT_PICK_COUNT - selected_plants.size())}
	var t := get_trait(trait_id)
	var rebate := calc_draft_rebate(selected_plants)
	var diff_sun := int(DifficultyConfig.get_tier(diff_id).get("sun_bonus", 0))
	var sun_eff := float((t.get("stat_mods", {}) as Dictionary).get("sun_efficiency", 0.0))
	var start_sun := maxi(50, int(round(150.0 * (1.0 + sun_eff)))) + int(t.get("starting_sun_bonus", 0)) + int(rebate["sun_bonus"]) + diff_sun
	var has_prod := false
	var has_atk := false
	var min_cost := 999
	for pid_v in selected_plants:
		var pd: PlantData = dr.call("get_plant", str(pid_v)) as PlantData if dr else null
		if pd == null:
			continue
		if "producer" in pd.tags:
			has_prod = true
		if pd.plant_type in ["attacker", "trap"]:
			has_atk = true
		min_cost = mini(min_cost, pd.sun_cost)
	if min_cost > start_sun:
		return {"level": "danger", "color": Color(1.0, 0.42, 0.36), "text": "🔴 费用过高：最低 %d☀ > 开局 %d☀" % [min_cost, start_sun]}
	if not has_atk:
		return {"level": "danger", "color": Color(1.0, 0.48, 0.36), "text": "🔴 缺输出：未带攻击植物"}
	if not has_prod and trait_id != "warlord":
		return {"level": "warn", "color": Color(1.0, 0.84, 0.32), "text": "🟡 缺产阳：前期仅靠天降阳光"}
	return {"level": "good", "color": Color(0.55, 0.96, 0.48), "text": "🟢 均衡起手 · 预计开局 %d☀" % start_sun}


static func resolve_display_name(brain_id: String, hero_id: String = "", dr: Node = null) -> String:
	if brain_id != "":
		var bt := get_trait(brain_id)
		if not bt.is_empty():
			return str(bt["name"])
	if dr != null and hero_id != "":
		var hr: Resource = dr.call("get_hero", hero_id) as Resource
		if hr != null:
			return str(hr.get("hero_name"))
	if hero_id != "":
		var bt2 := get_trait(hero_id)
		if not bt2.is_empty():
			return str(bt2["name"])
	return "经典园丁"
