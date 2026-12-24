extends RefCounted
class_name ZombieDiscoTraits

## 迪斯科舞王（巨人级精英 disco_groove）、迪斯科伴舞（disco_backup）与经典舞王暗夜合舞逻辑

const GROOVE_INTERVAL := 4.5
const GROOVE_RADIUS := 220.0
const GROOVE_SPEED_MULT := 1.20
const GROOVE_DUR := 2.5
const GROOVE_HEAL_RATIO := 0.06
const GROOVE_DANCER_HEAL_RATIO := 0.12
const FLASH_RADIUS := 165.0
const FLASH_DELAY := 0.85
const BACKUP_FLASH_RADIUS := 85.0
const BACKUP_FLASH_DELAY := 0.35
const FLASH_ICD_MS := 3000
const SYNC_SPEED_MULT := 1.25
const SYNC_DUR := 1.6
const BLACKOUT_STUN := 1.2
const BLACKOUT_SLOW_AMT := 0.25
const BLACKOUT_SLOW_DUR := 3.0


static func init_zombie(zb: ZombieBase) -> void:
	if zb == null or zb.zombie_data == null:
		return
	var tr: String = zb.zombie_data.trait_id
	if tr == "disco_groove":
		zb.trait_state["summon_cd"] = 2.0
		zb.trait_state["summons_done"] = 0
		zb.trait_state["dancer_refs"] = []
		zb.trait_state["moonwalk_timer"] = 0.9
		zb.trait_state["mw_done"] = false
		zb.trait_state["groove_timer"] = GROOVE_INTERVAL
		zb.set_speed_factor("disco_entry", 2.4)
	elif tr == "dance_summon":
		var tree: SceneTree = zb.get_tree()
		if tree != null:
			var env: Node = tree.get_first_node_in_group("environment_controller")
			if env != null:
				var is_night: bool = str(env.get("time_of_day")) == "night"
				var is_fog: bool = env.has_method("has_active_fog") and bool(env.call("has_active_fog"))
				if is_night or is_fog:
					zb.trait_state["summon_cd"] = 1.8


static func apply_dance_sync_haste(zb: ZombieBase, dancers: Array) -> void:
	_apply_timed_speed_factor(zb, "dance_sync", SYNC_SPEED_MULT, SYNC_DUR)
	for d_v in dancers:
		var d: ZombieBase = d_v as ZombieBase
		if d != null and is_instance_valid(d) and d.is_active:
			_apply_timed_speed_factor(d, "dance_sync", SYNC_SPEED_MULT, SYNC_DUR)


static func process_state(zb: ZombieBase, delta: float) -> Variant:
	if zb == null or zb.zombie_data == null or zb.zombie_data.trait_id != "disco_groove":
		return null
	var mw_t: float = float(zb.trait_state.get("moonwalk_timer", 0.0))
	if mw_t > 0.0:
		mw_t -= delta
		zb.trait_state["moonwalk_timer"] = mw_t
		if mw_t <= 0.0 and not bool(zb.trait_state.get("mw_done", false)):
			zb.trait_state["mw_done"] = true
			zb.speed_factors.clear_factor("disco_entry")
			zb._sync_anim_speed()
	var is_summoning: bool = bool(zb.trait_state.get("summoning", false))
	if zb.is_active and zb.position.x < 1180.0 and not is_summoning:
		var gt: float = float(zb.trait_state.get("groove_timer", GROOVE_INTERVAL)) - delta
		if gt <= 0.0:
			gt = GROOVE_INTERVAL
			trigger_groove_pulse(zb)
		zb.trait_state["groove_timer"] = gt
	if is_summoning:
		var st: float = float(zb.trait_state.get("summon_anim_timer", 0.0)) - delta
		zb.trait_state["summon_anim_timer"] = st
		if st <= 0.0:
			zb.trait_state["summoning"] = false
			spawn_disco_dancers(zb)
			trigger_disco_flash(zb, FLASH_RADIUS, FLASH_DELAY)
			if zb.anim_sprite != null:
				zb.anim_sprite.play(ZombieDamageVisuals.get_anim_name(zb, ZombieTraits.get_walk_anim(zb)))
		return true
	var done: int = int(zb.trait_state.get("summons_done", 0))
	if done < 2 and not zb.is_eating and zb.position.x < 1080.0 and zb.position.x > 260.0:
		var cd: float = float(zb.trait_state.get("summon_cd", 2.0)) - delta
		zb.trait_state["summon_cd"] = cd
		if cd <= 0.0:
			zb.trait_state["summons_done"] = done + 1
			zb.trait_state["summon_cd"] = 8.0
			zb.trait_state["summoning"] = true
			zb.trait_state["summon_anim_timer"] = 0.9
			if zb.anim_sprite != null and zb.anim_sprite.sprite_frames != null and zb.anim_sprite.sprite_frames.has_animation("summon"):
				zb.anim_sprite.play("summon")
			if not zb.is_hidden_in_fog() and zb.get_parent() != null:
				FeedbackFX.spawn_floating_text(zb.get_parent(), zb.position + Vector2(0, -68), "炫彩开台!", Color(0.95, 0.42, 1.0), 16)
			return true
	return false


