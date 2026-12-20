extends RefCounted
class_name EndingRouteCatalog

## 结局饰品与异界终局静态路由目录（零 Autoload 静态引用）
## 新增结局饰品时只需在此补充 ROUTES 条目、对应 .tres 与奇遇事件即可。

const ACT4_LAYERS := 5
const FIRE_PLANT_IDS: Array[String] = ["torchwood", "jalapeno", "cherry_bomb"]
const PIERCE_PLANT_IDS: Array[String] = ["fume_shroom", "gloom_shroom", "cattail", "spikeweed"]
const PULT_PLANT_IDS: Array[String] = ["cabbage_pult", "kernel_pult", "melon_pult", "winter_melon"]

const ROUTES := {
	"spider_egg": {
		"route_id": "spider_egg", "item_id": "ending_spider_egg", "slot": "act3_replace",
		"name": "玄丝蛛卵", "ending_title": "焚丝破茧", "ending_desc": "踏入盘丝洞幽谷并击破强化版盘丝蛛母",
		"act_name": "第 III 幕 · 盘丝洞幽谷", "act_subtitle": "洞窟无天空阳光且蛛网四布，击败盘丝蛛母",
		"bg_path": "res://assets/backgrounds/lawn_pansidong.jpg",
		"ambient_tint": Color(0.95, 0.92, 1.04, 1.0), "accent_color": Color(0.76, 0.42, 0.98, 1.0),
		"bgm_id": "world_pansidong", "boss_bgm_id": "world_west_boss",
		"presets": ["pansidong_cavern"],
		"zombie_pool_tags": ["common", "pansidong"], "forced_night": false, "forced_no_sky_sun": true,
		"exp_mult": 1.35, "boss_id": "pansidong_queen", "boss_name": "盘丝蛛母 · 幽谷主母",
		"boss_variant_id": "a2_spider_queen", "boss_skill_config_path": "res://resources/boss/a3_spider_queen_ending.tres",
		"boss_portrait_path": "res://assets/ui/bosses/a2_spider_queen.png",
		"boss_hp_mult": 5.2, "boss_affix": "giant", "boss_guard": "pansidong_guard",
		"boss_escorts": ["pansidong_spiderling", "pansidong_webber", "pansidong_shaman"],
		"boss_tip": "无天阳洞窟！旗帜波会布下减速千丝网（火焰/爆破可焚毁），火焰与菌菇伤害 +18%。",
		"boss_taunt": "玄丝已织满幽谷穹顶！\n没有阳光也没有退路——盘丝蛛母 会将你的防线缠成永恒蛛茧！",
		"ending_epilogue": "最后一缕玄丝化为余烬，地底蛛巢终于重见天光。",
		"icon_path": "res://assets/items/ending/ending_spider_egg.png",
		"effect_summary": "禁天阳（禁天阳大脑改涨价15%）· 脑细胞 +35% · 菌菇/火焰伤 +18%",
	},
	"bone_banner": {
		"route_id": "bone_banner", "item_id": "ending_bone_banner", "slot": "act3_replace",
		"name": "白骨令旗", "ending_title": "碎骨镇魂", "ending_desc": "踏入白骨岭荒冢并击溃强化版白骨旗主",
		"act_name": "第 III 幕 · 白骨岭荒冢", "act_subtitle": "永夜多墓碑且骷髅成潮，斩落白骨战旗",
		"bg_path": "res://assets/backgrounds/lawn_baiguling.jpg",
		"ambient_tint": Color(0.84, 0.92, 1.02, 1.0), "accent_color": Color(0.36, 0.96, 0.98, 1.0),
		"bgm_id": "world_baiguling", "boss_bgm_id": "world_west_boss",
		"presets": ["baiguling_ridge"],
		"zombie_pool_tags": ["common", "baiguling", "mist_night", "frostbite_cave"], "forced_night": true, "forced_no_sky_sun": false,
		"extra_graves": 2, "heal_cost_mult": 1.25, "exp_mult": 1.0,
		"boss_id": "baiguling_banner", "boss_name": "白骨旗主 · 镇魂",
		"boss_variant_id": "a3_baiguling_marshal", "boss_skill_config_path": "res://resources/boss/a3_baiguling_ending.tres",
		"boss_portrait_path": "res://assets/ui/bosses/a3_baiguling_marshal.png",
		"boss_hp_mult": 32.0, "boss_speed_mult": 0.82, "boss_affix": "giant", "boss_guard": "baiguling_skull",
		"boss_escorts": ["baiguling_skull", "night_sprinter", "football"],
		"boss_tip": "永夜墓冢起尸！旗帜波会自墓碑钻出白骨骷髅，爆破与穿透伤害 +20%。",
		"boss_taunt": "青白鬼火已点亮千冢！\n随本帅的白骨战旗起阵——让每一座墓碑都涌出不灭骷髅！",
		"ending_epilogue": "青白鬼火随断旗熄灭，荒冢千骨重归长眠。",
		"icon_path": "res://assets/items/ending/ending_bone_banner.png",
		"effect_summary": "每战 +2 墓碑 · 回血费 +25% · 爆破/穿透伤 +20% · 击杀 +2G（上限24/战）",
	},
	"scorch_tile": {
		"route_id": "scorch_tile", "item_id": "ending_scorch_tile", "slot": "act4_append",
		"name": "焦黑瓦片", "ending_title": "屋顶守望者", "ending_desc": "击破第 III 幕后再登 5 层月夜终顶决战",
		"act_name": "第 IV 幕 · 月夜终顶", "act_subtitle": "追加 5 层屋顶决战 · 瓦上终极对决",
		"bg_path": "res://assets/backgrounds/lawn_roof_night.jpg",
		"ambient_tint": Color(0.92, 0.90, 1.02, 1.0), "accent_color": Color(1.0, 0.50, 0.22, 1.0),
		"bgm_id": "twilight_terror", "boss_bgm_id": "world_rainforest_boss",
		"presets": ["scorch_roof"],
		"zombie_pool_tags": ["common", "mist_night", "frostbite_cave"], "forced_night": true, "forced_no_sky_sun": false,
		"enemy_hp_mult": 1.12, "prep_delay_reduction": 1.0,
		"boss_id": "gargantuar", "boss_name": "焦顶焚夜霸主",
		"boss_variant_id": "a4_scorch_overlord", "boss_skill_config_path": "res://resources/boss/a4_scorch_overlord.tres",
		"boss_portrait_path": "res://assets/ui/bosses/a3_gargantuar_king.png",
		"boss_hp_mult": 3.4, "boss_speed_mult": 1.0, "boss_affix": "giant", "boss_guard": "night_sprinter",
		"boss_escorts": ["catapult", "football", "screendoor"],
		"boss_tip": "月夜屋顶终极加赛！开局自带 2 格余烬砖，旗帜波落下烈焰余烬雨（保护伞可挡！），投掷伤 +15%。",
		"boss_taunt": "屋脊已在烈焰中颤栗！\n焦顶焚夜霸主 将降下焚瓦陨星——这是家园之巅的最后一战！",
		"ending_epilogue": "晨曦破开焦烟洒向瓦面，你守住了家园最高处。",
		"icon_path": "res://assets/items/ending/ending_scorch_tile.png",
		"effect_summary": "敌血 +12% · 首波 -1.0s · 投掷伤 +15% · 精英额外 +1 张 2阶卡 · 开启第IV幕",
	},
}


