extends RefCounted
class_name CurseItemEffects



const BONE_ARMOR_FLAT: = 120.0
const SHACKLE_FREEZE_SEC: = 4.0


static func _tree() -> SceneTree:
	var ml: = Engine.get_main_loop()
	return ml as SceneTree if ml is SceneTree else null


static func _rd(run_data: Node = null) -> Node:
	if run_data != null and is_instance_valid(run_data):
		return run_data
	var t: = _tree()
	return t.root.get_node_or_null("RunData") if t != null else null


static func _has(item_id: String, rd: Node = null) -> bool:
	return not IZombieMode.is_active() and ItemRelicBonusHelper.has_item(item_id, rd)


static func apply_iron_carapace(zb: Node, rd: Node = null) -> void :
	if zb == null or not _has("curse_iron_carapace", rd):
		return
	var cur_armor: = float(zb.get("current_armor_health"))
	if cur_armor > 0.0:
		zb.set("current_armor_health", cur_armor * 1.5)
	else:
		zb.set("current_armor_health", BONE_ARMOR_FLAT)
		zb.set_meta("bone_armor", true)


static func get_armor_hit_mult(damage_type: String, rd: Node = null) -> float:
	if not _has("curse_iron_carapace", rd):
		return 1.0
	if damage_type in ["fume", "burn", "lob", "trap", "execute", "pierce", "crush"]:
		return 1.0
	return 0.85


static func get_extra_elites_bonus(rd: Node = null) -> int:
	return 3 if _has("curse_warlord_horn", rd) else 0


static func should_spawn_horn_elite(rng: RandomNumberGenerator, rd: Node = null) -> bool:
	if not _has("curse_warlord_horn", rd) or rng == null:
		return false
	return rng.randf() < 0.6


static func get_start_sun_penalty(rd: Node = null) -> int:
	return 50 if _has("curse_tax_collector", rd) else 0


static func get_shop_price_mult(rd: Node = null) -> float:
	return 1.25 if _has("curse_tax_collector", rd) else 1.0


static func apply_tax_after_wave(rd: Node) -> int:
	var r: = _rd(rd)
	if r == null or not _has("curse_tax_collector", r):
		return 0
	var g: = maxi(0, int(r.get("gold")))
	var tax: = int(round(float(g) * 0.12))
	if tax > 0:
		r.set("gold", maxi(0, g - tax))
	return tax


static func get_prep_delay_penalty(rd: Node = null) -> float:
	return 2.5 if _has("curse_frost_shackle", rd) else 0.0


static func on_plant_died_shackle(plant: Node, by_combat: bool, rd: Node = null) -> bool:
	if not by_combat or plant == null or not _has("curse_frost_shackle", rd):
		return false
	var pd: Resource = plant.get("plant_data") as Resource
	if pd == null:
		return false
	var pid: = str(pd.get("plant_id"))
	var tree: = _tree()
	var gm: = tree.get_first_node_in_group("game_manager") if tree != null else null
	var hud: = gm.get("hud") as Node if gm != null else null
	var cards: Variant = hud.get("plant_cards") if hud != null else null
	if not (cards is Array):
		return false
	var hit: = false
	for cv in (cards as Array):
		var c: = cv as Node
		if c != null and is_instance_valid(c) and str(c.get("plant_id")) == pid:
			var next_cd: = maxf(float(c.get("cooldown_remaining")), 0.0) + SHACKLE_FREEZE_SEC
			c.set("total_cooldown", maxf(float(c.get("total_cooldown")), next_cd))
			c.set("cooldown_remaining", next_cd)
			c.set("is_on_cooldown", true)
			var ov: = c.get("cooldown_overlay") as ColorRect
			if ov != null:
				ov.visible = true
				ov.color = Color(0.26, 0.56, 0.96, 0.68)
				ov.size.y = (c as Control).size.y
			hit = true
	return hit


static func is_eclipse_active(rd: Node = null) -> bool:
	return _has("curse_chaos_eclipse", rd)


static func get_zombie_speed_mult(rd: Node = null) -> float:
	return 1.15 if _has("curse_chaos_eclipse", rd) else 1.0


static func replace_clear_weather(primary: String, overlay: String, is_cold: bool, rng: RandomNumberGenerator) -> Dictionary:
	if primary in ["thunderstorm", "blizzard", "heatwave"]:
		return {"primary": primary, "overlay": overlay}
	if primary != "clear" and overlay == "dense_fog":
		return {"primary": primary, "overlay": overlay}
	var pool: Array[String] = ["thunderstorm", "blizzard", "heatwave", "overcast"]
	if is_cold: pool.append("blizzard")
	var next_p: = pool[rng.randi() % pool.size()] if rng != null else pool[0]
	return {"primary": next_p, "overlay": "dense_fog" if next_p == "overcast" else "none"}


static func eclipse_timeline(timeline: Array, is_cold: bool, rng: RandomNumberGenerator) -> Array:
	var result: Array = timeline.duplicate(true)
	if result.is_empty(): result.append({"primary": "clear", "overlay": "none", "duration": 30.0})
	for i: int in range(result.size()):
		var ph: Dictionary = result[i]
		var weather: = replace_clear_weather(str(ph.get("primary", "clear")), str(ph.get("overlay", "none")), is_cold, rng)
		ph["primary"] = weather["primary"];ph["overlay"] = weather["overlay"]
		ph["duration"] = clampf(float(ph.get("duration", 30.0)), 18.0, 35.0)
	if result.size() == 1:
		for i: int in range(12):
			var weather: = replace_clear_weather("clear", "none", is_cold, rng)
			result.append({"primary": weather["primary"], "overlay": weather["overlay"], "duration": 30.0})
	return result


static func get_weather_tick_mult(rd: Node = null) -> float:
	return 1.5 if _has("curse_chaos_eclipse", rd) else 1.0
