extends RefCounted
class_name ZombieTraits

## 僵尸特性与变体染色辅助器（让新僵尸直接复用 ZombieBase）


static func get_base_tint(zombie_id: String, is_golden: bool, is_enraged: bool) -> Color:
	if zombie_id == "yeti_treasure":
		return Color(0.92, 0.98, 1.25, 1.0)
	if is_golden:
		return Color(1.25, 1.05, 0.35, 1.0)
	if is_enraged:
		return Color(1.30, 0.68, 0.68, 1.0)
	match zombie_id:
		"frost_cone":
			return Color(0.68, 0.90, 1.15, 1.0)
		"frost_bucket":
			return Color(0.58, 0.86, 1.25, 1.0)
		"night_sprinter":
			return Color(0.76, 0.62, 1.18, 1.0)
		_:
			return Color.WHITE


static func on_armor_broken(zb: ZombieBase) -> void:
	if zb == null or zb.anim_sprite == null:
		return
	var trait_id := zb.zombie_data.trait_id if zb.zombie_data else ""
	if trait_id == "enrage_on_break":
		zb.is_enraged = true
		zb.speed *= 2.15
		zb.anim_sprite.sprite_frames = VisualAssets.get_zombie_frames("newspaper_angry")
		zb.anim_sprite.speed_scale = 1.55
		zb.anim_sprite.modulate = get_base_tint(zb.zombie_data.zombie_id, zb.is_golden, true)
		zb.anim_sprite.play(ZombieDamageVisuals.get_anim_name(zb, "eat" if zb.is_eating else "walk"))
		Sfx.play("newspaper_rip", 0.04)
		ZombieDamageVisuals.sync_damage_state(zb)
		_spawn_rage_popup(zb)
		return
	Sfx.play("armor_break", 0.08)
	zb.anim_sprite.sprite_frames = VisualAssets.get_zombie_frames("basic")
	zb.anim_sprite.play(ZombieDamageVisuals.get_anim_name(zb, "eat" if zb.is_eating else "walk"))
	ZombieDamageVisuals.sync_damage_state(zb)


static func adjust_slow_amount(zb: ZombieBase, amount: float) -> float:
	if zb != null and zb.zombie_data != null and zb.zombie_data.trait_id == "night_haste":
		return amount * 0.5
	return amount


static func get_bite_cooldown(zb: ZombieBase) -> float:
	if zb == null or zb.zombie_data == null:
		return 1.0
	var base := zb.zombie_data.attack_cooldown
	return base * 0.62 if zb.is_enraged else base


static func on_death(zb: ZombieBase, grid: GridManager) -> void:
	if zb == null or zb.zombie_data == null or grid == null:
		return
	if zb.zombie_data.trait_id == "frost_aura":
		for plant in grid.get_all_plants():
			if is_instance_valid(plant) and plant.position.distance_to(zb.position) <= 130.0:
				plant.attack_timer += 0.8


static func get_fog_visibility(zb: ZombieBase) -> float:
	if zb == null or zb.get_tree() == null:
		return 1.0
	var env := zb.get_tree().get_first_node_in_group("environment_controller")
	if env != null and env.has_method("get_fog_visibility_at"):
		return float(env.call("get_fog_visibility_at", zb.position))
	return 1.0


static func process_terrain_hazard(zb: ZombieBase, grid: GridManager, delta: float) -> void:
	if zb == null or grid == null or not zb.is_active:
		return
	var col := clampi(int((zb.position.x - GridManager.GRID_START_X) / GridManager.CELL_SIZE.x), 0, GridManager.COLS - 1)
	var dps := TerrainRule.get_zombie_burn_dps(grid.get_terrain_at(zb.row, col))
	if dps <= 0.0:
		zb.lava_burn_timer = 0.0
		return
	zb.lava_burn_timer += delta
	if zb.lava_burn_timer >= 0.5:
		zb.lava_burn_timer -= 0.5
		zb.take_damage(dps * 0.5, "burn")
		if zb.is_active and not zb.is_hidden_in_fog() and zb.get_parent():
			FeedbackFX.spawn_hit_spark(zb.get_parent(), zb.position + Vector2(0, 12), Color(1.0, 0.45, 0.12))


static func _spawn_rage_popup(zb: ZombieBase) -> void:
	if zb.is_hidden_in_fog():
		return
	var p := zb.get_parent()
	if p == null:
		return
	var lbl := Label.new()
	lbl.position = zb.position + Vector2(-12, -72)
	lbl.text = "怒!"
	lbl.add_theme_font_size_override("font_size", 20)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.25, 0.22))
	lbl.add_theme_color_override("font_outline_color", Color(0.18, 0.02, 0.02))
	lbl.add_theme_constant_override("outline_size", 4)
	p.add_child(lbl)
	var tw := lbl.create_tween().set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 26.0, 0.55)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.55)
	tw.chain().tween_callback(lbl.queue_free)
