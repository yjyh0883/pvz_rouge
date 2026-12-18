extends RefCounted
class_name DuoSynergyService

## 首批 3 组跨流派双核共振芯片与战斗联动（零 Autoload 静态引用）

const DUOS := [
	{
		"id": "duo_garlic_vortex", "title": "大蒜漩涡", "arch_name": "堡垒×控制",
		"pair": ["fortress", "control"],
		"stat_label": "大蒜改道僵尸时定身 1.1s，并施加 4.5s +25% 易伤",
	},
	{
		"id": "duo_prism_refract", "title": "棱镜折射", "arch_name": "控制×弹幕",
		"pair": ["control", "barrage"],
		"stat_label": "暴击或穿透弹道命中定身目标时，向相邻上下行各 1 敌折射 55% 冰伤",
	},
	{
		"id": "duo_thermal_shock", "title": "热胀冷缩", "arch_name": "寒冰×灰烬",
		"pair": ["control", "ash"], "tag_pair": ["frost", "bomber"],
		"stat_label": "炎爆/范围灰烬命中受控敌人时，追加 12% 最大血甲冰伤（Boss 4% 上限 1200；单目标 4s 冷却）",
	},
]


static func _tree() -> SceneTree:
	var ml := Engine.get_main_loop()
	return ml as SceneTree if ml is SceneTree else null


static func _rd(run_data: Node = null) -> Node:
	if run_data != null:
		return run_data
	var t := _tree()
	return t.root.get_node_or_null("RunData") if t else null


static func _side_met(arch_id: String, tag_override: String, deck: Array, tags: Dictionary, spec: String) -> bool:
	if spec == arch_id:
		return true
	if tag_override != "" and int(tags.get(tag_override, 0)) >= 2:
		return true
	var a: Dictionary = BuildArchetypeService.ARCHETYPES.get(arch_id, {}) as Dictionary
	for tg in (a.get("core_tags", []) as Array):
		if int(tags.get(str(tg), 0)) >= 2:
			return true
	var cores: Array = a.get("core_plants", []) as Array
	var hits := 0
	for s in deck:
		if str((s as Dictionary).get("plant_id", "")) in cores:
			hits += 1
	return hits >= 2


static func get_all_duos() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for d in DUOS: out.append((d as Dictionary).duplicate(true))
	for ed in DuoSynergyEffects.EXTRA_DUOS: out.append((ed as Dictionary).duplicate(true))
	for ed: Dictionary in DuoSynergyEffectsExt.EXTRA_DUOS: out.append(ed.duplicate(true))
	return out


