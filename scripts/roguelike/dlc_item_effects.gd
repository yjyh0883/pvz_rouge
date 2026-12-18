extends RefCounted
class_name DlcItemEffects

## 高协同 DLC 饰品局内效果辅助（零 Autoload / PlantBase / ZombieBase 静态引用）

static var wave_spore_bell_used: bool = false
static var wave_hail_anvil_dmg: float = 0.0


static func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


static func _resolve_rd(rd: Node = null) -> Node:
	if rd != null and is_instance_valid(rd):
		return rd
	var tree := _tree()
	return tree.root.get_node_or_null("RunData") if tree != null else null


static func _has(item_id: String, rd: Node = null) -> bool:
	return ItemRelicBonusHelper.has_item(item_id, rd)


static func _tags_of(pd: Resource) -> Array:
	if pd == null:
		return []
	var t: Variant = pd.get("tags")
	return t as Array if t is Array else []


static func _float_text(parent: Node, pos: Vector2, text: String, col: Color, size: int = 14) -> void:
	if parent != null and is_instance_valid(parent) and parent.is_inside_tree():
		FeedbackFX.spawn_floating_text(parent, pos, text, col, size)


static func reset_wave_counters() -> void:
	wave_spore_bell_used = false
	wave_hail_anvil_dmg = 0.0


static func get_anchor_vuln_mult(zombie: Node, rd: Node = null) -> float:
	if not _has("anchor_amulet", rd) or not (zombie is Node2D):
		return 1.0
	var tree := _tree()
	if tree == null:
		return 1.0
	var grid := tree.get_first_node_in_group("grid_manager")
	if grid == null or not grid.has_method("world_to_grid") or not grid.has_method("get_terrain_at"):
		return 1.0
	var gp: Vector2i = grid.call("world_to_grid", (zombie as Node2D).position) as Vector2i
	if int(grid.call("get_terrain_at", gp.y, gp.x)) == TerrainRule.TerrainType.WATER:
		return 1.18
	var env := tree.get_first_node_in_group("environment_controller")
	if env != null and env.has_method("get_cell_eco"):
		var eco := env.call("get_cell_eco", gp.y, gp.x) as Dictionary
		if int(eco.get("puddle_level", 0)) >= 1:
			return 1.18
	return 1.0


static func get_delay_resist_mult(rd: Node = null) -> float:
	return 0.5 if _has("anchor_amulet", rd) else 1.0


static func on_plant_placed(gm: Node, plant: Node, plant_pd: Resource, _cell: Node) -> void:
	if gm == null or plant_pd == null:
		return
	var tags := _tags_of(plant_pd)
	if _has("spore_bell") and not wave_spore_bell_used and ("mushroom" in tags):
		wave_spore_bell_used = true
		if gm.has_method("_on_sun_collected"):
			gm.call("_on_sun_collected", 25)
		if plant is Node2D:
			_float_text(plant.get_parent(), (plant as Node2D).position + Vector2(0.0, -34.0), "🍄 +25☀ 唤菌", Color(0.95, 0.72, 1.0), 14)
	var is_carrier := ("carrier" in tags) or str(plant_pd.get("cell_slot")) == "carrier"
	if _has("lotus_cradle") and is_carrier:
		if gm.has_method("_on_sun_collected"):
			gm.call("_on_sun_collected", 10)
		if plant is Node2D:
			_float_text(plant.get_parent(), (plant as Node2D).position + Vector2(0.0, -24.0), "🪷 +10☀ 莲座", Color(0.42, 0.96, 0.68), 14)


static func get_spore_bell_crit_bonus(rd: Node = null) -> float:
	if not _has("spore_bell", rd):
		return 0.0
	var tree := _tree()
	if tree == null:
		return 0.0
	var grid := tree.get_first_node_in_group("grid_manager")
	if grid == null or not grid.has_method("get_all_plants"):
		return 0.0
	var cnt: int = 0
	var all_p: Array = grid.call("get_all_plants")
	for p in all_p:
		if p == null or not is_instance_valid(p) or not bool(p.get("is_active")):
			continue
		var pd := p.get("plant_data") as Resource
		if pd != null and ("mushroom" in _tags_of(pd)):
			cnt += 1
	return minf(0.18, float(int(floorf(float(cnt) / 3.0))) * 0.03)


