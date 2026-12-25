extends RefCounted
class_name ZombieMechanicTraits

## 9 种新机制僵尸核心调度器（食阳/镜盾/吹叶/喷雾 + 转发避雷/刷漆/清音/搬盆/漩涡；零 Autoload 静态引用）

const SUN_THIEF_CD := 6.5
const SUN_THIEF_STEAL_CAP := 50
const BLOWER_RANGE_PX := 300.0
const BLOWER_PUSH_PX := 150.0
const METAL_ZOMBIE_TRAITS: Array[String] = ["lightning_rod", "cleanser_monk"]


static func on_spawn(zb: ZombieBase) -> void:
	if zb == null or zb.zombie_data == null:
		return
	match zb.zombie_data.trait_id:
		"sun_thief":
			zb.trait_state["siphon_cd"] = 3.2
			zb.trait_state["stolen_sun"] = 0
		"mirror_shield": zb.trait_state["mirror_hits"] = 0
		"leaf_blower": zb.trait_state["blower_detonated"] = false
		"fog_sprayer": ZombieMechanicFx.ensure_mist_cloud(zb)
		"lightning_rod":
			zb.trait_state["hail_blocked"] = false
			zb.trait_state["umbrella_stripped"] = false
			zb.trait_state["storm_buff_timer"] = 0.0
			zb.trait_state["shock_tick"] = 1.0
		"paint_vandal":
			zb.trait_state["paint_timer"] = 0.0
			zb.trait_state["painting_cell"] = null
		"cleanser_monk":
			zb.trait_state["cleanse_cd"] = 3.5
			zb.trait_state["censer_stripped"] = false
		"pot_mover":
			zb.trait_state["lift_timer"] = 0.0
			zb.trait_state["lift_target"] = null
		"whirlpool_diver":
			zb.trait_state["whirlpool_active"] = false
			zb.trait_state["dive_submerged"] = false
			zb.trait_state["dive_timer"] = 3.0
			zb.trait_state["nibble_timer"] = 2.0


static func modify_incoming_damage(zb: ZombieBase, amount: float, damage_type: String) -> Variant:
	if zb == null or zb.zombie_data == null:
		return null
	var tr := zb.zombie_data.trait_id
	if tr == "mirror_shield" and zb.current_armor_health > 0.0:
		if damage_type in ["trap", "burn", "fume", "lob", "spike", "electric", "execute"]:
			return {"armor_dmg": 0.0, "hp_dmg": amount}
		return {"armor_dmg": amount * 0.85, "hp_dmg": 0.0}
	if tr == "lightning_rod" and float(zb.trait_state.get("storm_buff_timer", 0.0)) > 0.0 and damage_type != "execute":
		return {"armor_dmg": amount * 0.5, "hp_dmg": amount * 0.25 if zb.current_armor_health <= 0.0 else 0.0}
	return null


static func on_projectile_hit_check(proj: Node, zb: Node) -> bool:
	if proj == null or zb == null or not is_instance_valid(zb):
		return false
	var zd := zb.get("zombie_data") as ZombieData
	if zd == null:
		return false
	var st: Dictionary = zb.get("trait_state") as Dictionary if zb.get("trait_state") is Dictionary else {}
	if zd.trait_id == "whirlpool_diver" and bool(st.get("dive_submerged", false)):
		var bypass: bool = bool(proj.get("is_lobbed")) or bool(proj.get("is_focused")) or (str(proj.get("damage_type_override")) in ["fume", "electric", "burn"])
		if not bypass:
			return true
	if ZombieAcrobatTraits.try_deflect_projectile(proj, zb) or BiomeEnvCombatHooks.try_dodge_straight_projectile(proj, zb):
		return true
	if zd.trait_id != "mirror_shield" or float(zb.get("current_armor_health")) <= 0.0:
		return false
	if bool(proj.get("is_lobbed")) or float(proj.get("max_travel")) > 0.0 or (str(proj.get("damage_type_override")) in ["fume", "trap", "burn", "spike", "electric"]):
		return false
	var hits := int(st.get("mirror_hits", 0)) + 1
	st["mirror_hits"] = hits
	if hits % 4 != 0:
		ZombieAttackFX.spawn_mirror_glint(zb as ZombieBase, hits)
		return false
	var z2d := zb as Node2D
	var tree := zb.get_tree()
	var grid := tree.get_first_node_in_group("grid_manager") as GridManager if tree != null else null
	if z2d != null and proj.get_parent() != null and grid != null:
		var best_p: Node2D = null
		var best_x := -1.0
		for pv in grid.get_plants_in_row(int(zb.get("row"))):
			var p := pv as Node2D
			if p != null and is_instance_valid(p) and bool(p.get("is_active")) and p.position.x < z2d.position.x and p.position.x > best_x:
				best_x = p.position.x
				best_p = p
		if best_p != null:
			var zb_m := zb as ZombieBase
			if zb_m != null:
				ZombieMechanicAnimHelper.play_cast_pulse(zb_m, Color(0.45, 0.96, 1.0, 0.90), 48.0, 6.0)
				ZombieNewMechVisuals.play_skill(zb_m, "reflect", 0.58)
			ZombieMechanicFx.spawn_reflect_bolt(proj.get_parent(), z2d.position + Vector2(-18, -8), best_p.position)
			if best_p.has_method("take_damage"):
				best_p.call("take_damage", clampf(float(proj.get("damage")) * 0.8, 20.0, 120.0), zb)
	proj.queue_free()
	return true


