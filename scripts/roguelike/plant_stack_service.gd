extends RefCounted
class_name PlantStackService

## 极简主义大脑升级特性的同名叠种逻辑与数值增益服务（零 Autoload 静态引用）

const DMG_PER_STACK := 0.28
const SPD_PER_STACK := 0.15
const HP_PER_STACK := 0.35
const SUN_PER_STACK := 0.25


static func _rd(run_data: Node = null) -> Node:
	if run_data != null:
		return run_data
	var ml := Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("RunData") if (ml and ml.root) else null


static func get_stack_level(plant: Node) -> int:
	if plant == null or not is_instance_valid(plant):
		return 0
	return maxi(0, int(plant.get_meta("minimalist_stacks", 0)))


static func can_stack_on_cell(cell: Node, pd: PlantData, run_data: Node = null) -> bool:
	if cell == null or pd == null:
		return false
	var rd := _rd(run_data)
	if BrainTraitService.get_active_brain_id(rd) != "minimalist":
		return false
	var cap := BrainLevelTraitService.get_minimalist_stack_cap(rd)
	if cap <= 0:
		return false
	if pd.plant_type == "bomber" or CarrierHelper.is_carrier_data(pd) or CellSlotHelper.is_shell_data(pd) or CellSlotHelper.is_upgrade_card(pd):
		return false
	var target := cell.get("current_plant") as Node
	if target == null or not is_instance_valid(target) or not bool(target.get("is_active")):
		return false
	var t_pd := target.get("plant_data") as PlantData
	if t_pd == null or t_pd.plant_id != pd.plant_id:
		return false
	return get_stack_level(target) < cap


static func get_stat_mult(plant: Node, stat: String) -> float:
	var st := get_stack_level(plant)
	if st <= 0:
		return 1.0
	match stat:
		"attack_damage", "explosion_damage":
			return 1.0 + DMG_PER_STACK * float(st)
		"attack_cooldown":
			return 1.0 / (1.0 + SPD_PER_STACK * float(st))
		"max_health":
			return 1.0 + HP_PER_STACK * float(st)
		"sun_production":
			return 1.0 + SUN_PER_STACK * float(st)
	return 1.0


static func refresh_stack_badge(plant: Node) -> void:
	if plant == null or not is_instance_valid(plant):
		return
	var stacks := get_stack_level(plant)
	var star := int(plant.get("star_level"))
	if plant.has_method("refresh_tier_badges"):
		plant.call("refresh_tier_badges")
	var anim := plant.get("anim_sprite") as AnimatedSprite2D
	if anim != null:
		var sc := minf(1.26, 1.06 + float(star - 1) * 0.04 + float(stacks) * 0.035)
		anim.scale = Vector2(sc, sc)


static func apply_stack_merge(gm: Node, cell: Node, slot_idx: int, eff_cost: int, run_data: Node = null) -> bool:
	if gm == null or cell == null:
		return false
	var target := cell.get("current_plant") as Node
	if target == null or not is_instance_valid(target):
		return false
	var rd := _rd(run_data)
	var stacks := get_stack_level(target) + 1
	target.set_meta("minimalist_stacks", stacks)
	var new_max := float(target.call("get_effective_stat", "max_health"))
	target.set("max_effective_health", new_max)
	target.set("current_health", new_max)
	if target.has_method("refresh_damage_visuals"): target.call("refresh_damage_visuals")
	if target.has_method("_update_health_bar"): target.call("_update_health_bar")
	refresh_stack_badge(target)

	Sfx.play("plant_place", 0.04)
	var wpos := (target as Node2D).position if target is Node2D else (cell as Node2D).position
	FeedbackFX.spawn_ring_burst(gm, wpos, Color(1.0, 0.86, 0.25, 0.92), 54.0, 0.30)
	FeedbackFX.spawn_floating_text(gm, wpos + Vector2(0, -34), "✦%d 叠种强化!" % stacks, Color(1.0, 0.90, 0.32), 16)
	var br := gm.get("brain_runtime") as Node
	if br != null and br.has_method("on_plant_placed"):
		br.call("on_plant_placed", target, cell.get("grid_pos"), eff_cost)
	if rd != null:
		rd.set("total_plants_placed", int(rd.get("total_plants_placed")) + 1)
	var t_pd := target.get("plant_data") as PlantData
	if t_pd != null:
		PlantUsageTracker.record_placed(t_pd.plant_id, eff_cost)
	BattleMetricsService.record_plant_placed()
	var hud := gm.get("hud") as Node
	if hud != null and hud.has_method("trigger_card_cooldown"):
		hud.call("trigger_card_cooldown", slot_idx)
	if gm.has_method("cancel_active_tool"):
		gm.call("cancel_active_tool")
	return true


static func get_hover_hint(grid: Node, gp: Vector2i, pd: PlantData, run_data: Node = null) -> String:
	if grid == null or not grid.has_method("get_cell"):
		return ""
	var cell := grid.call("get_cell", gp.y, gp.x) as Node
	if not can_stack_on_cell(cell, pd, run_data):
		return ""
	var cur := get_stack_level(cell.get("current_plant") as Node)
	return "✦叠种 %d->%d" % [cur, cur + 1]
