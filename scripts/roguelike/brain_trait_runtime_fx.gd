extends RefCounted
class_name BrainTraitRuntimeFx

## 大脑倾向运行时特效、孢子发射与 HUD 摘要构建助手（供 BrainTraitRuntime 委派，严守 <=300 行）


static func fire_hyper_spore(gm: Node, origin: Vector2) -> void:
	if gm == null or gm.get_tree() == null:
		return
	var target: Node2D = null
	var min_x := 99999.0
	for z_v in gm.get_tree().get_nodes_in_group("zombies"):
		var z := z_v as Node2D
		if z != null and is_instance_valid(z) and bool(z.get("is_active")) and z.position.x < min_x:
			min_x = z.position.x
			target = z
	var ps := load("res://scenes/projectile/pea.tscn") as PackedScene
	if target == null or ps == null:
		return
	var pea := ps.instantiate() as ProjectileBase
	pea.position = origin + Vector2(18, -12)
	pea.damage = 35.0 * (1.0 + float(StatPipeline.get_total_stats()["damage_pct"])) * BrainTraitService.get_global_damage_mult()
	pea.max_travel = 1400.0
	pea.set_focus_target(target, target.position)
	pea.modulate = Color(0.84, 0.56, 1.0, 1.0)
	gm.add_child(pea)
	Sfx.play("shoot_spore", 0.10, -4.0)


static func apply_maso_pulse(tree: SceneTree) -> void:
	if tree == null:
		return
	for z_v in tree.get_nodes_in_group("zombies"):
		var z := z_v as Node2D
		if z != null and is_instance_valid(z) and bool(z.get("is_active")):
			z.position.x = minf(1220.0, z.position.x + 65.0)
			z.call("take_damage", 60.0, "normal")


static func handle_crit_hit(rt: Node, gm: Node, zombie: Node) -> void:
	if randf() >= 0.06 or rt == null:
		return
	var rd := rt.get_tree().root.get_node_or_null("RunData") if rt.get_tree() else null
	var z2d := zombie as Node2D
	var wg := int(rt.get("gambler_wave_gold"))
	var ws := int(rt.get("gambler_wave_sun"))
	if randf() < 0.5 and wg < 18 and rd != null:
		rt.set("gambler_wave_gold", wg + 3); rd.call("add_gold", 3)
		if z2d != null and gm != null:
			FeedbackFX.spawn_floating_text(gm, z2d.position + Vector2(0, -60), "+3G 赌运!", Color(1.0, 0.86, 0.25), 14)
	elif ws < 50:
		rt.set("gambler_wave_sun", ws + 10); EventBus.sun_collected.emit(10)
		if z2d != null and gm != null:
			FeedbackFX.spawn_floating_text(gm, z2d.position + Vector2(0, -60), "+10☀ 赌运!", Color(1.0, 0.92, 0.35), 14)


static func handle_tactical_overclock(tree: SceneTree, plant: Node) -> void:
	if plant == null or not is_instance_valid(plant):
		return
	var now := BattleClock.now_ms()
	plant.set_meta("oc_until_ms", now + 3500); plant.set_meta("last_moved_ms", now)
	var p2d := plant as Node2D
	if p2d != null and tree != null:
		for z_v in tree.get_nodes_in_group("zombies"):
			var z := z_v as Node2D
			if z != null and is_instance_valid(z) and bool(z.get("is_active")) and z.position.distance_to(p2d.position) <= 95.0:
				z.position.x = minf(1220.0, z.position.x + 36.0)
		if p2d.get_parent() != null:
			FeedbackFX.spawn_floating_text(p2d.get_parent(), p2d.position + Vector2(0, -40), "⚡超频 3.5s!", Color(0.32, 0.96, 0.90), 15)