static func get_projectile_speed_mult(proj: Node) -> float:
	if proj == null or bool(proj.get("is_lobbed")) or bool(proj.get("is_focused")) or float(proj.get("max_travel")) > 0.0:
		return 1.0
	if str(proj.get("damage_type_override")) in ["fume", "electric", "trap"]:
		return 1.0
	var p2d := proj as Node2D
	var tree := proj.get_tree()
	if p2d == null or tree == null:
		return 1.0
	for zv in ZombieSpatialCache.get_in_row(tree, int(proj.get("row"))):
		if not is_instance_valid(zv) or not bool(zv.get("is_active")):
			continue
		var zd := zv.get("zombie_data") as ZombieData
		if zd != null and zd.trait_id == "leaf_blower" and not bool((zv.get("trait_state") as Dictionary).get("blower_detonated", false)):
			var dx := (zv as Node2D).position.x - p2d.position.x
			if dx > 0.0 and dx <= BLOWER_RANGE_PX:
				p2d.position.y += sin(p2d.position.x * 0.08) * 0.45
				return 0.58
	return 1.0


static func on_before_bite(zb: ZombieBase, plant: Node) -> Variant:
	if zb == null or zb.zombie_data == null or plant == null or zb.zombie_data.trait_id != "pot_mover":
		return null
	return ZombieMechanicActions.start_pot_move(zb, plant)


static func process_state(zb: ZombieBase, delta: float) -> Variant:
	if zb == null or zb.zombie_data == null or not zb.is_active:
		return null
	ZombieNewMechVisuals.tick(zb, delta)
	if float(zb.trait_state.get("cleanse_immune_timer", 0.0)) > 0.0:
		zb.trait_state["cleanse_immune_timer"] = maxf(0.0, float(zb.trait_state["cleanse_immune_timer"]) - delta)
	match zb.zombie_data.trait_id:
		"sun_thief": _tick_sun_thief(zb, delta); return false
		"lightning_rod": ZombieMechanicActions.tick_lightning_rod(zb, delta); return false
		"paint_vandal": return ZombieMechanicActions.tick_paint_vandal(zb, delta)
		"cleanser_monk": ZombieMechanicActions.tick_cleanser_monk(zb, delta); return false
		"pot_mover": return ZombieMechanicActions.tick_pot_mover(zb, delta)
		"whirlpool_diver": ZombieMechanicActions.tick_whirlpool_diver(zb, delta); return false
		_: return null


static func adjust_slow_amount(zb: ZombieBase, _amount: float) -> Variant:
	if zb != null and float(zb.trait_state.get("cleanse_immune_timer", 0.0)) > 0.0:
		return 0.0
	return null


static func can_magnet_strip(zb: Node) -> bool:
	if zb == null or not is_instance_valid(zb):
		return false
	var zd := zb.get("zombie_data") as ZombieData
	if zd == null or not (zd.trait_id in METAL_ZOMBIE_TRAITS):
		return false
	var st: Dictionary = zb.get("trait_state") as Dictionary if zb.get("trait_state") is Dictionary else {}
	var key := "umbrella_stripped" if zd.trait_id == "lightning_rod" else "censer_stripped"
	return not bool(st.get(key, false)) and float(zb.get("current_armor_health")) > 0.0


static func try_magnet_strip(zb: ZombieBase) -> bool:
	if not can_magnet_strip(zb):
		return false
	var tr := zb.zombie_data.trait_id
	zb.current_armor_health = 0.0
	zb.armor_broken = true
	if tr == "lightning_rod":
		zb.trait_state["umbrella_stripped"] = true
		ZombieMechanicActions.popup(zb, "夺伞感电!", Color(0.50, 0.92, 1.0))
	elif tr == "cleanser_monk":
		zb.trait_state["censer_stripped"] = true
		ZombieMechanicActions.popup(zb, "沉默香炉!", Color(1.0, 0.86, 0.42))
	ZombieDamageVisuals.sync_damage_state(zb)
	zb._update_health_bar()
	return true


static func on_blover_gust(zb: ZombieBase) -> void:
	if zb == null or zb.zombie_data == null or not zb.is_active:
		return
	if ZombiePansidongTraits.on_blover_gust(zb):
		return
	ZombieAcrobatTraits.on_blover_gust(zb)
	match zb.zombie_data.trait_id:
		"leaf_blower": _detonate_blower(zb)
		"fog_sprayer":
			if ZombieMechanicFx.dispel_cloud_for(zb, 8.0):
				ZombieMechanicActions.popup(zb, "散雾 8s", Color(0.55, 1.0, 0.78))
		"whirlpool_diver":
			if ZombieMechanicFx.dispel_whirlpool_for(zb, 8.0):
				ZombieMechanicActions.popup(zb, "散涡 8s", Color(0.55, 0.96, 1.0))


