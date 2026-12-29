extends RefCounted
class_name ZombieSpecialTraits




static func on_zombie_spawned(zb: ZombieBase) -> void :
	if zb == null or zb.zombie_data == null:
		return
	var tr: = zb.zombie_data.trait_id
	if tr == "ice_crusher":
		zb.trait_state["engine_sfx_cd"] = 2.8
		Sfx.play("zomboni_engine", 0.04, -4.0)
	elif tr == "jack_boom":
		zb.trait_state["jack_sfx_cd"] = 2.6
		Sfx.play("jack_music", 0.04, -4.0)
	elif tr == "agile_imp":
		Sfx.play("imp_voice", 0.08, -3.0)


static func tick_jack_music(zb: ZombieBase, delta: float) -> void :
	if zb == null or not zb.is_active or zb.position.x > 1250.0 or zb.is_hidden_in_fog():
		return
	var cd: = float(zb.trait_state.get("jack_sfx_cd", 2.6)) - delta
	if cd <= 0.0:
		cd = 3.2
		Sfx.play("jack_music", 0.05, -5.0)
	zb.trait_state["jack_sfx_cd"] = cd


static func on_before_bite(zb: ZombieBase, plant: Node) -> Variant:
	if zb == null or zb.zombie_data == null or plant == null:
		return null
	if plant.get("is_jumping") == true:
		return true
	var tr: = zb.zombie_data.trait_id
	if ZombieFrostRoller.is_roller(zb):
		return ZombieFrostRoller.on_before_bite(zb, plant)
	if tr == "pole_vault" and not bool(zb.trait_state.get("vaulted", false)):
		var pd: PlantData = plant.get("plant_data") as PlantData
		if pd != null and pd.plant_id in ["tall_nut", "giant_wallnut"]:
			zb.trait_state["vaulted"] = true
			zb.trait_state["vault_bonk_t"] = 0.42
			zb.trait_state["vault_bonk_dur"] = 0.42
			zb.trait_state["vault_bonk_x"] = zb.position.x
			zb.speed = 21.0 * zb.custom_speed_mult
			if zb.anim_sprite != null and zb.anim_sprite.sprite_frames != null and zb.anim_sprite.sprite_frames.has_animation("jump"):
				zb.anim_sprite.play("jump")
				zb.anim_sprite.set_frame_and_progress(mini(3, zb.anim_sprite.sprite_frames.get_frame_count("jump") - 1), 0.0)
			Sfx.play("hit_plastic", 0.06, 0.0)
			if not zb.is_hidden_in_fog() and zb.get_parent() != null:
				FeedbackFX.spawn_hit_spark(zb.get_parent(), zb.position + Vector2(-24.0, -24.0), Color(1.0, 0.85, 0.3))
				FeedbackFX.shake_node(zb.get_parent(), 3.0, 0.16)
			return true
	if tr == "ice_crusher":
		var pd2: PlantData = plant.get("plant_data") as PlantData
		if pd2 != null and pd2.plant_id == "spikeweed":
			_puncture_zomboni(zb, plant)
			return true
		var is_titan: = pd2 != null and pd2.plant_id == "giant_wallnut"
		if is_titan:
			var max_hp: = float(plant.get("max_effective_health"))
			zb.set_meta("_is_melee_crush", true); plant.call("take_damage", maxf(350.0, max_hp * 0.5), zb)
			if is_instance_valid(zb): zb.remove_meta("_is_melee_crush")
			if is_instance_valid(plant) and bool(plant.get("is_active")):
				zb.trait_state["crush_cd"] = 1.25
				zb.apply_slow(0.45, 2.0, "wallnut")
				zb.take_damage(120.0, "normal")
		else:
			var max_hp: = float(plant.get("max_effective_health"))
			var crush_d: float = HeavyOrdnanceService.cap_defender_crush_damage(plant, maxf(9999.0, (max_hp + 1000.0) * 3.0))
			zb.set_meta("_is_melee_crush", true); plant.call("take_damage", crush_d, zb)
			if is_instance_valid(zb): zb.remove_meta("_is_melee_crush")
			if is_instance_valid(plant) and bool(plant.get("is_active")):
				zb.trait_state["crush_cd"] = 1.0
		Sfx.play("zomboni_crush", 0.08, -2.0)
		if zb.get_parent() != null:
			FeedbackFX.shake_node(zb.get_parent(), 3.2, 0.14)
		return true
	return null


