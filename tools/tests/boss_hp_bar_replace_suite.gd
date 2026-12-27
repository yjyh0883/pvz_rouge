extends RefCounted
class_name BossHpBarReplaceSuite

## 首领血条替换波次进度条（PC 底部隐藏进度条 / 移动端顶栏原地替换）与多 Boss 独立皮肤回归测试


static func _spawn_test_boss(gm: GameManager, zombie_id: String, act_idx: int) -> Dictionary:
	var zd := DataRegistry.get_zombie(zombie_id)
	var ps := load("res://scenes/zombies/%s.tscn" % zombie_id) as PackedScene
	if zd == null or ps == null:
		return {}
	var zb := ps.instantiate() as ZombieBase
	zb.is_boss = true
	zb.custom_speed_mult = 0.0
	zb.setup(zd)
	zb.position = Vector2(960.0, 320.0)
	var cfg := BossSkillConfig.resolve_debug_boss(act_idx, zombie_id, DataRegistry.get_theme("day_frontyard"))
	var ctrl := BossFsmController.attach_to_boss(zb, null, cfg)
	gm.add_child(zb)
	zb.set_process(false)
	ctrl.set_process(false)
	return {"boss": zb, "ctrl": ctrl, "bar": ctrl.get_node_or_null("BossHpBar") as BossHpBar}