static func get_lotus_cradle_mult(plant: Node, stat: String, rd: Node = null) -> float:
	if plant == null or not _has("lotus_cradle", rd):
		return 1.0
	if not (stat in ["attack_damage", "explosion_damage", "attack_cooldown"]):
		return 1.0
	if not (plant is Node2D):
		return 1.0
	var tree := _tree()
	if tree == null:
		return 1.0
	var grid := tree.get_first_node_in_group("grid_manager")
	if grid == null or not grid.has_method("world_to_grid") or not grid.has_method("get_cell"):
		return 1.0
	var gp: Vector2i = grid.call("world_to_grid", (plant as Node2D).position) as Vector2i
	var cell := grid.call("get_cell", gp.y, gp.x) as Node
	if cell == null or not is_instance_valid(cell):
		return 1.0
	var on_carrier: bool = cell.has_method("has_carrier") and bool(cell.call("has_carrier")) and cell.get("carrier_plant") != plant
	var in_shell: bool = cell.has_method("has_shell") and bool(cell.call("has_shell")) and cell.get("shell_plant") != plant
	if not on_carrier and not in_shell:
		return 1.0
	return (1.0 / 1.12) if stat == "attack_cooldown" else 1.20


static func tag_projectile(plant: Node, proj: Node) -> void:
	if plant == null or proj == null or not _has("amber_lure"):
		return
	var pd := plant.get("plant_data") as Resource
	if pd == null:
		return
	var pid := str(pd.get("plant_id"))
	if pid == "starfruit" or ("homing" in _tags_of(pd)):
		proj.set_meta("amber_lure_homing", true)


static func get_amber_lure_dmg_mult(proj: Node, zombie: Node) -> float:
	if proj == null or not is_instance_valid(proj) or not bool(proj.get_meta("amber_lure_homing", false)):
		return 1.0
	if not (zombie is Node2D):
		return 1.0
	var tree := _tree()
	if tree == null:
		return 1.0
	var min_x := INF
	for z in tree.get_nodes_in_group("zombies"):
		if z != null and is_instance_valid(z) and bool(z.get("is_active")) and z is Node2D:
			var zx := (z as Node2D).position.x
			if zx < min_x:
				min_x = zx
	if min_x == INF:
		return 1.0
	return 1.22 if (zombie as Node2D).position.x <= min_x + 24.0 else 1.0


static func on_projectile_hit(proj: Node, zombie: Node, is_crit: bool, force_roll: float = -1.0) -> bool:
	if not is_crit or proj == null or not is_instance_valid(proj) or not bool(proj.get_meta("amber_lure_homing", false)):
		return false
	if zombie == null or not is_instance_valid(zombie) or not bool(zombie.get("is_active")):
		return false
	var roll := force_roll if force_roll >= 0.0 else randf()
	if roll >= 0.20:
		return false
	if zombie.has_method("take_damage"):
		zombie.call("take_damage", 30.0, "fume")
	var hidden := zombie.has_method("is_hidden_in_fog") and bool(zombie.call("is_hidden_in_fog"))
	if not hidden and zombie is Node2D:
		_float_text(zombie.get_parent(), (zombie as Node2D).position + Vector2(0.0, -32.0), "🐝 +30", Color(1.0, 0.78, 0.22), 14)
	return true


