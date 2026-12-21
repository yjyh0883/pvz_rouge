extends PlantBase
class_name MagnetShroom



const PULL_RANGE: = 300.0
const STRIP_AMOUNT: = 450.0
const BASE_DIGEST: = 15.0

var digest_timer: float = 0.0
var held_count: int = 0
var _revert_timer: float = 0.0


func setup_for_izombie() -> void :
	digest_timer = 0.0
	held_count = 0
	_sync_anim()


func _attack_process(delta: float) -> void :
	if _revert_timer > 0.0:
		_revert_timer -= delta
		if _revert_timer <= 0.0:
			_sync_anim()
	if digest_timer > 0.0:
		digest_timer -= delta
		if digest_timer <= 0.0:
			digest_timer = 0.0
			held_count = 0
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
		var has_armor_metal: = float(z.get("current_armor_health")) > 0.0 and zd != null and (zd.zombie_id in ["bucket", "frost_bucket", "screendoor", "football", "jackinthebox", "ladder", "canal_sailor"] or z.has_meta("iz_vault_shield"))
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
	var stripped_tool: = ZombieExtendedTraits.strip_metal_tool(target as ZombieBase) or ZombieMechanicTraits.try_magnet_strip(target as ZombieBase)
	var zd: = target.get("zombie_data") as ZombieData
	var st: Dictionary = target.get("trait_state") as Dictionary if target.get("trait_state") is Dictionary else {}
	var disarmed_jib: = false
	if not stripped_tool and zd != null and zd.trait_id == "jack_boom" and not bool(st.get("jack_disarmed", false)):
		st["jack_disarmed"] = true
		st["opening"] = false
		disarmed_jib = true
	elif not stripped_tool and target.has_method("strip_metal_armor"):
		var cur_armor: = float(target.get("current_armor_health"))
		if IZombieMode.is_active():
			target.call("strip_metal_armor", cur_armor)
		else:
			if bool(target.get("is_boss")):
				target.call("strip_metal_armor", maxf(STRIP_AMOUNT, cur_armor * 0.22))
			else:
				target.call("strip_metal_armor", cur_armor)
	if (stripped_tool or disarmed_jib) and not IZombieMode.is_active():
		EventBus.sun_collected.emit(15)
		if get_parent() != null:
			FeedbackFX.spawn_floating_text(get_parent(), target.position + Vector2(0, -68), "+15阳光 缴械", Color(1.0, 0.92, 0.35), 14)
	held_count += 1
	if get_parent() != null:
		FeedbackFX.spawn_ring_burst(get_parent(), target.position, Color(0.55, 0.85, 1.0, 0.85), 38.0, 0.22)
		FeedbackFX.spawn_floating_text(get_parent(), target.position + Vector2(0, -48), "缴械八音盒" if disarmed_jib else "吸除铁甲", Color(0.65, 0.9, 1.0), 14)
	Sfx.play("magnet_pull", 0.06, 0.0)
	if anim_sprite and anim_sprite.sprite_frames and anim_sprite.sprite_frames.has_animation("attack"):
		anim_sprite.play("attack")
		_revert_timer = 0.42
	if held_count >= cap:
		var tod: = str(WeatherAdaptability.get_weather_snapshot(self).get("time_of_day", "day"))
		digest_timer = BASE_DIGEST * (0.75 if tod == "night" else 1.0)


func on_lightning_absorbed(tree: SceneTree, gm: Node, soil: Object) -> Array:
	digest_timer = 0.0
	held_count = 0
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
		if wet and gm != null:
			FeedbackFX.spawn_floating_text(gm, t.position + Vector2(0, -54), "1.5×感电", Color(0.45, 0.94, 1.0), 14)
	if env != null and env.has_method("add_chain_arc") and pts.size() >= 2:
		env.call("add_chain_arc", pts)
	return pts
