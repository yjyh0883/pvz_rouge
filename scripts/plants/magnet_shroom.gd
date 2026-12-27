extends PlantBase
class_name MagnetShroom



const PULL_RANGE: = 300.0
const STRIP_AMOUNT: = 450.0
const BASE_DIGEST: = 15.0

var digest_timer: float = 0.0
var held_count: int = 0
var _revert_timer: float = 0.0
var _held_sprites: Array[Sprite2D] = []


func setup_for_izombie() -> void :
	digest_timer = 0.0
	held_count = 0
	_clear_held_metals(false)
	_sync_anim()


func _attack_process(delta: float) -> void :
	var tac: = get_tree().get_first_node_in_group("tactical_controller") as TacticalController
	var eff_d: = delta * (tac.get_plant_speed_mult() if tac != null else 1.0)
	if _revert_timer > 0.0:
		_revert_timer -= eff_d
		if _revert_timer <= 0.0:
			_sync_anim()
	if digest_timer > 0.0:
		digest_timer -= eff_d
		if digest_timer <= 0.0:
			digest_timer = 0.0
			held_count = 0
			_clear_held_metals(true)
			_sync_anim()
			if star_level >= 4:
				var env: = get_tree().get_first_node_in_group("environment_controller")
				var soil_obj: Object = env.get("soil") if env else null
				_trigger_chain_lightning(get_tree(), get_parent(), soil_obj, 55.0)
		return
	var cap: = 2 if star_level >= 3 else 1
	if held_count >= cap:
		return
	var target: = _find_metal_zombie()
	if target != null:
		_strip_target(target, cap)


func _sync_anim() -> void :
	if anim_sprite == null or anim_sprite.sprite_frames == null:
		return
	var anim: = "digest" if (digest_timer > 0.0 and anim_sprite.sprite_frames.has_animation("digest")) else "idle"
	if anim_sprite.sprite_frames.has_animation(anim):
		anim_sprite.play(anim)


func _find_metal_zombie() -> Node2D:
	var best: Node2D = null
	var best_d: = PULL_RANGE
	for zv in get_tree().get_nodes_in_group("zombies"):
		var z: = zv as Node2D
		if z == null or not is_instance_valid(z) or not bool(z.get("is_active")):
			continue
		var zd: = z.get("zombie_data") as ZombieData
		var st: Dictionary = z.get("trait_state") as Dictionary if z.get("trait_state") is Dictionary else {}
		var has_armor_metal: = float(z.get("current_armor_health")) > 0.0 and zd != null and (zd.zombie_id in ["bucket", "duck_bucket", "frost_bucket", "screendoor", "football", "jackinthebox", "ladder", "canal_sailor"] or z.has_meta("iz_vault_shield") or z.has_meta("iz_bucket_catapult") or EarlyBossCombat.is_metal(z as ZombieBase) or SecretSeedPainful.is_magnet_metal_pot(z))
		var has_jack_box: = zd != null and zd.trait_id == "jack_boom" and not bool(st.get("jack_disarmed", false)) and not bool(st.get("opening", false))
		var has_tool_metal: = bool(st.get("has_pogo", false)) or bool(st.get("has_pickaxe", false)) or has_jack_box or ZombieMechanicTraits.can_magnet_strip(z)
		if not has_armor_metal and not has_tool_metal:
			continue
		var d: = z.position.distance_to(position)
		if d <= best_d:
			best_d = d
			best = z
	return best