static func on_wave_cleared(gm: Node, rd: Node, forced_roll: int = 0) -> Dictionary:
	var r := _resolve_rd(rd)
	if r == null or not _has("lucky_dice", r):
		return {}
	var roll := forced_roll
	if roll < 1 or roll > 6:
		var rng := RunRngService.next_for_run(r, "lucky_dice", int(r.get("current_wave")))
		roll = rng.randi_range(1, 6)
	var msg := ""
	var picked := ""
	if roll <= 2:
		if gm != null and gm.has_method("_on_sun_collected"):
			gm.call("_on_sun_collected", 25)
		msg = "+25☀"
	elif roll <= 4:
		if r.has_method("add_gold"):
			r.call("add_gold", 18)
		msg = "+18G"
	elif roll == 5:
		var act_idx := int(r.get("current_act"))
		var mods := RunModifierHelper.get_mods(r)
		var prev := float(mods.get("lucky_dice_act_spd", 0.0)) if int(mods.get("lucky_dice_act_idx", -1)) == act_idx else 0.0
		RunModifierHelper.set_mod(r, "lucky_dice_act_idx", act_idx)
		RunModifierHelper.set_mod(r, "lucky_dice_act_spd", minf(0.24, prev + 0.04))
		msg = "本幕全队攻速+4%"
	else:
		if gm != null and gm.has_method("_on_sun_collected"):
			gm.call("_on_sun_collected", 50)
		if r.has_method("add_gold"):
			r.call("add_gold", 25)
		var cands: Array[String] = []
		var owned_v: Variant = r.get("deck")
		if owned_v is Array:
			for slot_v in (owned_v as Array):
				if slot_v is Dictionary:
					var sl := PlantGrowthService.normalize_slot(slot_v)
					if int(sl.get("star", 1)) < PlantGrowthService.MAX_TIER:
						cands.append(str(sl.get("plant_id", "")))
		if not cands.is_empty():
			var rng2 := RunRngService.next_for_run(r, "lucky_dice_card", int(r.get("current_wave")))
			picked = cands[rng2.randi_range(0, cands.size() - 1)]
			if r.has_method("add_plant_card") and not picked.is_empty():
				r.call("add_plant_card", picked, 1, true)
		msg = "大吉! +50☀ +25G" + ("" if picked.is_empty() else " +1EXP")
	if gm != null:
		var hud := gm.get("hud") as Node
		if hud != null and is_instance_valid(hud) and hud.has_method("show_toast"):
			hud.call("show_toast", "🎲 灌铅骰子 [%d]: %s" % [roll, msg], Color(1.0, 0.90, 0.35))
	return {"roll": roll, "picked": picked}


static func get_lucky_dice_speed_bonus(rd: Node = null) -> float:
	var r := _resolve_rd(rd)
	if r == null or not _has("lucky_dice", r):
		return 0.0
	var mods := RunModifierHelper.get_mods(r)
	if int(mods.get("lucky_dice_act_idx", -1)) != int(r.get("current_act")):
		return 0.0
	return float(mods.get("lucky_dice_act_spd", 0.0))


static func is_hail_immune(rd: Node = null) -> bool:
	return _has("hail_anvil", rd)


static func on_plant_damaged(plant: Node, amount: float) -> bool:
	if not _has("hail_anvil") or amount <= 0.0 or not (plant is Node2D):
		return false
	wave_hail_anvil_dmg += amount
	if wave_hail_anvil_dmg < 250.0:
		return false
	var tree := _tree()
	if tree == null:
		return false
	var ppos := (plant as Node2D).position
	var best: Node2D = null
	var best_d2 := INF
	for z in tree.get_nodes_in_group("zombies"):
		if z != null and is_instance_valid(z) and bool(z.get("is_active")) and z is Node2D:
			var z2 := z as Node2D
			var d2 := ppos.distance_squared_to(z2.position)
			if d2 < best_d2:
				best_d2 = d2
				best = z2
	if best == null:
		wave_hail_anvil_dmg = 250.0
		return false
	wave_hail_anvil_dmg = minf(249.0, wave_hail_anvil_dmg - 250.0)
	var bpos := best.position
	if best.has_method("take_damage"):
		best.call("take_damage", 35.0, "ice")
	if is_instance_valid(best) and bool(best.get("is_active")) and best.has_method("apply_slow"):
		best.call("apply_slow", 0.35, 1.5)
	var env := tree.get_first_node_in_group("environment_controller")
	if env != null and is_instance_valid(env):
		var fx: Variant = env.get("_fx")
		if fx != null and fx is Object and (fx as Object).has_method("spawn_hail_impact"):
			(fx as Object).call("spawn_hail_impact", bpos)
	var hidden := is_instance_valid(best) and best.has_method("is_hidden_in_fog") and bool(best.call("is_hidden_in_fog"))
	if not hidden:
		_float_text(plant.get_parent(), bpos + Vector2(0.0, -34.0), "🧊 铁砧冰雹! 35", Color(0.65, 0.90, 1.0), 15)
	return true
