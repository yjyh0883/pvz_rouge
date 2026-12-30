extends RefCounted
class_name PlantBadgePresenter

## 植物角标与血条显隐控制器（头顶版 + 融合版零图标变色风格）：
## - 等阶小牌：2~4 阶满血头顶极简小盾牌；受伤/悬停/刚种下 2.5s 向右展开细绿血条
## - Buff / 负面生态 / 受伤：全部改用 TintCompositor 本体变色与蔫萎表现，不再挂载头顶/脚底圆章图标
## - 悬停格子：显示轻量文字信息条 HoverInfoStrip

const REVEAL_DURATION := 2.5
const ECO_TINTS := {
	"waterlogged": Color(0.68, 0.86, 1.16),
	"submerged": Color(0.50, 0.68, 1.06),
	"scorched": Color(1.24, 0.72, 0.56),
	"chilled": Color(0.62, 0.88, 1.24),
	"buffed": Color(0.92, 1.16, 0.90),
	"dehydrated": Color(1.14, 0.96, 0.58),
}


static func trigger_tier_reveal(plant: PlantBase, duration: float = REVEAL_DURATION) -> void:
	if plant == null or not is_instance_valid(plant):
		return
	plant.set_meta("_tier_reveal_t", maxf(0.0, duration))
	sync_all(plant)


static func set_hovered(plant: Node, hovered: bool) -> void:
	if plant == null or not is_instance_valid(plant) or not (plant is PlantBase):
		return
	var pb := plant as PlantBase
	if bool(pb.get_meta("_cell_hovered", false)) == hovered:
		return
	pb.set_meta("_cell_hovered", hovered)
	sync_all(pb)


static func is_hovered(plant: PlantBase) -> bool:
	return plant != null and bool(plant.get_meta("_cell_hovered", false))


static func is_revealed(plant: PlantBase) -> bool:
	return plant != null and (is_hovered(plant) or float(plant.get_meta("_tier_reveal_t", 0.0)) > 0.0)


static func tick(plant: PlantBase, delta: float) -> void:
	if plant == null or not is_instance_valid(plant):
		return
	TacticianCommandHelper.sync_plant_runtime(plant)
	WaterUnitVisualHelper.tick_plant_visuals(plant, delta)
	UnitLevelPlate.tick_bar_fade(plant, delta)
	var rem := float(plant.get_meta("_tier_reveal_t", 0.0))
	if rem > 0.0:
		rem = maxf(0.0, rem - delta)
		plant.set_meta("_tier_reveal_t", rem)
		if rem <= 0.0:
			sync_all(plant)


static func apply_eco_tint(plant: PlantBase, status: String) -> void:
	if plant == null:
		return
	var col_v: Variant = ECO_TINTS.get(status, null)
	if col_v is Color:
		plant.set_tint_factor("eco", col_v as Color)
	else:
		plant.clear_tint_factor("eco")


static func sync_all(plant: PlantBase) -> void:
	if plant == null or not is_instance_valid(plant):
		return
	WaterUnitVisualHelper.sync_unit_night_tint(plant)
	var full_hp := plant.current_health >= plant.max_effective_health - 0.1
	var show_bar := not full_hp
	var show_crest := plant.star_level >= 2
	UnitLevelPlate.sync_plant_plate(plant, show_bar, show_crest)
	CellStackPlate.sync_cell_for_plant(plant)

	if plant.star_label != null:
		var any_vis := false
		for ch in plant.star_label.get_children():
			var c := ch as Control
			if c == null:
				continue
			var is_stack := bool(c.get_meta("is_stack_badge", false))
			c.visible = is_stack
			if c.visible:
				any_vis = true
		plant.star_label.visible = any_vis

	if plant._eco_badge != null:
		plant._eco_badge.visible = false
	var old_strip := plant.get_node_or_null("HoverInfoStrip") as Control
	if old_strip != null:
		old_strip.visible = false


static func _sync_hover_info(plant: PlantBase) -> void:
	# 逐植物 HoverInfoStrip 已统一收口至 CellPlantDetailCard
	var panel := plant.get_node_or_null("HoverInfoStrip") as PanelContainer
	if panel != null:
		panel.visible = false
