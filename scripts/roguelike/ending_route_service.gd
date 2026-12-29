extends RefCounted
class_name EndingRouteService

## 结局饰品与异界终局路由运行时服务（零 Autoload 静态引用）
## 静态数据见 EndingRouteCatalog；本类负责路由判定、多枚择一、战斗词条与事件发奖。

const BONE_KILL_GOLD_PER := 2
const BONE_KILL_GOLD_CAP := 24
const MOD_CHOSEN_ACT3 := "chosen_act3_ending"
const MOD_CHOSEN_ACT4 := "chosen_act4_ending"

static var _bone_gold_this_battle: int = 0


static func _rd(run_data: Node = null) -> Node:
	if run_data != null:
		return run_data
	var ml := Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("RunData") if ml else null


static func is_ending_item(it: ItemData) -> bool:
	return EndingRouteCatalog.is_ending_item(it)


static func get_route_def(route_id: String) -> Dictionary:
	return EndingRouteCatalog.get_route_def(route_id)


static func get_layers_for_act(act_index: int) -> int:
	return EndingRouteCatalog.get_layers_for_act(act_index)


static func get_total_floors(max_acts: int) -> int:
	return EndingRouteCatalog.get_total_floors(max_acts)


static func get_global_floor(act_index: int, layer: int) -> int:
	return EndingRouteCatalog.get_global_floor(act_index, layer)


static func get_owned_routes(rd: Node = null, slot_filter: String = "") -> Array[String]:
	return EndingRouteCatalog.get_owned_routes(rd, slot_filter)


static func has_route(route_id: String, rd: Node = null) -> bool:
	return route_id in get_owned_routes(rd)


static func get_active_route_for_slot(slot_name: String, rd: Node = null) -> String:
	return EndingRouteCatalog.get_active_route_for_slot(slot_name, rd)


static func needs_act_choice(from_act: int, rd: Node = null) -> bool:
	var r := _rd(rd)
	if from_act == 2:
		return get_owned_routes(r, "act3_replace").size() >= 2 and str(RunModifierHelper.get_mods(r).get(MOD_CHOSEN_ACT3, "")) == ""
	if from_act == 3:
		return get_owned_routes(r, "act4_append").size() >= 2 and str(RunModifierHelper.get_mods(r).get(MOD_CHOSEN_ACT4, "")) == ""
	return false


static func get_pending_choices(from_act: int, rd: Node = null) -> Array[Dictionary]:
	var slot := "act3_replace" if from_act == 2 else ("act4_append" if from_act == 3 else "")
	var out: Array[Dictionary] = []
	for rid in get_owned_routes(rd, slot):
		out.append(EndingRouteCatalog.get_route_def(rid))
	return out


static func set_chosen_route(rd: Node, slot_name: String, route_id: String) -> void:
	if rd == null or not EndingRouteCatalog.ROUTES.has(route_id):
		return
	RunModifierHelper.set_mod(rd, MOD_CHOSEN_ACT3 if slot_name == "act3_replace" else MOD_CHOSEN_ACT4, route_id)


static func compute_effective_max_acts(rd: Node = null) -> int:
	return 4 if not get_owned_routes(rd, "act4_append").is_empty() else 3


static func sync_max_acts(rd: Node) -> void:
	if rd != null:
		rd.set("max_acts", compute_effective_max_acts(rd))


static func resolve_act_override(act_index: int, base_cfg: Dictionary, rd: Node = null) -> Dictionary:
	return EndingRouteCatalog.resolve_act_override(act_index, base_cfg, rd)


static func get_boss_variant_override(act_index: int, rd: Node = null) -> Dictionary:
	return EndingRouteCatalog.get_boss_variant_override(act_index, rd)


static func get_enemy_hp_mult(rd: Node = null) -> float:
	return 1.12 if has_route("scorch_tile", rd) else 1.0


static func get_prep_delay_reduction(rd: Node = null) -> float:
	return 1.0 if has_route("scorch_tile", rd) else 0.0


static func get_heal_cost_mult(rd: Node = null) -> float:
	return 1.25 if has_route("bone_banner", rd) else 1.0


static func get_battle_exp_mult(rd: Node = null) -> float:
	return 1.35 if has_route("spider_egg", rd) else 1.0


static func get_plant_damage_mult(pd: PlantData, rd: Node = null) -> float:
	return EndingRouteCatalog.get_plant_damage_mult(pd, rd)


static func apply_battle_start(gm: Node, rd: Node) -> void:
	_bone_gold_this_battle = 0
	if gm == null or rd == null:
		return
	var owned := get_owned_routes(rd)
	if "spider_egg" in owned:
		gm.set("sky_sun_interval", 0.0)
	if "bone_banner" in owned:
		var grid := gm.get("grid_manager") as Node
		var preset := str(gm.get_meta("active_terrain_preset", ""))
		if grid != null and not (preset in ["roof", "pool", "pool_canal"]):
			_place_extra_graves(grid, 2)


static func _place_extra_graves(grid: Node, count: int) -> void:
	var cands: Array[Node] = []
	var cells_v: Variant = grid.get("cells")
	if not (cells_v is Array):
		return
	for c_v in (cells_v as Array):
		var c := c_v as Node
		var gp_v: Variant = c.get("grid_pos") if c != null else null
		if c != null and gp_v is Vector2i and (gp_v as Vector2i).x >= 5 and int(c.get("terrain_type")) == TerrainRule.TerrainType.GRASS and not bool(c.get("is_occupied")) and not bool(c.call("has_carrier")) and not bool(c.call("has_shell")):
			cands.append(c)
	cands.shuffle()
	for i in range(mini(count, cands.size())):
		cands[i].call("set_terrain_type", TerrainRule.TerrainType.GRAVE)


