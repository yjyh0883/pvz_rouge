extends RefCounted
class_name PlantNeedBubble

## 禅境花园植物需求气泡（水滴/肥料/喷雾）与手势增益结算（严守 TintCompositor 与 <=180 行）

const BUBBLE_TEX := "res://assets/ui/zen_tools/speech_bubble.png"
const DROP_TEX := "res://assets/ui/zen_tools/water_drop.png"
const FERT_TEX := "res://assets/ui/zen_tools/need_fertilizer.png"
const SPRAY_TEX := "res://assets/ui/zen_tools/need_spray.png"
const NEGATIVE_STATUSES := ["waterlogged", "submerged", "scorched", "chilled", "dehydrated"]


static func get_stat_mult(plant: PlantBase, stat: String) -> float:
	if plant == null:
		return 1.0
	var mult := 1.0
	if float(plant.get_meta("_zen_water_t", 0.0)) > 0.0:
		if stat == "attack_cooldown": mult *= 0.85
		elif stat == "sun_production": mult *= 1.15
	if float(plant.get_meta("_zen_fert_t", 0.0)) > 0.0:
		if stat == "attack_cooldown": mult *= 0.62
		elif stat == "attack_damage": mult *= 1.35
		elif stat == "sun_production": mult *= 1.35
	return mult


static func is_eco_cleansed(plant: PlantBase) -> bool:
	return plant != null and float(plant.get_meta("_zen_cleanse_t", 0.0)) > 0.0


static func apply_water(plant: PlantBase, is_golden: bool) -> float:
	if plant == null or not is_instance_valid(plant) or not plant.is_active:
		return 0.0
	var ratio := 0.34 if is_golden else 0.28
	var before := plant.current_health
	plant.heal_eco(plant.max_effective_health * ratio)
	var healed := maxf(0.0, plant.current_health - before)
	if plant.eco_status in ["scorched", "dehydrated"]:
		plant.eco_status = ""
		plant.set_eco_status("")
	plant.eco_cold_exposure = 0.0
	if "dehydrate_timer" in plant:
		plant.set("dehydrate_timer", -1.0)
	plant.set_meta("_zen_water_t", 6.0)
	plant.set_tint_factor("zen_water", Color(0.84, 0.98, 1.08))
	sync_bubble(plant)
	return healed