static func process_special_state(zb: ZombieBase, delta: float) -> Variant:
	if zb == null or zb.zombie_data == null or not zb.is_active:
		return null
	var tr: = zb.zombie_data.trait_id
	if tr == "ice_crusher":
		return _process_zomboni(zb, delta)
	if tr == "dance_summon":
		return _process_dancing_zombie(zb, delta)
	if tr == "disco_groove":
		return ZombieDiscoTraits.process_state(zb, delta)
	return null


static func _tick_polevault_bonk(zb: ZombieBase, delta: float) -> bool:
	var rem: = float(zb.trait_state.get("vault_bonk_t", 0.0)) - delta
	var dur: = maxf(0.1, float(zb.trait_state.get("vault_bonk_dur", 0.42)))
	var t: = clampf(1.0 - rem / dur, 0.0, 1.0)
	var base_x: = float(zb.trait_state.get("vault_bonk_x", zb.position.x))
	var base_sc: Vector2 = zb.get_meta("_base_sprite_scale", Vector2(0.76, 0.76)) as Vector2
	if zb.anim_sprite != null:
		if t < 0.38:
			var k: = t / 0.38
			zb.anim_sprite.position = zb._base_sprite_pos + Vector2(0.0, -24.0 * sin(k * PI * 0.5))
			zb.anim_sprite.rotation = -0.16 * k
			zb.anim_sprite.scale = base_sc
		else:
			var k2: = (t - 0.38) / 0.62
			var bounce: = sin(k2 * PI)
			zb.position.x = minf(1200.0, base_x + 18.0 * sin(k2 * PI * 0.5))
			zb.anim_sprite.position = zb._base_sprite_pos + Vector2(0.0, -24.0 * (1.0 - k2 * k2))
			zb.anim_sprite.rotation = lerpf(-0.16, 0.0, k2)
			zb.anim_sprite.scale = Vector2(base_sc.x * (1.0 + 0.08 * bounce), base_sc.y * (1.0 - 0.10 * bounce))
	if rem <= 0.0:
		zb.trait_state["vault_bonk_t"] = 0.0
		if zb.anim_sprite != null:
			zb.anim_sprite.position = zb._base_sprite_pos
			zb.anim_sprite.rotation = 0.0
			zb.anim_sprite.scale = base_sc
			zb.anim_sprite.play(ZombieDamageVisuals.get_anim_name(zb, ZombieTraits.get_walk_anim(zb)))
	else:
		zb.trait_state["vault_bonk_t"] = rem
	return true


static func _process_zomboni(zb: ZombieBase, delta: float = 0.0) -> bool:
	if zb.position.x < 1260.0 and not zb.is_hidden_in_fog():
		var ecd: = float(zb.trait_state.get("engine_sfx_cd", 2.8)) - delta
		if ecd <= 0.0:
			ecd = 3.4
			Sfx.play("zomboni_engine", 0.04, -6.0)
		zb.trait_state["engine_sfx_cd"] = ecd
	var grid: = zb._get_grid_manager()
	if grid != null:
		var spike: = _find_overlapping_spikeweed(zb, grid)
		if spike != null:
			_puncture_zomboni(zb, spike)
			return true
	var ccd: = float(zb.trait_state.get("crush_cd", 0.0))
	if ccd > 0.0:
		zb.trait_state["crush_cd"] = ccd - delta
		return true
	if grid == null:
		return false
	var trail_x: = zb.position.x + 30.0 * zb.scale.x
	var lawn_right: = GridManager.GRID_START_X + float(GridManager.COLS) * GridManager.CELL_SIZE.x
	if grid.ice_trail_layer != null and trail_x < lawn_right - 1.0 and not FrozenLakeService.is_active(grid):
		grid.ice_trail_layer.extend_row_trail(zb.row, trail_x, lawn_right)
	var col: = clampi(int((zb.position.x - GridManager.GRID_START_X) / GridManager.CELL_SIZE.x), 0, GridManager.COLS - 1)
	var last_col: = int(zb.trait_state.get("last_ice_col", -1))
	if col != last_col:
		zb.trait_state["last_ice_col"] = col
		var trail_col: = col + 1
		if trail_col >= 2 and trail_col < GridManager.COLS:
			var cell: = grid.get_cell(zb.row, trail_col)
			if cell != null and not cell.is_occupied and cell.terrain_type == TerrainRule.TerrainType.GRASS:
				cell.set_terrain_type(TerrainRule.TerrainType.ICE)
	return false


