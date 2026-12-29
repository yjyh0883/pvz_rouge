extends RefCounted
class_name ElementStatusHelper

const FIRE_ARMOR_MULT := 1.15
const BRITTLE_MULT := 1.10
const BRITTLE_MS := 2000
const FROST_CHAIN_MS := 3500
const CONTROL_RESIST := 0.70
const COOL_INTERVAL_MULT := 0.95

static func armor_mult(z: Node, kind: String) -> float:
	if z is ZombieBase and EarlyBossCombat.id(z)=="frost_rime_guard" and (kind in ["burn","fire"] or bool(z.get_meta("element_scorch_hit",false))): return 1.35
	return FIRE_ARMOR_MULT if (kind in ["burn", "fire"] or bool(z.get_meta("element_scorch_hit", false))) else 1.0

static func vulnerability_mult(z: Node) -> float:
	return BRITTLE_MULT if BattleClock.now_ms() < maxi(int(z.get_meta("element_brittle_until", 0)), int(z.get_meta("element_steam_until", 0))) else 1.0

static func is_frost_projectile(p: Node) -> bool:
	return not bool(p.get_meta("element_steam", false)) and bool(p.get_meta("element_frost", false)) and float(p.get("slow_effect")) > 0.0

static func apply_projectile_slow(p: Node, z: Node, amt: float, dur: float, is_splash: bool) -> void:
	if amt <= 0.0 or not is_instance_valid(z) or not bool(z.get("is_active")) or not z.has_method("apply_slow"):
		return
	var is_frost: bool = is_frost_projectile(p)
	var src: String = ("frost_lob" if bool(p.get("is_lobbed")) else ("frost_splash" if is_splash else "frost_direct")) if is_frost else (str(p.get("damage_type_override")) if str(p.get("damage_type_override")) != "" else "proj_slow")
	if bool(z.call("apply_slow", amt, dur, src)) and is_frost:
		mark_cold(z)


static func mark_cold(z: Node) -> void:
	if not is_instance_valid(z) or not bool(z.get("is_active")) or not ZombieSlowSlotsHelper.has_active_frost_slow(z): return
	var now := BattleClock.now_ms()
	var count := 1 if now > int(z.get_meta("element_frost_chain_until", 0)) else int(z.get_meta("element_frost_hits", 0)) + 1
	z.set_meta("element_frost_hits", mini(count, 3))
	z.set_meta("element_frost_chain_until", now + FROST_CHAIN_MS)
	if not z.has_meta("element_frost_since"): z.set_meta("element_frost_since", now)
	if count >= 3: z.set_meta("element_brittle_until", now + BRITTLE_MS)

static func tick(z: Node, _delta: float) -> void:
	var now := BattleClock.now_ms()
	HeavyOrdnanceService.tick_zombie_gravity(z, _delta)
	if z.has_meta("element_frost_since"):
		if not ZombieSlowSlotsHelper.has_active_frost_slow(z):
			z.remove_meta("element_frost_since")
			z.remove_meta("element_frost_hits")
		elif now - int(z.get_meta("element_frost_since")) >= 2000:
			z.set_meta("element_brittle_until", now + BRITTLE_MS)
	if z.has_meta("element_scorch_next") and now >= int(z.get_meta("element_scorch_next")):
		var ticks := int(z.get_meta("element_scorch_ticks", 0))
		if ticks > 0 and bool(z.get("is_active")):
			z.set_meta("element_scorch_ticks", ticks - 1)
			z.set_meta("element_scorch_next", now + 1000)
			z.call("take_damage", float(z.get_meta("element_scorch_damage", 0.0)), "burn")
		else: z.remove_meta("element_scorch_next")

static func ignite_other(p: Node, fire_mult: float = 1.0) -> void:
	if bool(p.get_meta("element_scorched", false)): return
	p.set_meta("element_scorched", true)
	p.set("damage", float(p.get("damage")) * (1.0 + 0.15 * clampf(fire_mult, 0.0, 1.0)))
	var sp := p.get_node_or_null("Sprite2D") as Sprite2D
	if sp != null: sp.self_modulate = Color(1.0, 0.72, 0.42)

static func steam(p: Node) -> void:
	if bool(p.get_meta("element_steam", false)): return
	p.set_meta("element_steam", true)
	p.set("slow_effect", 0.0)
	p.set("splash_slow", 0.0)
	p.set("damage", float(p.get("damage")) * 1.25)
	p.set("splash_radius", maxf(float(p.get("splash_radius")), 45.0))
	p.set("splash_damage_ratio", maxf(float(p.get("splash_damage_ratio")), 0.25))
	var sp := p.get_node_or_null("Sprite2D") as Sprite2D
	if sp != null:
		var ptex := VisualAssets.get_texture("res://assets/effects/pea.png")
		if ptex != null: sp.texture = ptex
		sp.self_modulate = Color.WHITE
	var rect := p.get_node_or_null("SpriteRect") as ColorRect
	if rect != null: rect.color = Color(0.35, 0.88, 0.28)
	if p is Node2D: FlameFXHelper.attach_steam_trail(p as Node2D)