func _strip_target(target: Node2D, cap: int) -> void :
	var zd: = target.get("zombie_data") as ZombieData
	var st: Dictionary = target.get("trait_state") as Dictionary if target.get("trait_state") is Dictionary else {}
	var part_file: = _resolve_pulled_metal_part(target, zd, st)
	var start_world: = target.position + _get_target_part_offset(target, zd)
	var stripped_tool: = ZombieExtendedTraits.strip_metal_tool(target as ZombieBase) or ZombieMechanicTraits.try_magnet_strip(target as ZombieBase)
	var disarmed_jib: = false
	if not stripped_tool and zd != null and zd.trait_id == "jack_boom" and not bool(st.get("jack_disarmed", false)):
		st["jack_disarmed"] = true
		st["opening"] = false
		disarmed_jib = true
	elif not stripped_tool and target.has_method("strip_metal_armor"):
		var cur_armor: = float(target.get("current_armor_health"))
		if IZombieMode.is_active():
			if target.has_meta("iz_bucket_magnet_resist"): target.remove_meta("iz_bucket_magnet_resist"); target.call("strip_metal_armor", cur_armor * 0.5, true)
			else: target.call("strip_metal_armor", cur_armor, true)
		elif EarlyBossCombat.is_metal(target as ZombieBase):
			target.call("strip_metal_armor",300.0,true);EarlyBossCombat.magnetic_interrupt(target as ZombieBase)
		elif bool(target.get("is_boss")):
			target.call("strip_metal_armor", maxf(STRIP_AMOUNT, cur_armor * 0.22), true)
		else:
			target.call("strip_metal_armor", cur_armor, true)
	if (stripped_tool or disarmed_jib) and not IZombieMode.is_active():
		EventBus.sun_collected.emit(15)
		if get_parent() != null:
			FeedbackFX.spawn_floating_text(get_parent(), target.position + Vector2(0, -68), "+15☀", Color(1.0, 0.92, 0.35), 14)
	TacticalItemCombat.on_magnet_strip(self, target, stripped_tool or disarmed_jib);SecretSeedPainful.on_magnet_stripped(self, target)
	_spawn_pulled_metal_fx(part_file, start_world, held_count, cap)
	held_count += 1
	if get_parent() != null:
		FeedbackFX.spawn_ring_burst(get_parent(), target.position, Color(0.55, 0.85, 1.0, 0.85), 38.0, 0.22)
		if disarmed_jib:
			FeedbackFX.spawn_floating_text(get_parent(), target.position + Vector2(0, -48), "缴械八音盒", Color(0.65, 0.9, 1.0), 14)
	Sfx.play("magnet_pull", 0.06, 0.0)
	if anim_sprite and anim_sprite.sprite_frames and anim_sprite.sprite_frames.has_animation("attack"):
		anim_sprite.play("attack")
		_revert_timer = 0.42
	if held_count >= cap:
		var tod: = str(WeatherAdaptability.get_weather_snapshot(self).get("time_of_day", "day"))
		digest_timer = BASE_DIGEST * (0.75 if tod == "night" else 1.0) * TacticalItemCombat.consume_magnet_cd_mult(self) * SecretSeedPainful.get_magnet_digest_mult()


func _resolve_pulled_metal_part(target: Node2D, zd: ZombieData, st: Dictionary) -> String:
	if bool(st.get("has_pogo", false)): return "pogo_stick.png"
	if bool(st.get("has_pickaxe", false)): return "digger_pickaxe.png"
	if zd != null:
		match zd.zombie_id:
			"bucket", "duck_bucket": return "bucket_dmg1.png"
			"frost_bucket": return "frost_bucket_dmg1.png"
			"screendoor": return "screendoor_dmg1.png"
			"football": return "football_helmet_dmg1.png"
			"frontyard_tackle_captain": return "frontyard_tackle_captain_helmet_chip.png"
			"ladder": return "ladder_prop.png"
			"canal_sailor": return "canal_sailor_dmg1.png"
	return "screendoor_dmg1.png" if target.has_meta("iz_vault_shield") else ""


func _get_target_part_offset(target: Node2D, zd: ZombieData) -> Vector2:
	var layout: = ZombieVisualAssets.get_sprite_layout(zd.zombie_id if zd != null else "bucket")
	var off: Vector2 = layout.get("armor_offset", Vector2(0.0, -44.0)) as Vector2
	if zd != null and zd.zombie_id == "duck_bucket" and bool(target.get_meta("_water_submerged", false)): off.y += 20.0
	if off == Vector2.ZERO: off = Vector2(0.0, -42.0)
	return off * target.scale