static func handle_masochist_bitten(rt: Node, gm: Node, plant: Node, amount: float, attacker: Node) -> void:
	if rt == null or plant == null or not is_instance_valid(plant):
		return
	var thorns := float(plant.get("max_effective_health")) * 0.05
	var p2d := plant as Node2D
	if attacker != null and is_instance_valid(attacker) and bool(attacker.get("is_active")):
		attacker.call("take_damage", thorns, "normal")
	if p2d != null and rt.get_tree() != null:
		for z_v in rt.get_tree().get_nodes_in_group("zombies"):
			var z := z_v as Node2D
			if z != null and z != attacker and is_instance_valid(z) and bool(z.get("is_active")) and z.position.distance_to(p2d.position) <= 72.0:
				z.call("take_damage", thorns, "normal")
	var acc := float(rt.get("maso_dmg_acc")) + amount
	var stacks := int(rt.get("maso_stacks"))
	while acc >= 250.0:
		acc -= 250.0
		stacks = mini(8, stacks + 1)
		reduce_all_card_cooldowns(gm, 0.8)
		if p2d != null and p2d.get_parent() != null:
			FeedbackFX.spawn_floating_text(p2d.get_parent(), p2d.position + Vector2(0, -42), "痛觉充能 %d/8!" % stacks, Color(1.0, 0.56, 0.34), 14)
	rt.set("maso_dmg_acc", acc); rt.set("maso_stacks", stacks)


static func handle_masochist_plant_died(rt: Node, plant: Node) -> void:
	if rt == null or plant == null or not is_instance_valid(plant):
		return
	var pd := plant.get("plant_data") as PlantData
	if pd == null or not ("defender" in pd.tags):
		return
	var stacks := mini(8, int(rt.get("maso_stacks")) + 2)
	rt.set("maso_stacks", stacks)
	var p2d := plant as Node2D
	if p2d != null and p2d.get_parent() != null:
		FeedbackFX.spawn_floating_text(p2d.get_parent(), p2d.position + Vector2(0, -40), "痛觉激涌 +2 (%d/8)!" % stacks, Color(1.0, 0.56, 0.34), 14)


static func handle_tactician_action(tree: SceneTree, gm: Node, action: String, plant: Node) -> void:
	if action == "glove_drop":
		handle_tactical_overclock(tree, plant)
	elif action == "focus" and gm != null and gm.get("grid_manager") != null:
		var now := BattleClock.now_ms()
		for pv in (gm.get("grid_manager") as Node).call("get_all_plants"):
			var p := pv as Node
			if p != null and is_instance_valid(p):
				var cur := int(p.get_meta("last_moved_ms", now))
				p.set_meta("last_moved_ms", mini(now, cur + 15000))


static func grant_gambler_power_tile(grid: Node) -> void:
	if grid == null:
		return
	var cands: Array = []
	for r in range(GridManager.ROWS):
		for c in range(1, 6):
			var cell := grid.call("get_cell", r, c) as Cell
			if cell != null and cell.terrain_type == TerrainRule.TerrainType.GRASS and not cell.is_occupied:
				cands.append(cell)
	if not cands.is_empty():
		(cands[randi() % cands.size()] as Cell).set_terrain_type(TerrainRule.TerrainType.POWER_TILE)


static func reduce_all_card_cooldowns(gm: Node, sec: float) -> void:
	var hud := gm.get("hud") as Node if gm else null
	var cards: Variant = hud.get("plant_cards") if hud else null
	if not (cards is Array):
		return
	for c_v in (cards as Array):
		var c := c_v as Node
		if c != null and is_instance_valid(c) and bool(c.get("is_on_cooldown")):
			c.set("cooldown_remaining", maxf(0.05, float(c.get("cooldown_remaining")) - sec))


static func draw_overlay(canvas: CanvasItem, rt: Node, pulse: float) -> void:
	var brain_id := str(rt.get("brain_id"))
	var gm: Node = rt.get("game_manager") as Node
	if brain_id == "ocd" and gm != null and gm.get("grid_manager") != null:
		var grid := gm.get("grid_manager") as Node
		var ocd_grace: Dictionary = rt.get("ocd_grace") as Dictionary
		var a := 0.55 + 0.30 * sin(pulse)
		for gp_v in ocd_grace:
			var gp: Vector2i = gp_v
			if gp.y == 2:
				continue
			var wpos: Vector2 = grid.call("grid_to_world", 4 - gp.y, gp.x)
			canvas.draw_rect(Rect2(wpos - Vector2(44, 50), Vector2(88, 100)), Color(1.0, 0.86, 0.25, a), false, 3.0)
	elif brain_id == "bipolar":
		var st := str(rt.get("bipolar_stance"))
		var col := Color(0.32, 0.72, 1.0, 0.35) if st == "blue" else Color(1.0, 0.28, 0.22, 0.40 + 0.12 * sin(pulse))
		canvas.draw_rect(Rect2(4, 4, 1272, 712), col, false, 6.0)