static func trigger_groove_pulse(zb: ZombieBase) -> int:
	if zb == null or not is_instance_valid(zb) or zb.get_tree() == null:
		return 0
	var buffed: int = 0
	for n in zb.get_tree().get_nodes_in_group("zombies"):
		var oz: ZombieBase = n as ZombieBase
		if oz == null or not is_instance_valid(oz) or not oz.is_active:
			continue
		if oz.position.distance_to(zb.position) > GROOVE_RADIUS:
			continue
		_apply_timed_speed_factor(oz, "disco_groove", GROOVE_SPEED_MULT, GROOVE_DUR)
		if oz.zombie_data != null:
			var max_hp: float = float(oz.get_meta("affix_max_hp")) if oz.has_meta("affix_max_hp") else (oz.zombie_data.max_health * oz.custom_hp_mult)
			var ratio: float = GROOVE_DANCER_HEAL_RATIO if oz.zombie_data.zombie_id == "disco_backup_dancer" else GROOVE_HEAL_RATIO
			oz.current_health = minf(max_hp, oz.current_health + max_hp * ratio)
			oz._update_health_bar()
		buffed += 1
	if not zb.is_hidden_in_fog() and zb.get_parent() != null:
		FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position, Color(0.95, 0.36, 1.0, 0.85), GROOVE_RADIUS * 0.72, 0.36)
		FeedbackFX.spawn_floating_text(zb.get_parent(), zb.position + Vector2(0, -68), "舞池节拍!", Color(0.95, 0.42, 1.0), 15)
	return buffed


static func spawn_disco_dancers(zb: ZombieBase) -> Array[ZombieBase]:
	var spawned: Array[ZombieBase] = []
	var parent: Node = zb.get_parent()
	var zd: ZombieData = DataRegistry.get_zombie("disco_backup_dancer")
	var ps: PackedScene = load("res://scenes/zombies/disco_backup_dancer.tscn") as PackedScene
	if parent == null or zd == null or ps == null:
		return spawned
	var alive_refs: Array = []
	for r_id in (zb.trait_state.get("dancer_refs", []) as Array):
		var obj: Object = instance_from_id(int(r_id))
		if obj != null and is_instance_valid(obj) and bool(obj.get("is_active")):
			alive_refs.append(int(r_id))
	var offsets: Array[Vector2] = [Vector2(0, -1), Vector2(0, 1), Vector2(-78, 0)]
	for off: Vector2 in offsets:
		if alive_refs.size() >= 3:
			break
		var nr: int = zb.row + int(off.y)
		if nr < 0 or nr >= GridManager.ROWS:
			continue
		var nx: float = clampf(zb.position.x + off.x, 260.0, 1240.0)
		var dancer: ZombieBase = ps.instantiate() as ZombieBase
		dancer.custom_hp_mult = zb.custom_hp_mult
		dancer.custom_speed_mult = zb.custom_speed_mult
		dancer.custom_dmg_mult = zb.custom_dmg_mult
		dancer.set_meta("disco_leader_id", zb.get_instance_id())
		dancer.setup(zd)
		dancer.row = nr
		dancer.position = Vector2(nx, GridManager.GRID_START_Y + float(nr) * GridManager.CELL_SIZE.y + GridManager.CELL_SIZE.y * 0.5)
		parent.add_child(dancer)
		if dancer.anim_sprite != null:
			BodyShaderHelper.play_ground_rise(dancer, dancer.anim_sprite, dancer.position.y + 34.0, 0.55)
		var sp: Node = zb.get_tree().get_first_node_in_group("zombie_spawner") if zb.get_tree() != null else null
		if sp != null and sp.get("total_spawn_count") != null:
			sp.set("total_spawn_count", int(sp.get("total_spawn_count")) + 1)
			sp.set("spawned_count", int(sp.get("spawned_count")) + 1)
		EventBus.zombie_spawned.emit(dancer)
		alive_refs.append(dancer.get_instance_id())
		spawned.append(dancer)
	zb.trait_state["dancer_refs"] = alive_refs
	Sfx.play("dancer_summon", 0.05, -3.0)
	Sfx.play("dirt_rise", 0.06, -4.0)
	return spawned