static func _find_overlapping_spikeweed(zb: ZombieBase, grid: GridManager) -> Node:
	for p_v in grid.get_plants_in_row(zb.row):
		var p: = p_v as Node2D
		if p != null and is_instance_valid(p) and bool(p.get("is_active")):
			var pd: PlantData = p.get("plant_data") as PlantData
			if pd != null and pd.plant_id == "spikeweed" and absf(p.position.x - zb.position.x) <= 50.0:
				return p
	return null


static func _puncture_zomboni(zb: ZombieBase, spike: Node) -> void :
	if not zb.is_active:
		return
	if zb.is_boss:
		Sfx.play("zomboni_pop", 0.06, 0.0)
		spike.call("die")
		zb.set("_last_damage_type", "trap")
		var ref_hp: = (zb.zombie_data.max_health * zb.custom_hp_mult) if zb.zombie_data != null else zb.current_health
		zb.take_damage(maxf(350.0, (ref_hp + zb.current_armor_health) * 0.2), "trap")
		var bcd: Script = load("res://scripts/boss/boss_cinematic_director.gd") as Script
		if bcd != null: bcd.call("on_counter_parry", zb.get_parent(), zb.position, Vector2i(-1, -1), "地刺破胎!")
		return
	Sfx.play("zomboni_pop", 0.06, 0.0)
	if int(spike.get("star_level")) < 3:
		spike.call("die")
	else:
		spike.call("take_damage", float(spike.get("max_effective_health")) * 0.5, zb)
	zb.current_armor_health = 0.0
	zb.set("_last_damage_type", "trap")
	zb.take_damage(zb.current_health + 9999.0, "trap")


static func _process_dancing_zombie(zb: ZombieBase, delta: float) -> bool:
	var mw_t: = float(zb.trait_state.get("moonwalk_timer", 0.0))
	if mw_t > 0.0:
		mw_t -= delta
		zb.trait_state["moonwalk_timer"] = mw_t
		if mw_t <= 0.0 and not bool(zb.trait_state.get("mw_done", false)):
			zb.trait_state["mw_done"] = true
			zb.speed = zb.zombie_data.speed * zb.custom_speed_mult
	if bool(zb.trait_state.get("summoning", false)):
		var st: = float(zb.trait_state.get("summon_anim_timer", 0.0)) - delta
		zb.trait_state["summon_anim_timer"] = st
		if st <= 0.0:
			zb.trait_state["summoning"] = false
			_spawn_backup_dancers(zb)
			if zb.anim_sprite != null:
				zb.anim_sprite.play(ZombieDamageVisuals.get_anim_name(zb, ZombieTraits.get_walk_anim(zb)))
		return true
	var done: = int(zb.trait_state.get("summons_done", 0))
	if done < 2 and not zb.is_eating and zb.position.x < 1040.0 and zb.position.x > 260.0:
		var cd: = float(zb.trait_state.get("summon_cd", 2.4)) - delta
		zb.trait_state["summon_cd"] = cd
		if cd <= 0.0:
			zb.trait_state["summons_done"] = done + 1
			zb.trait_state["summon_cd"] = 9.5
			zb.trait_state["summoning"] = true
			zb.trait_state["summon_anim_timer"] = 0.85
			if zb.anim_sprite != null and zb.anim_sprite.sprite_frames != null and zb.anim_sprite.sprite_frames.has_animation("summon"):
				zb.anim_sprite.play("summon")
			return true
	return false