static func get_lab_catalog(rd: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for d in get_all_duos():
		var did := str(d["id"])
		if rd != null and RunModifierHelper.has_duo(rd, did): continue
		var c := d.duplicate(true)
		c["eligible"] = is_duo_eligible(rd, did) if rd != null else false
		var p_mult := RunModifierHelper.get_shop_price_mult(rd) if rd != null else 1.0
		c["price"] = maxi(5, int(round(float(c.get("lab_cost", 135)) * p_mult / 5.0)) * 5)
		out.append(c)
	return out


static func is_duo_eligible(run_data: Node, duo_id: String) -> bool:
	var rd := _rd(run_data)
	if rd == null or RunModifierHelper.has_duo(rd, duo_id):
		return false
	var def := {}
	for d_v in get_all_duos():
		if str((d_v as Dictionary)["id"]) == duo_id:
			def = d_v as Dictionary; break
	if def.is_empty():
		return false
	var deck: Array = rd.call("get_battle_deck") if rd.has_method("get_battle_deck") else (rd.get("deck") as Array if rd.get("deck") is Array else [])
	var items: Array = rd.get("owned_items") as Array if rd.get("owned_items") is Array else []
	var tags := StatPipeline.get_tag_counts(deck, items)
	var spec := RunModifierHelper.get_specialty_id(rd)
	var pair: Array = def["pair"] as Array
	var tpair: Array = def.get("tag_pair", ["", ""]) as Array
	return _side_met(str(pair[0]), str(tpair[0]), deck, tags, spec) and _side_met(str(pair[1]), str(tpair[1]), deck, tags, spec)


static func roll_eligible_duo(run_data: Node, rng: RandomNumberGenerator = null) -> Dictionary:
	var rd := _rd(run_data)
	if rd == null:
		return {}
	var cands: Array[Dictionary] = []
	for d_v in get_all_duos():
		var d := d_v as Dictionary
		if is_duo_eligible(rd, str(d["id"])):
			var c := d.duplicate(true)
			c["kind"] = "duo"; c["rarity"] = "duo"; c["stat"] = "duo"; c["val"] = 1.0
			cands.append(c)
	if cands.is_empty():
		return {}
	var r := rng if rng != null else RunRngService.next_for_run(rd, "duo_chip")
	return cands[r.randi() % cands.size()]


static func on_garlic_divert(zb: Node, parent: Node) -> void:
	DuoSynergyEffects.on_thorn_proc(zb, parent)
	if zb == null or not is_instance_valid(zb) or not RunModifierHelper.has_duo(_rd(), "duo_garlic_vortex"):
		return
	BuildCombatEngine.apply_stun_to_zombie(zb, 1.1, "garlic_vortex")
	zb.set_meta("garlic_vuln_until", maxi(int(zb.get_meta("garlic_vuln_until", 0)), BattleClock.now_ms() + 4500))
	zb.set_meta("garlic_vuln_mult", 1.25)
	var z2d := zb as Node2D
	if parent != null and z2d != null and not (zb.has_method("is_hidden_in_fog") and bool(zb.call("is_hidden_in_fog"))):
		FeedbackFX.spawn_ring_burst(parent, z2d.position, Color(0.58, 0.96, 0.84, 0.85), 68.0, 0.24)


static func on_projectile_hit(proj: Node, zombie: Node2D, final_dmg: float, is_crit: bool) -> void:
	DuoSynergyEffects.on_projectile_hit(proj, zombie, is_crit, final_dmg)
	if proj == null or zombie == null or not is_instance_valid(zombie):
		return
	if not RunModifierHelper.has_duo(_rd(), "duo_prism_refract"):
		return
	if not (is_crit or int(proj.get("pierce_remaining")) > 0) or not bool(zombie.get("is_stunned")):
		return
	var t := _tree()
	if t == null:
		return
	var cur_row := int(zombie.call("get_row")) if zombie.has_method("get_row") else int(zombie.get("row"))
	var rows_cap := 5
	for target_row in [cur_row - 1, cur_row + 1]:
		if target_row < 0 or target_row >= rows_cap:
			continue
		var best: Node2D = null; var best_d := 220.0
		for zv in ZombieSpatialCache.get_in_row(t, target_row):
			var z := zv as Node2D
			if z != null and is_instance_valid(z) and z != zombie and bool(z.get("is_active")):
				var zr := int(z.call("get_row")) if z.has_method("get_row") else int(z.get("row"))
				var d := z.position.distance_to(zombie.position)
				if zr == target_row and d <= best_d:
					best_d = d; best = z
		if best != null:
			best.call("take_damage", final_dmg * 0.55, "ice")
			if proj.get_parent() and not (best.has_method("is_hidden_in_fog") and bool(best.call("is_hidden_in_fog"))):
				FeedbackFX.spawn_hit_spark(proj.get_parent(), best.position + Vector2(0, -16), Color(0.55, 0.94, 1.0))


static func on_ash_detonate(plant: Node, gm: Node, mode: String, base_range: float) -> void:
	DuoSynergyEffects.on_ash_detonate()
	if mode == "global_freeze" or not RunModifierHelper.has_duo(_rd(), "duo_thermal_shock"):
		return
	var t := _tree()
	if t == null:
		return
	var p2d := plant as Node2D
	var wpos := p2d.position if p2d != null else Vector2.ZERO
	var gp: Variant = plant.get("grid_pos") if plant != null else Vector2i.ZERO
	var row_i := int((gp as Vector2i).y) if gp is Vector2i else 0
	var now_ms := BattleClock.now_ms()
	var pnode := plant.get_parent() if plant != null else gm
	var z_list: Array = ZombieSpatialCache.get_in_row(t, row_i) if mode == "row_flame" else ZombieSpatialCache.get_all(t)
	for zv in z_list:
		var z := zv as Node2D
		if z == null or not is_instance_valid(z) or not bool(z.get("is_active")):
			continue
		if not (bool(z.get("is_slowed")) or bool(z.get("is_stunned"))):
			continue
		var in_zone := (z.has_method("get_row") and int(z.call("get_row")) == row_i) if mode == "row_flame" else (z.position.distance_to(wpos) <= base_range)
		if not in_zone:
			continue
		if now_ms - int(z.get_meta("thermal_icd_ms", -99999)) < 4000:
			continue
		z.set_meta("thermal_icd_ms", now_ms)
		var zd := z.get("zombie_data") as Resource
		var chp := maxf(1.0, float(z.get("custom_hp_mult")))
		var max_ehp := (float(zd.get("max_health")) + float(zd.get("armor_health"))) * chp if zd != null else (float(z.get("current_health")) + float(z.get("current_armor_health")))
		var dmg := minf(1200.0, max_ehp * 0.04) if bool(z.get("is_boss")) else max_ehp * 0.12
		z.call("take_damage", maxf(1.0, dmg), "ice")
		if pnode != null and not (z.has_method("is_hidden_in_fog") and bool(z.call("is_hidden_in_fog"))):
			FeedbackFX.spawn_ring_burst(pnode, z.position, Color(0.55, 0.90, 1.0, 0.88), 58.0, 0.24)
