extends RefCounted
class_name IZombieCombatHooks




const JACK_DETONATE_DAMAGE: float = 99999.0
const JACK_TOUCH_FUSE: float = 1.2
const JACK_OPEN_DURATION: float = 0.65
const JACK_LOW_HP_RATIO: float = 0.4

const SAFE_NON_LETHAL_PLANTS: Array[String] = [
	"sunflower", 
	"sun_shroom", 
	"wallnut", 
	"tall_nut", 
	"pumpkin", 
	"marigold", 
	"lily_pad", 
	"flower_pot", 
	"plantern", 
	"umbrella_leaf", 
	"magnet_shroom", 
]

const SUN_PRODUCER_IDS: Array[String] = ["sunflower", "sun_shroom"]
const ANTI_AIR_IDS: Array[String] = ["starfruit", "cattail", "cactus", "snow_pea", "torchwood", "winter_melon"]
const CROSS_LANE_IDS: Array[String] = ["starfruit", "threepeater", "gloom_shroom", "cattail"]
const DEFENSIVE_LADDER_IDS: Array[String] = ["wallnut", "tall_nut", "pumpkin"]


static func get_plant_stat(plant: Node, stat: String) -> float:
	if plant == null:
		return 0.0
	var pd: = plant.get("plant_data") as PlantData
	if pd == null:
		return 0.0
	var raw_val: Variant = pd.get(stat)
	var base: = float(raw_val) if (raw_val is int or raw_val is float) else 0.0
	match stat:
		"max_health":
			return maxf(20.0, base * IZombieMode.plant_stat_mult)
		"attack_damage", "explosion_damage":
			return maxf(1.0, base * IZombieMode.plant_stat_mult) if base > 0.0 else 0.0
		"attack_cooldown":
			return clampf(base, 0.35, 10.0) if base > 0.0 else 0.0
		_:
			return base


static func setup_plant_for_izombie(plant: Node) -> void :
	if plant == null or not is_instance_valid(plant):
		return
	if plant.has_method("setup_for_izombie"):
		plant.call("setup_for_izombie")
	var pd: = plant.get("plant_data") as PlantData
	if pd == null:
		return
	if pd.plant_id == "sunflower":
		plant.set_meta("iz_sun_total", 150)
		plant.set_meta("iz_sun_death_bonus", 75)
		plant.set_meta("iz_sun_granted", 0)
		plant.set_meta("iz_sun_step", 25)
	elif pd.plant_id == "sun_shroom":
		plant.set_meta("iz_sun_total", 100)
		plant.set_meta("iz_sun_death_bonus", 50)
		plant.set_meta("iz_sun_granted", 0)
		plant.set_meta("iz_sun_step", 25)


static func on_plant_damaged(plant: Node, _amount: float, _attacker: Node) -> void :
	if plant == null or not is_instance_valid(plant) or not plant.has_meta("iz_sun_total"):
		return
	var total: = int(plant.get_meta("iz_sun_total", 0))
	var death_bonus: = int(plant.get_meta("iz_sun_death_bonus", 0))
	var granted: = int(plant.get_meta("iz_sun_granted", 0))
	var step: = maxi(1, int(plant.get_meta("iz_sun_step", 25)))
	var max_hp: = maxf(1.0, float(plant.get("max_effective_health")))
	var cur_hp: = maxf(0.0, float(plant.get("current_health")))
	var lost_ratio: = clampf(1.0 - cur_hp / max_hp, 0.0, 1.0)
	var chip_pool: = maxi(0, total - death_bonus)
	var target_granted: = mini(chip_pool, int(floor(lost_ratio * float(chip_pool) / float(step))) * step)
	if target_granted > granted:
		var delta_sun: = target_granted - granted
		plant.set_meta("iz_sun_granted", target_granted)
		_credit_manager_sun(delta_sun, (plant as Node2D).position if plant is Node2D else Vector2.ZERO)


static func on_plant_died(plant: Node) -> void :
	if plant == null or not is_instance_valid(plant) or not plant.has_meta("iz_sun_total"):
		return
	var total: = int(plant.get_meta("iz_sun_total", 0))
	var granted: = int(plant.get_meta("iz_sun_granted", 0))
	var rem: = maxi(0, total - granted) + IZombieRogueRuntime.get_sun_kill_bonus()
	plant.set_meta("iz_sun_granted", total)
	if rem > 0:
		_credit_manager_sun(rem, (plant as Node2D).position if plant is Node2D else Vector2.ZERO)


static func on_lethal_bite(plant: Node2D, attacker: Node) -> void :
	if not is_instance_valid(attacker) or not attacker.has_meta(IZombiePotionCombat.BITING):
		return
	if is_sun_producer(plant):
		if IZombiePotionCombat.consume_mark(attacker, IZombiePotionCombat.SUN_MARK):
			_credit_manager_sun(25, plant.position)
		IZombieUpgradeService.on_sun_plant_killed(plant, attacker)