static func _spawn_backup_dancers(zb: ZombieBase) -> void :
	if zb.zombie_data != null and zb.zombie_data.zombie_id == "disco_dancing":
		ZombieDiscoTraits.spawn_disco_dancers(zb)
		return
	var parent: = zb.get_parent()
	var dancer_id: = "backup_dancer"
	var zd: = DataRegistry.get_zombie(dancer_id)
	var ps: = load("res://scenes/zombies/%s.tscn" % dancer_id) as PackedScene
	if parent == null or zd == null or ps == null:
		return
	var spawned: Array = []
	var alive_refs: Array = []
	for r_id in (zb.trait_state.get("dancer_refs", []) as Array):
		var obj: = instance_from_id(int(r_id))
		if obj != null and is_instance_valid(obj) and bool(obj.get("is_active")):
			alive_refs.append(int(r_id))
	var offsets: = [Vector2(0, -1), Vector2(0, 1), Vector2(-78, 0), Vector2(78, 0)]
	for off: Vector2 in offsets:
		if alive_refs.size() >= 4:
			break
		var nr: = clampi(zb.row + int(off.y), 0, GridManager.ROWS - 1)
		var nx: = clampf(zb.position.x + off.x, 260.0, 1240.0)
		if nr == zb.row and is_zero_approx(off.x):
			continue
		var dancer: = ps.instantiate() as ZombieBase
		dancer.custom_hp_mult = zb.custom_hp_mult * 1.0
		dancer.custom_speed_mult = zb.custom_speed_mult
		dancer.custom_dmg_mult = zb.custom_dmg_mult
		dancer.setup(zd)
		dancer.row = nr
		dancer.position = Vector2(nx, GridManager.GRID_START_Y + float(nr) * GridManager.CELL_SIZE.y + GridManager.CELL_SIZE.y * 0.5)
		parent.add_child(dancer)
		if IZombieMode.is_active(): IZombieUpgradeService.apply_dancer_buffs(dancer)
		if dancer.anim_sprite != null:
			BodyShaderHelper.play_ground_rise(dancer, dancer.anim_sprite, dancer.position.y + 34.0, 0.55)
		var sp: = zb.get_tree().get_first_node_in_group("zombie_spawner")
		if sp != null and sp.get("total_spawn_count") != null:
			sp.set("total_spawn_count", int(sp.get("total_spawn_count")) + 1)
			sp.set("spawned_count", int(sp.get("spawned_count")) + 1)
		EventBus.zombie_spawned.emit(dancer)
		alive_refs.append(dancer.get_instance_id())
		spawned.append(dancer)
	zb.trait_state["dancer_refs"] = alive_refs
	ZombieDiscoTraits.apply_dance_sync_haste(zb, spawned)
	Sfx.play("dancer_summon", 0.05, -3.0)
	Sfx.play("dirt_rise", 0.06, -4.0)


static func update_zomboni_visual(zb: Node) -> bool:
	var zd: Resource = zb.get("zombie_data") as Resource
	if zd == null or (str(zd.get("trait_id")) != "ice_crusher" and not (zb is ZombieBase and EarlyBossCombat.id(zb)=="frost_ice_roller")):
		return false
	var anim: = zb.get("anim_sprite") as AnimatedSprite2D
	if anim == null or anim.sprite_frames == null:
		return true
	var total_max: = maxf(1.0, (float(zd.get("max_health")) + float(zd.get("armor_health"))) * float(zb.get("custom_hp_mult")))
	var ratio: = (float(zb.get("current_health")) + float(zb.get("current_armor_health"))) / total_max
	var target: = "damaged2" if ratio <= 0.35 else ("damaged1" if ratio <= 0.68 else "walk")
	if zb is ZombieBase and ZombieFrostRoller.is_roller(zb):
		ZombieFrostRoller.sync_damage(zb); return true
	if anim.sprite_frames.has_animation(target) and anim.animation != target:
		anim.play(target)
	return true


static func _spawn_tag_popup(zb: ZombieBase, txt: String, col: Color) -> void :
	if zb.is_hidden_in_fog() or zb.get_parent() == null:
		return
	FeedbackFX.spawn_floating_text(zb.get_parent(), zb.position + Vector2(0, -68), txt, col, 16)