static func get_route_def(route_id: String) -> Dictionary:
	return (ROUTES[route_id] as Dictionary).duplicate(true) if ROUTES.has(route_id) else {}


static func is_ending_item(it: ItemData) -> bool:
	return it != null and it.ending_route_id != ""


static func get_layers_for_act(act_index: int) -> int:
	return ACT4_LAYERS if act_index >= 4 else BalanceCurveService.LAYERS_PER_ACT


static func get_total_floors(max_acts: int) -> int:
	if max_acts >= 4:
		return 3 * BalanceCurveService.LAYERS_PER_ACT + ACT4_LAYERS
	return maxi(1, max_acts) * BalanceCurveService.LAYERS_PER_ACT


static func get_global_floor(act_index: int, layer: int) -> int:
	if act_index <= 3:
		return (act_index - 1) * BalanceCurveService.LAYERS_PER_ACT + layer
	return 3 * BalanceCurveService.LAYERS_PER_ACT + layer


static func merge_route_into_act(act_index: int, base_cfg: Dictionary, route_id: String) -> Dictionary:
	var out := base_cfg.duplicate(true)
	if route_id == "" or not ROUTES.has(route_id):
		return out
	var def := ROUTES[route_id] as Dictionary
	out["act"] = act_index
	out["ending_route_id"] = route_id
	out["short"] = "第IV幕" if act_index >= 4 else "第III幕"
	out["name"] = str(def["act_name"])
	out["subtitle"] = str(def["act_subtitle"])
	out["bg_path"] = str(def["bg_path"])
	out["ambient_tint"] = def["ambient_tint"]
	out["accent_color"] = def["accent_color"]
	out["presets"] = (def["presets"] as Array).duplicate()
	out["zombie_pool_tags"] = (def["zombie_pool_tags"] as Array).duplicate()
	out["forced_night"] = bool(def.get("forced_night", false))
	out["forced_no_sky_sun"] = bool(def.get("forced_no_sky_sun", false))
	for k in ["bgm_id", "boss_bgm_id", "boss_id", "boss_name", "boss_variant_id", "boss_skill_config_path", "boss_portrait_path", "boss_hp_mult", "boss_speed_mult", "boss_affix", "boss_guard", "boss_escorts", "boss_tip", "boss_taunt", "ending_epilogue"]:
		if def.has(k):
			out[k] = (def[k] as Array).duplicate() if def[k] is Array else def[k]
	if act_index >= 4:
		out["hp_mult"] = 1.38
		out["speed_mult"] = 1.07
		out["budget_mult"] = 1.36
		out["dmg_mult"] = 2.85
		out["gold_mult"] = 1.70
		out["exp_mult"] = 1.75
	return out