static func on_digger_emerge(zb: ZombieBase) -> void :
	if zb == null or not is_instance_valid(zb):
		return
	if str(zb.get_meta("iz_star2_id", "")) in ["digger", IZombieLabCatalog.FUSE_DIGGER_JACK]:
		zb.current_armor_health += 80.0
		zb.trait_state["affix_bite_mult"] = minf(float(zb.trait_state.get("affix_bite_mult", 1.0)), 0.77)
		zb._update_health_bar()
	if zb.has_meta("iz_digger_jack") and not bool(zb.get_meta("iz_digger_jack_blasted", false)):
		zb.set_meta("iz_digger_jack_blasted", true)
		var grid: GridManager = zb._get_grid_manager()
		if grid != null:
			for pv: Variant in grid.get_all_plants():
				var p: PlantBase = pv as PlantBase
				if p != null and is_instance_valid(p) and p.is_active and p.position.distance_to(zb.position) <= 135.0:
					p.take_damage(900.0, zb)
		if zb.get_parent() != null:
			FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position, Color(1.0, 0.56, 0.18, 0.92), 135.0, 0.32)
			FeedbackFX.spawn_floating_text(zb.get_parent(), zb.position + Vector2(0.0, -48.0), "地裂爆破 900!", Color(1.0, 0.80, 0.28), 16)


static func _credit_manager_sun(amount: int, from_pos: Vector2) -> void :
	if amount <= 0:
		return
	var mgr: = IZombieMode.get_manager()
	if mgr != null and mgr.has_method("add_iz_sun"):
		mgr.call("add_iz_sun", amount, from_pos)


static func init_iz_jack_boom(zb: Node) -> void :
	if zb == null:
		return
	var st: Variant = zb.get("trait_state")
	if not (st is Dictionary):
		return
	var d: = st as Dictionary
	d["fuse"] = 999.0
	d["opening"] = false
	d["iz_touched_plant"] = false
	d["iz_touch_timer"] = JACK_TOUCH_FUSE
	d["iz_manual_detonate"] = false


static func process_iz_jack_boom(zb: ZombieBase, delta: float) -> bool:
	if zb == null or zb.zombie_data == null or not zb.is_active:
		return false
	if bool(zb.trait_state.get("opening", false)):
		var ot: = float(zb.trait_state.get("open_timer", 0.0)) - delta
		zb.trait_state["open_timer"] = ot
		if ot <= 0.0:
			ZombieTraits._detonate_jack_box(zb)
		return true
	if zb.is_eating:
		zb.trait_state["iz_touched_plant"] = true
	if bool(zb.trait_state.get("iz_touched_plant", false)):
		zb.trait_state["iz_touch_timer"] = float(zb.trait_state.get("iz_touch_timer", JACK_TOUCH_FUSE)) - delta
	var manual: = bool(zb.trait_state.get("iz_manual_detonate", false))
	var touch_ready: = bool(zb.trait_state.get("iz_touched_plant", false)) and float(zb.trait_state.get("iz_touch_timer", JACK_TOUCH_FUSE)) <= 0.0
	var max_hp: = zb.zombie_data.max_health * zb.custom_hp_mult
	var low_hp: = zb.current_health <= max_hp * JACK_LOW_HP_RATIO and zb.position.x < GridManager.GRID_START_X + 5.2 * GridManager.CELL_SIZE.x
	if manual or touch_ready or low_hp:
		zb.trait_state["opening"] = true
		zb.trait_state["open_timer"] = JACK_OPEN_DURATION
		zb.is_eating = false
		if zb.anim_sprite != null and zb.anim_sprite.sprite_frames != null and zb.anim_sprite.sprite_frames.has_animation("open"):
			zb.anim_sprite.play("open")
		_play_jack_open_sfx()
		ZombieTraits._spawn_rage_popup(zb, "!")
		return true
	return false


static func _play_jack_open_sfx() -> void :
	var ml: = Engine.get_main_loop()
	if ml is SceneTree:
		var am: = (ml as SceneTree).root.get_node_or_null("AudioManager")
		if am != null and am.has_method("play_sfx"):
			am.call("play_sfx", "jack_open", 0.05, -2.0)


static func is_plant_offensive_or_trap(plant: Node) -> bool:
	if plant == null or not is_instance_valid(plant):
		return false
	var pd: = plant.get("plant_data") as PlantData
	if pd == null:
		return false
	return not (pd.plant_id in SAFE_NON_LETHAL_PLANTS)


static func is_sun_producer(plant: Node) -> bool:
	if plant == null or not is_instance_valid(plant):
		return false
	var pd: = plant.get("plant_data") as PlantData
	return pd != null and (pd.plant_id in SUN_PRODUCER_IDS)


static func is_anti_air_plant_id(pid: String) -> bool:
	return pid in ANTI_AIR_IDS


static func is_cross_lane_threat_plant(plant: Node) -> bool:
	if plant == null or not is_instance_valid(plant):
		return false
	var pd: = plant.get("plant_data") as PlantData
	return pd != null and (pd.plant_id in CROSS_LANE_IDS)


static func is_defensive_ladder_plant(plant: Node) -> bool:
	if plant == null or not is_instance_valid(plant):
		return false
	var pd: = plant.get("plant_data") as PlantData
	return pd != null and (pd.plant_id in DEFENSIVE_LADDER_IDS)