static func build_hud_summary(rt: Node) -> Dictionary:
	var brain_id := str(rt.get("brain_id"))
	var t := BrainTraitCatalog.get_trait(brain_id)
	if t.is_empty():
		return {}
	var status := str(t["summary"])
	var gm: Node = rt.get("game_manager") as Node
	var tree := rt.get_tree()
	var rd := tree.root.get_node_or_null("RunData") if tree else null
	var bs: Dictionary = rd.get("brain_state") if rd and rd.get("brain_state") is Dictionary else {}
	match brain_id:
		"ocd":
			var perm := int(bs.get("ocd_perm", 0))
			var grace: Dictionary = rt.get("ocd_grace") as Dictionary
			var tilt := float(rt.get("ocd_tilt_timer"))
			var state_s := "焦躁-10%速" if tilt > 0.0 else ("待配对 %d格" % grace.size() if not grace.is_empty() else "对称中 %.0fs" % float(rt.get("ocd_tick_timer")))
			status = "秩序 %d/8层 · 永久 %d/10 · %s" % [int(rt.get("ocd_stacks")), perm, state_s]
		"minimalist":
			var gm_grid := gm.get("grid_manager") as Node if gm else null
			var cnt := 0
			if gm_grid != null:
				for pv in gm_grid.call("get_all_plants"):
					if not CarrierHelper.is_carrier_plant(pv as Node):
						cnt += 1
			status = "在场 %d/12 株%s" % [cnt, " · 暴击+12%生效" if cnt <= 8 else ""]
		"miser":
			var s_n := int(gm.get("current_sun")) if gm else 0
			var stacks := mini(8, int(floor(float(maxi(0, s_n)) / 100.0)))
			var capped := (1.0 + float(stacks) * 0.045) * BuildCombatEngine.get_live_damage_mult(rd) > StatPipeline.MISER_SOLAR_DAMAGE_CAP + 0.0001
			status = "囤阳增伤 +%.1f%% (上限36%%)%s%s" % [float(stacks) * 4.5, " · 共鸣封顶1.9×" if capped else "", " · 萎靡中" if float(rt.get("miser_ache_timer")) > 0.0 else ""]
		"hyperactive":
			status = "多动 %d/8层 · %s" % [int(rt.get("hyper_stacks")), "走神中!" if float(rt.get("hyper_idle_timer")) >= 6.0 else "连击蓄能 %d/4" % (int(rt.get("hyper_actions")) % 4)]
		"masochist":
			status = "痛觉 %d/8层 (%d/250) · 卖血永久 %d/3" % [int(rt.get("maso_stacks")), int(float(rt.get("maso_dmg_acc"))), int(bs.get("maso_life_procs", 0))]
		"bipolar":
			var st := str(rt.get("bipolar_stance"))
			var dwell := float(rt.get("bipolar_blue_dwell"))
			var dwell_s := "已蓄能+25☀" if (st == "blue" and dwell >= 4.0) else ("蓄能 %.1f/4s" % dwell if st == "blue" else "红态爆发中")
			status = "%s · %s" % ["【蓝态·蓄能】" if st == "blue" else "【红态·爆发】", dwell_s]
	var cd := float(rt.get("bipolar_cd"))
	var st_now := str(rt.get("bipolar_stance"))
	return {
		"title": str(t["name"]), "status": status, "color": t["accent"],
		"show_stance_btn": brain_id == "bipolar",
		"stance_btn_text": ("[R] 切红态" if st_now == "blue" else "[R] 切蓝态") if cd <= 0.05 else "冷却 %.0fs" % ceilf(cd),
		"stance_cd": cd,
	}