static func on_death(zb: ZombieBase, _grid: GridManager) -> void:
	if zb == null or zb.zombie_data == null:
		return
	match zb.zombie_data.trait_id:
		"sun_thief":
			var reward := mini(100, int(zb.trait_state.get("stolen_sun", 0)) * 2)
			if reward > 0:
				BattleSunService.grant_refund(reward)
				ZombieMechanicActions.popup(zb, "+%d☀" % reward, Color(1.0, 0.92, 0.25))
		"leaf_blower": _detonate_blower(zb)
		"fog_sprayer": ZombieMechanicFx.detach_mist_cloud(zb, 4.0)


static func intercept_lightning_in_row(tree: SceneTree, strike_pos: Vector2) -> Node:
	return ZombieMechanicActions.intercept_lightning_in_row(tree, strike_pos)


static func try_block_hail_at(tree: SceneTree, world_pos: Vector2) -> bool:
	return ZombieMechanicActions.try_block_hail_at(tree, world_pos)


static func _tick_sun_thief(zb: ZombieBase, delta: float) -> void:
	var boost := float(zb.trait_state.get("warlord_haste", 0.0))
	if boost > 0.0:
		boost -= delta
		zb.trait_state["warlord_haste"] = maxf(0.0, boost)
		if boost <= 0.0:
			zb.speed_factors.clear_factor("sun_haste")
	var cd := float(zb.trait_state.get("siphon_cd", SUN_THIEF_CD)) - delta
	zb.trait_state["siphon_cd"] = cd
	if cd > 0.0 or zb.position.x > 1140.0 or zb.position.x < 180.0:
		return
	zb.trait_state["siphon_cd"] = SUN_THIEF_CD
	var gm := zb.get_tree().get_first_node_in_group("game_manager")
	if gm == null:
		return
	if BrainTraitService.get_active_brain_id() == "warlord":
		zb.trait_state["warlord_haste"] = 2.5
		zb.speed_factors.set_factor("sun_haste", 1.45)
		return
	var stolen := int(zb.trait_state.get("stolen_sun", 0))
	for child in gm.get_children():
		if child is Sun and is_instance_valid(child) and not bool(child.get("collected")):
			var amt := int(child.get("sun_amount"))
			child.set("collected", true)
			ZombieMechanicFx.spawn_siphon_line(gm, child.position, zb.position)
			ZombieMechanicAnimHelper.play_cast_pulse(zb, Color(1.0, 0.88, 0.28, 0.88), 44.0, -8.0)
			ZombieNewMechVisuals.play_skill(zb, "siphon", 0.72)
			child.queue_free()
			zb.trait_state["stolen_sun"] = mini(SUN_THIEF_STEAL_CAP, stolen + amt)
			ZombieMechanicActions.popup(zb, "吸+%d☀" % amt, Color(1.0, 0.88, 0.25))
			return
	var cur_sun := int(gm.get("current_sun"))
	if cur_sun >= 20:
		var nb := cur_sun - 20
		gm.set("current_sun", nb)
		var bus := zb.get_tree().root.get_node_or_null("EventBus")
		if bus != null:
			bus.emit_signal("sun_changed", nb, -20)
		zb.trait_state["stolen_sun"] = mini(SUN_THIEF_STEAL_CAP, stolen + 20)
		ZombieMechanicFx.spawn_siphon_line(gm, Vector2(54.0, 48.0), zb.position)
		ZombieMechanicAnimHelper.play_cast_pulse(zb, Color(1.0, 0.78, 0.24, 0.88), 44.0, -8.0)
		ZombieNewMechVisuals.play_skill(zb, "siphon", 0.72)
		ZombieMechanicActions.popup(zb, "-20☀", Color(1.0, 0.72, 0.22))


static func _detonate_blower(zb: ZombieBase) -> void:
	if bool(zb.trait_state.get("blower_detonated", false)):
		return
	zb.trait_state["blower_detonated"] = true
	ZombieMechanicAnimHelper.play_cast_pulse(zb, Color(0.55, 1.0, 0.76, 0.90), 96.0, -10.0)
	ZombieNewMechVisuals.play_skill(zb, "detonate", 0.58)
	var tree := zb.get_tree()
	if tree == null:
		return
	for zv in ZombieSpatialCache.get_in_row(tree, zb.row):
		if is_instance_valid(zv) and zv != zb and bool(zv.get("is_active")) and zv.has_method("apply_wind_pushback"):
			zv.call("apply_wind_pushback", BLOWER_PUSH_PX, 0.25)
	var env := tree.get_first_node_in_group("environment_controller")
	if env != null and env.get("soil") != null:
		var soil_obj: Object = env.get("soil")
		if soil_obj.has_method("set_cell_puddle_for_test"):
			for c in range(GridManager.COLS):
				soil_obj.call("set_cell_puddle_for_test", zb.row, c, 0)
	if zb.get_parent() != null:
		FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position, Color(0.65, 1.0, 0.78, 0.85), 96.0, 0.30)
		ZombieMechanicActions.popup(zb, "气爆反推!", Color(0.65, 1.0, 0.78))