static func trigger_disco_flash(zb: ZombieBase, radius: float, base_delay: float, grid_override: GridManager = null) -> int:
	var grid: GridManager = grid_override if grid_override != null else zb._get_grid_manager()
	if grid == null:
		return 0
	var now_ms: int = BattleClock.now_ms()
	var resist: float = DlcItemEffects.get_delay_resist_mult()
	var affected: int = 0
	for plant in grid.get_all_plants():
		if not is_instance_valid(plant) or not plant.is_active:
			continue
		if plant.position.distance_to(zb.position) > radius:
			continue
		if int(plant.get_meta("_disco_delay_icd_ms", 0)) > now_ms:
			continue
		plant.set_meta("_disco_delay_icd_ms", now_ms + FLASH_ICD_MS)
		var delay: float = base_delay * resist * ElementStatusHelper.control_duration_mult(plant)
		plant.attack_timer += delay
		affected += 1
	if not zb.is_hidden_in_fog() and zb.get_parent() != null:
		FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position, Color(0.42, 0.94, 1.0, 0.85), radius, 0.28)
	return affected


static func on_death(zb: ZombieBase, grid: GridManager) -> void:
	if zb == null or zb.zombie_data == null:
		return
	var tr: String = zb.zombie_data.trait_id
	if tr == "disco_groove":
		var hit_any: bool = false
		for r_id in (zb.trait_state.get("dancer_refs", []) as Array):
			var d: ZombieBase = instance_from_id(int(r_id)) as ZombieBase
			if d == null or not is_instance_valid(d) or not d.is_active:
				continue
			d.apply_stun(BLACKOUT_STUN, "disco_blackout")
			d.apply_slow(BLACKOUT_SLOW_AMT, BLACKOUT_SLOW_DUR)
			hit_any = true
			if not d.is_hidden_in_fog() and d.get_parent() != null:
				FeedbackFX.spawn_hit_spark(d.get_parent(), d.position + Vector2(0, -18), Color(0.45, 0.90, 1.0))
		if hit_any and not zb.is_hidden_in_fog() and zb.get_parent() != null:
			FeedbackFX.spawn_floating_text(zb.get_parent(), zb.position + Vector2(0, -68), "断电冷场!", Color(0.45, 0.92, 1.0), 17)
	elif tr == "disco_backup":
		trigger_disco_flash(zb, BACKUP_FLASH_RADIUS, BACKUP_FLASH_DELAY, grid)


static func _apply_timed_speed_factor(zb: ZombieBase, key: String, mult: float, dur: float) -> void:
	if zb == null or not is_instance_valid(zb):
		return
	zb.set_speed_factor(key, mult)
	var stamp_key: String = "_disco_sf_stamp_" + key
	var stamp: int = int(zb.get_meta(stamp_key, 0)) + 1
	zb.set_meta(stamp_key, stamp)
	if zb.get_tree() != null:
		var tw: Tween = zb.create_tween()
		tw.tween_interval(dur)
		tw.tween_callback(func() -> void:
			if is_instance_valid(zb) and int(zb.get_meta(stamp_key, 0)) == stamp:
				zb.speed_factors.clear_factor(key)
				zb._sync_anim_speed()
		)