static func on_zombie_killed(gm: Node, zombie: Node, rd: Node) -> void:
	if rd == null or zombie == null or BossControlService.is_non_farm_summon(zombie) or not has_route("bone_banner", rd) or zombie.get("is_boss") == true:
		return
	if _bone_gold_this_battle >= BONE_KILL_GOLD_CAP:
		return
	var gain := mini(BONE_KILL_GOLD_PER, BONE_KILL_GOLD_CAP - _bone_gold_this_battle)
	_bone_gold_this_battle += gain
	rd.call("add_gold", gain)
	if gm != null and zombie is Node2D and DisplayServer.get_name() != "headless":
		FeedbackFX.spawn_floating_text(gm, (zombie as Node2D).position + Vector2(0, -34), "+%dG" % gain, Color(0.96, 0.88, 0.56), 13)


static func on_battle_settled(rd: Node, is_elite: bool) -> String:
	if rd == null or not is_elite or not has_route("scorch_tile", rd):
		return ""
	var rng := RunRngService.next_for_run(rd, "ending_scorch_elite", int(rd.get("current_wave")))
	var pid := MapEventRewardHelper.pick_allowed_plant_id(rd, ["kernel_pult", "cabbage_pult", "melon_pult", "repeater", "snow_pea", "fume_shroom"], rng)
	return "【焦黑瓦片】精英赠礼：%s" % MapEventRewardHelper.try_give_card(rd, pid, 2)


static func apply_ending_choice(rd: Node, ch: Dictionary) -> Dictionary:
	if rd == null:
		return {"summary": "未产生任何变化。", "gained_levels": 0}
	var iid := str(ch.get("item_id", ""))
	var ml := Engine.get_main_loop() as SceneTree
	var dr := ml.root.get_node_or_null("DataRegistry") if ml else null
	var it: ItemData = dr.call("get_item", iid) as ItemData if dr != null else null
	if it == null:
		return {"summary": "未找到对应结局印记。", "gained_levels": 0}
	if iid in (rd.get("owned_items") as Array):
		rd.call("add_gold", 45)
		return {"summary": "已持有【%s】，转为获得 +45G。" % it.item_name, "gained_levels": 0}
	var life_c := int(ch.get("life_cost", 0))
	if life_c > 0 and int(rd.get("run_lives")) - life_c < 1:
		return {"summary": "生命不足，至少需保留 1 点生命。", "gained_levels": 0}
	if life_c > 0:
		rd.set("run_lives", int(rd.get("run_lives")) - life_c)
	var max_pen := int(ch.get("max_lives_penalty", 0))
	if max_pen > 0:
		RunModifierHelper.add_max_lives_penalty(rd, max_pen)
	if ch.has("remove_mower_rows"):
		RunModifierHelper.add_removed_mower_rows(rd, ch["remove_mower_rows"] as Array)
	if it.ending_route_id == "spider_egg" and BrainTraitService.is_sky_sun_disabled(rd):
		RunModifierHelper.set_mod(rd, "shop_price_mult", RunModifierHelper.get_shop_price_mult(rd) * 1.15)
	rd.call("acquire_item", it)
	sync_max_acts(rd)
	var rdef := EndingRouteCatalog.get_route_def(it.ending_route_id)
	return {"summary": "已缔结结局印记【%s】！终局航向：%s（%s）" % [it.item_name, str(rdef.get("act_name", "未知异界")), str(rdef.get("effect_summary", it.description))], "gained_levels": 0}


static func decorate_event_for_run(ev: Dictionary, rd: Node) -> void:
	if rd == null or ev.is_empty():
		return
	var owned_v: Variant = rd.get("owned_items")
	var owned: Array = owned_v if owned_v is Array else []
	var choices_v: Variant = ev.get("choices", [])
	if choices_v is Array:
		for cv in (choices_v as Array):
			if cv is Dictionary and str((cv as Dictionary).get("effect_type", "")) == "grant_ending_item":
				var iid := str((cv as Dictionary).get("item_id", ""))
				if iid != "" and (iid in owned):
					(cv as Dictionary)["disabled"] = true
					(cv as Dictionary)["disabled_reason"] = "已缔结此结局印记"
	if str(ev.get("id", "")) == "ending_omen_spider" and BrainTraitService.is_sky_sun_disabled(rd):
		ev["desc"] = str(ev.get("desc", "")) + "\n（※ 当前大脑已禁天阳，收容改为商店涨价 15%）"


static func resolve_victory_ending(rd: Node) -> Dictionary:
	var owned := get_owned_routes(rd)
	if owned.is_empty():
		return {"is_special": false, "is_true_ending": false, "route_id": "", "title": "胜利 · 三幕家园远征", "bg_path": "res://assets/backgrounds/lawn_day.jpg", "score_bonus": 0, "owned_routes": [], "epilogue": ""}
	var act4 := get_active_route_for_slot("act4_append", rd)
	var primary := act4 if act4 != "" else get_active_route_for_slot("act3_replace", rd)
	var def := EndingRouteCatalog.get_route_def(primary)
	var is_true := owned.size() >= 2
	var e_title := str(def.get("ending_title", "异界凯旋"))
	var epilogue := "裂界尽数封镇，戴夫的草坪在万界之上迎来了真正的黎明。" if is_true else str(def.get("ending_epilogue", ""))
	return {
		"is_special": true, "is_true_ending": is_true, "route_id": primary,
		"title": ("真结局 · 裂界征服者（%s）" % e_title) if is_true else ("结局 · %s" % e_title),
		"bg_path": str(def.get("bg_path", "res://assets/backgrounds/lawn_day.jpg")),
		"score_bonus": 180 if is_true else 90, "owned_routes": owned, "epilogue": epilogue,
	}