static func apply_fertilizer(plant: PlantBase) -> void:
	if plant == null or not is_instance_valid(plant) or not plant.is_active:
		return
	plant.attack_timer = minf(plant.attack_timer, 0.02)
	plant.heal_eco(plant.max_effective_health * 0.15)
	plant.set_meta("_zen_fert_t", 8.0)
	plant.set_meta("want_fert", false)
	plant.set_tint_factor("zen_fert", Color(1.22, 1.14, 0.82))
	if plant.anim_sprite != null and plant.is_inside_tree():
		var base_s := 1.06 + float(plant.star_level - 1) * 0.04
		var tw := plant.create_tween()
		tw.tween_property(plant.anim_sprite, "scale", Vector2(base_s * 1.18, base_s * 1.18), 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(plant.anim_sprite, "scale", Vector2(base_s, base_s), 0.12)
	sync_bubble(plant)


static func apply_spray_cleanse(plant: PlantBase) -> void:
	if plant == null or not is_instance_valid(plant) or not plant.is_active:
		return
	if plant.eco_status in NEGATIVE_STATUSES:
		plant.eco_status = ""
		plant.set_eco_status("")
	plant.eco_cold_exposure = 0.0
	plant.set_meta("_zen_cleanse_t", 10.0)
	plant.heal_eco(plant.max_effective_health * 0.10)
	plant.set_tint_factor("zen_cleanse", Color(0.86, 1.14, 0.90))
	sync_bubble(plant)


static func _is_wet_environment(plant: PlantBase) -> bool:
	if plant == null:
		return false
	if plant.eco_status in ["waterlogged", "submerged"]:
		return true
	if not plant.is_inside_tree():
		return false
	var tree := plant.get_tree()
	if tree == null:
		return false
	var env := tree.get_first_node_in_group("environment_controller")
	if env != null:
		if env.has_method("get_weather_state"):
			var pri := str((env.call("get_weather_state") as Dictionary).get("primary", "clear"))
			if pri in ["rain", "thunderstorm"]:
				return true
		if env.has_method("get_cell_eco"):
			var eco := env.call("get_cell_eco", plant.grid_pos.y, plant.grid_pos.x) as Dictionary
			if int(eco.get("puddle_level", 0)) >= 1:
				return true
	var grid := tree.get_first_node_in_group("grid_manager")
	if grid != null and grid.has_method("get_terrain_at"):
		if int(grid.call("get_terrain_at", plant.grid_pos.y, plant.grid_pos.x)) == TerrainRule.TerrainType.WATER:
			return true
	return false


static func get_need_kind(plant: PlantBase) -> String:
	if plant == null or not plant.is_active or plant.max_effective_health <= 0.0:
		return ""
	if plant.eco_status in ["chilled", "waterlogged", "submerged"]:
		return "spray"
	if not _is_wet_environment(plant) and (plant.eco_status in ["scorched", "dehydrated"] or plant.current_health <= plant.max_effective_health * 0.60):
		return "water"
	if bool(plant.get_meta("want_fert", false)) and float(plant.get_meta("_zen_fert_t", 0.0)) <= 0.0:
		return "fertilizer"
	return ""


static func sync_bubble(plant: PlantBase) -> void:
	if plant == null or not is_instance_valid(plant):
		return
	var kind := get_need_kind(plant)
	plant.set_meta("_zen_need_kind", kind)
	var holder := plant.get_node_or_null("NeedBubble") as Node2D
	if kind == "":
		if holder != null:
			holder.visible = false
		return
	if holder == null:
		holder = Node2D.new()
		holder.name = "NeedBubble"
		holder.position = Vector2(22.0, -46.0)
		holder.z_index = 6
		var bg := Sprite2D.new()
		bg.name = "Bg"
		bg.texture = VisualAssets.get_texture(BUBBLE_TEX)
		bg.scale = Vector2(0.62, 0.62)
		holder.add_child(bg)
		var ico := Sprite2D.new()
		ico.name = "Icon"
		ico.position = Vector2(1.0, -2.0)
		ico.scale = Vector2(0.68, 0.68)
		holder.add_child(ico)
		plant.add_child(holder)
	var ico_sp := holder.get_node_or_null("Icon") as Sprite2D
	if ico_sp != null:
		var path := DROP_TEX if kind == "water" else (FERT_TEX if kind == "fertilizer" else SPRAY_TEX)
		ico_sp.texture = VisualAssets.get_texture(path)
		ico_sp.scale = Vector2(0.54, 0.54) if kind == "water" else Vector2(0.72, 0.72)
	holder.visible = true


static func tick_plant(plant: PlantBase, delta: float) -> void:
	if plant == null or not plant.is_active:
		return
	if _is_wet_environment(plant) and plant.eco_status in ["scorched", "dehydrated"]:
		plant.set_eco_status("")
	_tick_buff_timer(plant, "_zen_water_t", "zen_water", delta)
	_tick_buff_timer(plant, "_zen_fert_t", "zen_fert", delta)
	_tick_buff_timer(plant, "_zen_cleanse_t", "zen_cleanse", delta)
	var sync_t := float(plant.get_meta("_zen_need_tick", 0.0)) + delta
	if sync_t >= 0.45:
		sync_t = 0.0
		sync_bubble(plant)
	plant.set_meta("_zen_need_tick", sync_t)
	var holder := plant.get_node_or_null("NeedBubble") as Node2D
	if holder != null and holder.visible:
		var ph := float(plant.get_meta("_zen_bubble_ph", 0.0)) + delta * 3.8
		plant.set_meta("_zen_bubble_ph", ph)
		holder.position.y = -46.0 + sin(ph) * 2.5


static func _tick_buff_timer(plant: PlantBase, meta_key: String, tint_key: String, delta: float) -> void:
	var rem := float(plant.get_meta(meta_key, 0.0))
	if rem <= 0.0:
		return
	rem -= delta
	if rem <= 0.0:
		plant.set_meta(meta_key, 0.0)
		plant.clear_tint_factor(tint_key)
	else:
		plant.set_meta(meta_key, rem)