func _spawn_pulled_metal_fx(part_file: String, start_world: Vector2, slot_idx: int, cap: int) -> void :
	if part_file == "": return
	var path: = "res://assets/zombies/parts/" + part_file
	if not ResourceLoader.exists(path): return
	var tex: = VisualAssets.get_texture(path)
	if tex == null: return
	var sp: = Sprite2D.new()
	sp.name = "HeldMetal_%d" % slot_idx
	sp.texture = tex
	sp.z_index = 4
	var local_start: = to_local(start_world)
	var crown_x: = (-8.0 if slot_idx == 0 else 16.0) if cap >= 2 else 6.0
	var crown_pos: = Vector2(crown_x, -26.0)
	var end_sc: = 0.38 if part_file in ["screendoor_dmg1.png", "ladder_prop.png"] else (0.64 if part_file in ["pogo_stick.png", "digger_pickaxe.png"] else 0.56)
	sp.position = local_start
	sp.scale = Vector2(end_sc * 1.25, end_sc * 1.25)
	add_child(sp)
	_held_sprites.append(sp)
	var tw: = sp.create_tween()
	tw.tween_method(func(t: float) -> void:
		if not is_instance_valid(sp): return
		var p: = local_start.lerp(crown_pos, t)
		p.y -= sin(t * PI) * 34.0
		sp.position = p
		sp.rotation = lerpf(0.0, TAU - 0.18, t)
		var sc: = lerpf(end_sc * 1.25, end_sc, t)
		sp.scale = Vector2(sc, sc)
	, 0.0, 1.0, 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void:
		if is_instance_valid(sp) and is_inside_tree():
			sp.rotation = -0.18
			FeedbackFX.spawn_hit_spark(get_parent() if get_parent() != null else self, global_position + crown_pos, Color(0.65, 0.92, 1.0))
	)


func _clear_held_metals(animate: bool) -> void :
	for sp in _held_sprites:
		if not is_instance_valid(sp): continue
		if animate and is_inside_tree():
			var tw: = sp.create_tween().set_parallel(true)
			tw.tween_property(sp, "scale", Vector2.ZERO, 0.18)
			tw.tween_property(sp, "modulate:a", 0.0, 0.18)
			tw.chain().tween_callback(sp.queue_free)
		else:
			sp.queue_free()
	_held_sprites.clear()


func on_lightning_absorbed(tree: SceneTree, gm: Node, soil: Object) -> Array:
	digest_timer = 0.0
	held_count = 0
	_clear_held_metals(true)
	if anim_sprite and anim_sprite.sprite_frames and anim_sprite.sprite_frames.has_animation("attack"):
		anim_sprite.play("attack")
		_revert_timer = 0.55
	if gm != null:
		FeedbackFX.spawn_ring_burst(gm, position, Color(0.45, 0.92, 1.0, 0.95), 62.0, 0.28)
		FeedbackFX.spawn_floating_text(gm, position + Vector2(0, -46), "引雷感电", Color(0.52, 0.96, 1.0), 16)
	return _trigger_chain_lightning(tree, gm, soil, 65.0)


func _trigger_chain_lightning(tree: SceneTree, gm: Node, soil: Object, base_dmg: float) -> Array:
	if tree == null:
		return []
	var cands: Array[Node2D] = []
	for zv in tree.get_nodes_in_group("zombies"):
		var z: = zv as Node2D
		if z != null and is_instance_valid(z) and bool(z.get("is_active")) and z.position.distance_to(position) <= 380.0:
			cands.append(z)
	cands.sort_custom( func(a: Node2D, b: Node2D) -> bool: return a.position.distance_squared_to(position) < b.position.distance_squared_to(position))
	var pts: Array = [position + Vector2(0, -18)]
	var grid: = _get_grid_manager()
	var env: = tree.get_first_node_in_group("environment_controller")
	for i in range(mini(3, cands.size())):
		var t: = cands[i]
		pts.append(t.position)
		var wet: = false
		if grid != null:
			var gp: = grid.world_to_grid(t.position)
			var is_w: = grid.get_terrain_at(gp.y, gp.x) == TerrainRule.TerrainType.WATER
			var plv: = 0
			if soil != null and soil.has_method("get_cell_state"):
				plv = int((soil.call("get_cell_state", gp.y, gp.x) as Dictionary).get("puddle_level", 0))
			wet = is_w or plv >= 1
		var mult: = 1.5 if wet else 1.0
		t.call("take_damage", base_dmg * mult, "electric")
		if is_instance_valid(t) and bool(t.get("is_active")) and t.has_method("apply_stun"):
			t.call("apply_stun", 0.5, "lightning")
	if env != null and env.has_method("add_chain_arc") and pts.size() >= 2:
		env.call("add_chain_arc", pts)
	return pts
