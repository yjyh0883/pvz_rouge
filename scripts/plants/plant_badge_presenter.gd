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
	var revealed := is_revealed(plant)
	var pd := plant.plant_data
	var is_carrier := (pd != null and pd.plant_id in ["flower_pot", "lily_pad"]) or bool(plant.get_meta("temp_carrier", false))
	var full_hp := plant.current_health >= plant.max_effective_health - 0.1
	var hovered := is_hovered(plant)
	var injured_marker := (not full_hp) and PlantDamageVisuals.uses_marker_damage_visuals(plant)
	var heavy_hurt := int(plant.damage_stage) >= 2 and (not full_hp)
	var show_bar := false
	var show_crest := false
	if is_carrier:
		show_bar = (not full_hp) or hovered
		show_crest = hovered or ((not full_hp) and plant.star_level >= 2)
	else:
		show_bar = injured_marker or heavy_hurt or hovered or (revealed and not full_hp)
		show_crest = hovered or (plant.star_level >= 2) or (not full_hp)
	UnitLevelPlate.sync_plant_plate(plant, show_bar, show_crest)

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
	_sync_hover_info(plant)


static func _sync_hover_info(plant: PlantBase) -> void:
	var panel := plant.get_node_or_null("HoverInfoStrip") as PanelContainer
	if not is_hovered(plant):
		if panel != null:
			panel.visible = false
		return
	var parts: Array[String] = []
	if plant.is_imitater_copy:
		parts.append("模仿者")
	if plant.inscription != "":
		var ins_def := CardInscriptionService.get_def(plant.inscription)
		if not ins_def.is_empty():
			parts.append(str(ins_def.get("name", plant.inscription)))
	var stacks := PlantStackService.get_stack_level(plant)
	if stacks > 0:
		parts.append("叠种×%d" % stacks)
	if plant.eco_status != "":
		var meta := UnitBadgeVisuals.ECO_META.get(plant.eco_status, {}) as Dictionary
		var eco_txt := str(meta.get("tip", plant.eco_status)).split("：")[0]
		parts.append(eco_txt)
	parts.append("%d/%d" % [maxi(0, int(round(plant.current_health))), maxi(1, int(round(plant.max_effective_health)))])
	if panel == null:
		panel = PanelContainer.new()
		panel.name = "HoverInfoStrip"
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.z_as_relative = false
		panel.z_index = 40
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.08, 0.07, 0.05, 0.90)
		sb.border_color = Color(0.76, 0.62, 0.30, 0.92)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(5)
		sb.content_margin_left = 7; sb.content_margin_right = 7
		sb.content_margin_top = 3; sb.content_margin_bottom = 3
		panel.add_theme_stylebox_override("panel", sb)
		var lbl := Label.new()
		lbl.name = "Text"
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.add_theme_color_override("font_color", Color(0.98, 0.95, 0.84))
		panel.add_child(lbl)
		plant.add_child(panel)
	var text_lbl := panel.get_node_or_null("Text") as Label
	if text_lbl != null:
		text_lbl.text = " · ".join(parts)
	panel.reset_size()
	panel.position = Vector2(-panel.size.x * 0.5, -80.0)
	panel.visible = true