static func deal_projectile_hit(p: Node, z: Node, amount: float, kind: String, direct: bool) -> void:
	var scorched := bool(p.get_meta("element_scorched", false))
	var is_fire_pea := bool(p.get_meta("is_fire_pea", false))
	if scorched: z.set_meta("element_scorch_hit", true)
	if is_fire_pea: z.set_meta("_last_hit_fire_pea", true)
	elif z.has_meta("_last_hit_fire_pea"): z.remove_meta("_last_hit_fire_pea")
	z.call("take_damage", amount, kind, direct)
	if not is_instance_valid(z): return
	if z.has_meta("_last_hit_fire_pea"): z.remove_meta("_last_hit_fire_pea")
	if scorched:
		z.remove_meta("element_scorch_hit")
		if bool(z.get("is_active")):
			z.set_meta("element_scorch_damage", amount * 0.05)
			z.set_meta("element_scorch_ticks", 2)
			if not z.has_meta("element_scorch_next"): z.set_meta("element_scorch_next", BattleClock.now_ms() + 1000)
	if bool(p.get_meta("element_steam", false)) and bool(z.get("is_active")):
		z.set_meta("element_steam_until", BattleClock.now_ms() + BRITTLE_MS)
		if p.get_parent() != null and not (z.has_method("is_hidden_in_fog") and bool(z.call("is_hidden_in_fog"))):
			FlameFXHelper.spawn_steam_burst(p.get_parent(), (z as Node2D).position + Vector2(0.0, -16.0), 54.0)

static func _near(plant: Node, ids: Array, diagonal: bool) -> bool:
	if plant == null or not plant.is_inside_tree(): return false
	var grid := plant.get_tree().get_first_node_in_group("grid_manager")
	if grid == null: return false
	var gp: Vector2i = plant.get("grid_pos")
	for v in grid.call("get_all_plants"):
		var p := v as Node
		if p == null or p == plant or not is_instance_valid(p) or not bool(p.get("is_active")): continue
		var pd := p.get("plant_data") as PlantData
		if pd == null or not pd.plant_id in ids: continue
		var d: Vector2i = (p.get("grid_pos") as Vector2i) - gp
		if (maxi(absi(d.x), absi(d.y)) if diagonal else absi(d.x) + absi(d.y)) <= 1: return true
	return false

static func control_duration_mult(plant: Node) -> float:
	if plant == null or not is_instance_valid(plant): return 1.0
	var primary := str(WeatherAdaptability.get_weather_snapshot(plant).get("primary", "clear"))
	var eco := WeatherAdaptability.get_cell_eco_for_plant(plant, WeatherAdaptability._get_env(plant))
	if primary in ["snow", "blizzard"] or float(WeatherAdaptability.get_weather_snapshot(plant).get("ambient_temp", 22.0)) < 5.0 or int(eco.get("temp_zone", 2)) < SoilEcologyService.TempZone.COMFORT: return 1.0
	return CONTROL_RESIST if _near(plant, ["torchwood"], true) else 1.0

static func adjust_control_speed(plant: Node, mult: float) -> float:
	# Preserve the full penalty when no heat source is nearby; shorten equivalent attack delay.
	return 1.0 / (1.0 + (1.0 / maxf(0.01, mult) - 1.0) * control_duration_mult(plant))

static func has_cool_aura(plant: Node) -> bool:
	var primary := str(WeatherAdaptability.get_weather_snapshot(plant).get("primary", "clear"))
	if primary == "heatwave" or float(WeatherAdaptability.get_weather_snapshot(plant).get("ambient_temp", 22.0)) >= 32.0: return false
	return _near(plant, ["snow_pea", "winter_melon"], false)


static func sync_lava_health(p: Node) -> void:
	if p == null or not is_instance_valid(p) or not p.is_inside_tree() or bool(p.get_meta("temp_carrier", false)): return
	var lava := int(p.get("cell_terrain")) == TerrainRule.TerrainType.LAVA_TILE
	if not lava and not p.has_meta("element_lava_adapted"): return
	var active := lava and has_cool_aura(p)
	# The carrier already cancels this penalty when a flowerpot is present.
	active = active and str(p.get("carrier_id")) != "flower_pot"
	if active == bool(p.get_meta("element_lava_adapted", false)) and not lava: return
	var old := float(p.get("max_effective_health"))
	var next := float(p.call("get_effective_stat", "max_health"))
	if old > 0 and next > 0 and not is_equal_approx(old, next):
		p.set("current_health", clampf(float(p.get("current_health")) / old * next, 0.0, next))
		p.set("max_effective_health", next)
		p.call("_update_health_bar")
	p.set_meta("element_lava_adapted", active)