static func _rd_ref(run_data: Node = null) -> Node:
	if run_data != null:
		return run_data
	var ml := Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("RunData") if ml else null


static func get_owned_routes(rd: Node = null, slot_filter: String = "") -> Array[String]:
	var r := _rd_ref(rd)
	var out: Array[String] = []
	if r == null:
		return out
	var owned_v: Variant = r.get("owned_items")
	if not (owned_v is Array):
		return out
	var owned := owned_v as Array
	for rid in ROUTES:
		var def := ROUTES[rid] as Dictionary
		if slot_filter != "" and str(def.get("slot", "")) != slot_filter:
			continue
		if str(def.get("item_id", "")) in owned:
			out.append(str(rid))
	return out


static func get_active_route_for_slot(slot_name: String, rd: Node = null) -> String:
	var r := _rd_ref(rd)
	var owned := get_owned_routes(r, slot_name)
	if owned.is_empty():
		return ""
	var key := "chosen_act3_ending" if slot_name == "act3_replace" else "chosen_act4_ending"
	var chosen := str(RunModifierHelper.get_mods(r).get(key, ""))
	return chosen if (chosen != "" and (chosen in owned)) else owned[0]


static func resolve_act_override(act_index: int, base_cfg: Dictionary, rd: Node = null) -> Dictionary:
	var rid := ""
	if act_index == 3:
		rid = get_active_route_for_slot("act3_replace", rd)
	elif act_index >= 4:
		rid = get_active_route_for_slot("act4_append", rd)
		if rid == "":
			rid = "scorch_tile"
	return merge_route_into_act(act_index, base_cfg, rid)


static func get_boss_variant_override(act_index: int, rd: Node = null) -> Dictionary:
	var ov := resolve_act_override(act_index, {}, rd)
	if not ov.has("ending_route_id"):
		return {}
	var out: Dictionary = {}
	for k in ["boss_id", "boss_name", "boss_variant_id", "boss_skill_config_path", "boss_portrait_path", "boss_hp_mult", "boss_speed_mult", "boss_affix", "boss_guard", "boss_escorts", "boss_tip", "boss_taunt"]:
		if ov.has(k):
			out["variant_id" if k == "boss_variant_id" else ("portrait_path" if k == "boss_portrait_path" else k)] = ov[k]
	return out


static func get_plant_damage_mult(pd: PlantData, rd: Node = null) -> float:
	if pd == null:
		return 1.0
	var owned := get_owned_routes(rd)
	if owned.is_empty():
		return 1.0
	var mult := 1.0
	if "spider_egg" in owned and (("mushroom" in pd.tags) or (pd.plant_id in FIRE_PLANT_IDS)):
		mult *= 1.18
	if "bone_banner" in owned and (("bomber" in pd.tags) or (pd.plant_id in PIERCE_PLANT_IDS)):
		mult *= 1.20
	if "scorch_tile" in owned and (pd.plant_id in PULT_PLANT_IDS):
		mult *= 1.15
	return mult