static func run(r: Node) -> void:
	print("\n--- [BossHpBarReplace] 首领血条替换进度条与多 Boss 皮肤回归测试 ---")
	var cases := [
		["pansidong_queen", 1, "spider_silk"],
		["baiguling_banner", 2, "bone_marshal"],
		["baiguling_lord", 3, "bone_lord"],
		["red_eye_tyrant", 3, "red_eye_tyrant"],
		["dr_zomboss", 4, "zomboss_mech"],
		["frost_rime_guard", 2, "frost_warden"],
		["frontyard_bucket_breaker", 1, "classic_iron"],
	]
	var seen_themes: Dictionary = {}
	var seen_p1_cols: Dictionary = {}
	var seen_p1_labels: Dictionary = {}
	var themes_ok := true
	var theme_dbg := ""
	for c in cases:
		var zid := str(c[0])
		var act_i := int(c[1])
		var want_tid := str(c[2])
		var cfg := BossSkillConfig.resolve_debug_boss(act_i, zid, DataRegistry.get_theme("day_frontyard"))
		var got_tid := BossHpBarThemes.resolve_theme_id(null, cfg)
		var c1 := BossHpBarThemes.get_phase_fill_color(got_tid, 1)
		var c2 := BossHpBarThemes.get_phase_fill_color(got_tid, 2)
		var c3 := BossHpBarThemes.get_phase_fill_color(got_tid, 3)
		var l1 := BossHpBarThemes.get_phase_label(got_tid, 1)
		var col_key := c1.to_html(false)
		var distinct_stages := (c1.to_html(false) != c2.to_html(false)) and (c2.to_html(false) != c3.to_html(false)) and (c1.to_html(false) != c3.to_html(false))
		if got_tid != want_tid or seen_themes.has(got_tid) or seen_p1_cols.has(col_key) or seen_p1_labels.has(l1) or not distinct_stages:
			themes_ok = false
			theme_dbg += " [%s: got=%s want=%s c=%s st=%s]" % [zid, got_tid, want_tid, col_key, str(distinct_stages)]
		seen_themes[got_tid] = true
		seen_p1_cols[col_key] = true
		seen_p1_labels[l1] = true
	r.call("_ok", themes_ok and seen_themes.size() == 7,
		"BOSSBAR-A: 7 套首领专属血条主题/色阶/阶段名互不重复且三阶段色阶清晰", theme_dbg)

	# B: Check wave meter crest + desktop replacement + multi-boss safety + restore
	PlatformProfile.set_mobile_preview(false)
	PlatformProfile.set_safe_margins_override(0.0, 0.0, 0.0, 0.0)
	RunData.start_brain_run("ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 7741)
	var gm := await r.call("_spawn_game") as GameManager
	if gm == null:
		r.call("_ok", false, "BOSSBAR-B: 战斗场景创建失败")
		PlatformProfile.reset_override()
		return
	gm.zombie_spawner.set_process(false)
	gm.wave_director.set_process(false)
	var hud := gm.hud as HUD
	var wm := hud.wave_meter as PvzWaveMeter

	# Pre-boss buildup wave meter stays visible with BossWaveCrest on final flag
	gm.wave_director._wave_mod = {"id": "boss", "boss_id": "pansidong_queen"}
	wm._rebuild_flags([0.5, 0.94])
	await gm.get_tree().process_frame
	var crest := wm._bar_holder.get_node_or_null(BossHpBarStyle.CREST_NAME) if wm._bar_holder != null else null
	r.call("_ok", wm.visible and crest != null,
		"BOSSBAR-B: Boss 登场前保留波次进度条并在末波旗帜显示首领徽记",
		"vis=%s crest=%s" % [str(wm.visible), str(crest != null)])

	# Desktop boss spawn hides entire PvzWaveMeter and keeps bottom-center BossHpBar
	var b1 := _spawn_test_boss(gm, "baiguling_lord", 3)
	await gm.get_tree().process_frame
	await gm.get_tree().process_frame
	var bar1 := b1.get("bar") as BossHpBar
	var desk_ok := bar1 != null and bar1._panel.visible and (not wm.visible) \
		and is_equal_approx(bar1._panel.anchor_left, 0.5) and is_equal_approx(bar1._panel.anchor_bottom, 1.0) \
		and bar1.get_theme_id() == "bone_lord" and bar1._decor_host.get_child_count() > 0
	r.call("_ok", desk_ok,
		"BOSSBAR-C: PC 端 Boss 登场后整体隐藏波次进度条并展示底部居中专属主题血条",
		"wm_vis=%s bar_vis=%s tid=%s dec=%d" % [str(wm.visible), str(bar1._panel.visible if bar1 else false), bar1.get_theme_id() if bar1 else "", bar1._decor_host.get_child_count() if bar1 else 0])

	# Multi-boss safety: defeating 1 of 2 keeps wave meter hidden; defeating both restores it
	var b2 := _spawn_test_boss(gm, "pansidong_queen", 1)
	await gm.get_tree().process_frame
	var z1 := b1.get("boss") as ZombieBase
	var z2 := b2.get("boss") as ZombieBase
	z1.is_active = false
	z1.queue_free()
	await gm.get_tree().process_frame
	await gm.get_tree().process_frame
	var kept_hidden := not wm.visible
	z2.is_active = false
	z2.queue_free()
	await gm.get_tree().process_frame
	await gm.get_tree().process_frame
	var restored := wm.visible and (not wm._wave_label.visible)
	r.call("_ok", kept_hidden and restored,
		"BOSSBAR-D: 双 Boss 仅死其一时进度条保持隐藏，全部击杀后完整恢复",
		"kept_hidden=%s restored=%s" % [str(kept_hidden), str(restored)])

	# Mobile PvZ2-style top-bar replacement + desktop restore on resize
	PlatformProfile.set_mobile_preview(true)
	HudLayoutHelper.apply_top_bar_layout(hud)
	await gm.get_tree().process_frame
	var bz := _spawn_test_boss(gm, "dr_zomboss", 4)
	await gm.get_tree().process_frame
	await gm.get_tree().process_frame
	var barz := bz.get("bar") as BossHpBar
	var dock := hud.get_node_or_null("MobileSeedDock") as Control
	var gold := hud._gold_panel as Control
	var mob_in_bounds := barz != null and barz._panel.position.y < 40.0 and barz._panel.size.y >= 78.0
	if mob_in_bounds and dock != null and dock.visible:
		mob_in_bounds = barz._panel.position.x >= dock.position.x + dock.size.x - 1.0
	if mob_in_bounds and gold != null and gold.visible:
		mob_in_bounds = barz._panel.position.x + barz._panel.size.x <= gold.position.x + 1.0
	var mob_ok := mob_in_bounds and (not wm.visible) and barz != null and barz._panel.visible and barz.get_theme_id() == "zomboss_mech"
	var mob_dbg := "y=%.0f h=%.0f x=%.0f w=%.0f dock_r=%.0f gold_l=%.0f wm=%s" % [
		barz._panel.position.y if barz else -1.0,
		barz._panel.size.y if barz else -1.0,
		barz._panel.position.x if barz else -1.0,
		barz._panel.size.x if barz else -1.0,
		(dock.position.x + dock.size.x) if dock else -1.0,
		gold.position.x if gold else -1.0,
		str(wm.visible),
	]
	PlatformProfile.set_mobile_preview(false)
	HudLayoutHelper.apply_top_bar_layout(hud)
	await gm.get_tree().process_frame
	var switched_desk := barz != null and is_equal_approx(barz._panel.anchor_left, 0.5) and is_equal_approx(barz._panel.anchor_bottom, 1.0) and (not wm.visible)
	r.call("_ok", mob_ok and switched_desk,
		"BOSSBAR-E: 移动端 Boss 血条原地替换顶栏进度条且不遮挡卡槽与金币，切回 PC 端恢复底部锚点",
		mob_dbg + " desk=%s" % str(switched_desk))

	var zz := bz.get("boss") as ZombieBase
	if is_instance_valid(zz):
		zz.is_active = false
		zz.queue_free()
	await gm.get_tree().process_frame

	# BOSSBAR-F: Expanded desktop bottom-left tool dock never overlaps desktop BossHpBar
	PlatformProfile.set_mobile_preview(false)
	RunData.start_brain_run("tactician", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 7742)
	RunData.add_item("zen_watering_can")
	RunData.add_item("zen_fertilizer")
	RunData.add_item("zen_bug_spray")
	RunData.add_item("folding_planter")
	hud.tactical_bar.refresh_hotkey_labels()
	hud.tactical_bar.call("_sync_visibility")
	hud.zen_bar.refresh_hotkey_labels()
	HudLayoutHelper.apply_top_bar_layout(hud)
	var bf := _spawn_test_boss(gm, "baiguling_lord", 3)
	await gm.get_tree().process_frame
	await gm.get_tree().process_frame
	var barf := bf.get("bar") as BossHpBar
	var dock_bg := hud.get_node_or_null("DesktopToolDockBg") as Control
	var dock_ok := dock_bg != null and dock_bg.visible and hud.zen_bar != null and hud.zen_bar.visible \
		and hud.top_tools_bar.vertical and hud.tactical_bar.vertical and hud.zen_bar.vertical \
		and hud.zen_bar.position.y > hud.top_tools_bar.offset_bottom \
		and is_equal_approx(hud.zen_bar.position.x, hud.shovel_button.offset_left) \
		and is_equal_approx(hud.tactical_bar.position.x, hud.shovel_button.offset_left) \
		and dock_bg.position.y + dock_bg.size.y <= 720.0
	var no_overlap_ok := barf != null and dock_bg != null \
		and (barf._panel.position.x - 6.0 >= dock_bg.position.x + dock_bg.size.x) \
		and (barf._panel.position.x + barf._panel.size.x <= 1280.0) \
		and is_equal_approx(barf._panel.anchor_left, 0.5)
	r.call("_ok", dock_ok and no_overlap_ok,
		"BOSSBAR-F: PC 端左侧垂直工具坞展开全部禅境/战术工具时不溢出底边且与底部 Boss 血条零重叠",
		"dock=%s ov=%s dock_r=%.0f dock_b=%.0f bar_x=%.0f bar_r=%.0f" % [
			str(dock_ok), str(no_overlap_ok),
			(dock_bg.position.x + dock_bg.size.x) if dock_bg else -1.0,
			(dock_bg.position.y + dock_bg.size.y) if dock_bg else -1.0,
			barf._panel.position.x if barf else -1.0,
			(barf._panel.position.x + barf._panel.size.x) if barf else -1.0,
		])
	var zf := bf.get("boss") as ZombieBase
	if is_instance_valid(zf):
		zf.is_active = false
		zf.queue_free()
	await gm.get_tree().process_frame
	await r.call("_free_game", gm)
	PlatformProfile.reset_override()
	RunData.reset_run()
