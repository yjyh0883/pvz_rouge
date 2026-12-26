extends RefCounted
class_name SecretSeedBattleHooks

## 彩蛋种子战斗生命周期统一分发器（保持 GameManager / HUD 极简，零 Autoload 静态引用）


static func ensure_tray(hud: Node) -> void:
	if hud == null or hud.get_node_or_null("SecretSeedBattleTray") != null:
		return
	var tray := SecretSeedBattleTray.new()
	hud.add_child(tray)


static func on_battle_start(gm: GameManager, rd: Node, active_node: MapNode) -> void:
	SecretSeedPainful.reset_wave_counters()
	SecretSeedWaterworld.reset_wave_counters()
	SecretSeedBowling.reset_wave_counters()
	if gm == null or rd == null or not SecretSeedService.is_active(rd):
		if gm != null and gm.hud != null:
			var t0 := gm.hud.get_node_or_null("SecretSeedBattleTray")
			if t0 != null and t0.has_method("setup_for_battle"):
				t0.call("setup_for_battle", gm)
		return
	if SecretSeedService.get_id(rd) == "dave_chaos":
		var pair := SecretSeedService.roll_chaos_pair_for_node(rd, active_node)
		if "waterworld" in pair and gm.grid_manager != null:
			SecretSeedWaterworld.apply_water_terrain(gm.grid_manager, str(gm.get_meta("active_terrain_preset", "")), {})
		if gm.hud != null and gm.hud.has_method("show_toast") and pair.size() == 2:
			gm.hud.show_toast("混沌双规：%s + %s" % [SecretSeedCatalog.get_display_name(pair[0]), SecretSeedCatalog.get_display_name(pair[1])], Color(0.88, 0.50, 1.0))
	if SecretSeedService.has_rule("waterworld", rd):
		SecretSeedWaterworld.sync_waterworld_background(gm)
		SecretSeedWaterworld.spawn_opening_lilies(gm)
		SecretSeedWaterworld.tint_pool_cleaners(gm)
	if SecretSeedService.has_rule("blood_moon", rd):
		SecretSeedVampire.apply_blood_moon_tint(gm)
	if SecretSeedService.has_rule("mirror_lawn", rd):
		SecretSeedMirror.spawn_twin_power_tiles(gm)
	if SecretSeedService.has_rule("party_time", rd):
		SecretSeedParty.spawn_party_marigold(gm)
	if SecretSeedService.has_rule("bowling_nuts", rd):
		SecretSeedBowling.draw_foul_line(gm)
	if gm.hud != null:
		ensure_tray(gm.hud)
		var tray := gm.hud.get_node_or_null("SecretSeedBattleTray")
		if tray != null and tray.has_method("setup_for_battle"):
			tray.call("setup_for_battle", gm)


static func on_zombie_died(gm: Node, zombie: Node) -> void:
	if not SecretSeedService.is_active():
		return
	SecretSeedVampire.on_zombie_died(gm, zombie)
	SecretSeedMirror.on_zombie_died(gm, zombie)
	SecretSeedWaterworld.on_zombie_died(gm, zombie)


static func on_battle_victory(gm: Node, rd: Node) -> void:
	if not SecretSeedService.is_active(rd):
		return
	SecretSeedParty.on_battle_victory(gm, rd)
	if SecretSeedService.get_id(rd) == "dave_chaos" and SecretSeedService.has_upgrade("water_drift_treasure", rd) and not SecretSeedService.has_rule("waterworld", rd):
		if rd != null and rd.has_method("add_gold"):
			rd.call("add_gold", 18)


static func get_opening_sun_bonus(rd: Node) -> int:
	return SecretSeedVampire.get_opening_sun_bonus(rd)


static func get_sky_sun_interval_mult(rd: Node) -> float:
	return SecretSeedParty.get_sky_sun_interval_mult(rd)


static func can_skip_unit_cap(plant: Node) -> bool:
	return SecretSeedParty.is_party_marigold(plant)


static func clear_tray_selection(hud: Node) -> void:
	if hud == null:
		return
	var tray := hud.get_node_or_null("SecretSeedBattleTray")
	if tray != null and tray.has_method("clear_selection"):
		tray.call("clear_selection")
