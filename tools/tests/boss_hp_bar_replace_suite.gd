extends RefCounted
class_name BossHpBarReplaceSuite

## PvZ1 复古瘦身首领单轨细血槽（PC 顶栏白栅栏空档 / 12 卡右路竖槽 / 移动端顶栏居中）、三级血条减法与动态避让回归测试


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
	print("\n--- [BossHpBarReplace] PvZ1 单轨细血槽、白栅栏双端避让与三级血条减法回归测试 ---")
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
		var zid := str(c[0]); var act_i := int(c[1]); var want_tid := str(c[2])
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
		seen_themes[got_tid] = true; seen_p1_cols[col_key] = true; seen_p1_labels[l1] = true
	r.call("_ok", themes_ok and seen_themes.size() == 7,
		"BOSSBAR-A: 7 套低眩光复古主题/色阶/阶段名互不重复且三阶段色阶清晰", theme_dbg)

	PlatformProfile.set_mobile_preview(false)
	PlatformProfile.set_safe_margins_override(0.0, 0.0, 0.0, 0.0)
	RunData.start_brain_run("ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 7741)
	var gm := await r.call("_spawn_game") as GameManager
	if gm == null:
		r.call("_ok", false, "BOSSBAR-B: 战斗场景创建失败")
		PlatformProfile.reset_override()
		return
	gm.zombie_spawner.set_process(false); gm.wave_director.set_process(false)
	var hud := gm.hud as HUD
	var wm := hud.wave_meter as PvzWaveMeter

	# B: Pre-boss buildup wave meter stays visible with BossWaveCrest on final flag
	gm.wave_director._wave_mod = {"id": "boss", "boss_id": "pansidong_queen"}
	wm._rebuild_flags([0.5, 0.94])
	await gm.get_tree().process_frame
	var crest := wm._bar_holder.get_node_or_null(BossHpBarStyle.CREST_NAME) if wm._bar_holder != null else null
	r.call("_ok", wm.visible and crest != null,
		"BOSSBAR-B: Boss 登场前保留波次进度条并在末波旗帜显示首领徽记",
		"vis=%s crest=%s" % [str(wm.visible), str(crest != null)])

	# C: Desktop boss spawn hides wave meter & sits between seed_bank and weather_pill (left of lives)
	var b1 := _spawn_test_boss(gm, "baiguling_lord", 3)
	await gm.get_tree().process_frame
	await gm.get_tree().process_frame
	var bar1 := b1.get("bar") as BossHpBar
	var bank_r := hud.seed_bank_panel.offset_right
	var lives_l := hud.lives_panel.offset_left
	var wp_ok_d := hud.weather_pill != null and hud.weather_pill.position.y < 40.0 and hud.weather_pill.position.x + hud.weather_pill.size.x <= lives_l + 1.0
	var gap_r_d := hud.weather_pill.position.x if hud.weather_pill != null else lives_l
	var desk_ok := wp_ok_d and bar1 != null and bar1._panel.visible and (not wm.visible) and (not bar1._vertical) \
		and bar1._panel.size.y <= 41.0 and bar1._panel.position.y >= 8.0 and (bar1._panel.position.y + bar1._panel.size.y) <= 96.0 \
		and bar1._panel.position.x >= bank_r + 6.0 and (bar1._panel.position.x + bar1._panel.size.x) <= gap_r_d - 6.0 \
		and bar1.get_theme_id() == "bone_lord" and bar1._decor_host.get_child_count() > 0
	r.call("_ok", desk_ok,
		"BOSSBAR-C: PC 端天气图标移至生命左侧，Boss 细血槽嵌于卡盘与天气图标之间零重叠",
		"wm=%s wp_ok=%s x=%.0f..%.0f gap=%.0f..%.0f y=%.0f h=%.0f dec=%d" % [
			str(wm.visible), str(wp_ok_d), bar1._panel.position.x if bar1 else -1.0,
			(bar1._panel.position.x + bar1._panel.size.x) if bar1 else -1.0,
			bank_r, gap_r_d, bar1._panel.position.y if bar1 else -1.0,
			bar1._panel.size.y if bar1 else -1.0, bar1._decor_host.get_child_count() if bar1 else 0,
		])

	# L: Compact title + corner P1 badge + energy pip beads + milestone shield chevrons
	var lord_pips_ok := bar1 != null and bar1._pip_host != null and bar1._pip_host.visible and bar1._pip_host.get_child_count() == 3
	var simple_copy: bool = bar1 != null and bar1._phase_lbl.text == "P1" \
		and (not ("刀势" in BossHpBarFx.format_title(bar1.boss, bar1.config, 0))) \
		and bar1._phase_pill.position.y >= 20.0 and bar1._divider_host.get_node_or_null("MilestoneShield") != null
	r.call("_ok", simple_copy and lord_pips_ok,
		"BOSSBAR-L: 阶段角标仅 P1/P2/P3 贴徽章右下、标题去冗余数字、蓄势改迷你能量豆且槽内嵌阶段盾刻度",
		"lbl='%s' pips=%s vis=%s cnt=%d" % [
			bar1._phase_lbl.text if bar1 else "", str(lord_pips_ok),
			str(bar1._pip_host.visible if (bar1 and bar1._pip_host) else false),
			bar1._pip_host.get_child_count() if (bar1 and bar1._pip_host) else -1,
		])

	# D: Multi-boss safety + spider queen egg milestone
	var b2 := _spawn_test_boss(gm, "pansidong_queen", 1)
	await gm.get_tree().process_frame
	var bar2 := b2.get("bar") as BossHpBar
	var has_egg := bar2 != null and bar2._divider_host.get_node_or_null("MilestoneSpiderEgg") != null
	var z1 := b1.get("boss") as ZombieBase; var z2 := b2.get("boss") as ZombieBase
	z1.is_active = false; z1.queue_free()
	await gm.get_tree().process_frame
	await gm.get_tree().process_frame
	var kept_hidden := not wm.visible
	z2.is_active = false; z2.queue_free()
	await gm.get_tree().process_frame
	await gm.get_tree().process_frame
	var restored := wm.visible and (not wm._wave_label.visible)
	r.call("_ok", kept_hidden and restored and has_egg,
		"BOSSBAR-D: 双 Boss 仅死其一进度条保持隐藏、全清后恢复，且蛛母 50% 刻度含蜘蛛卵图标",
		"kept_hidden=%s restored=%s egg=%s" % [str(kept_hidden), str(restored), str(has_egg)])

	# E & M: Mobile slim top-fence bar (h=40, y<10, centered in fence belt) + timer fit
	PlatformProfile.set_mobile_preview(true)
	HudLayoutHelper.apply_top_bar_layout(hud)
	await gm.get_tree().process_frame
	var bz := _spawn_test_boss(gm, "dr_zomboss", 4)
	await gm.get_tree().process_frame
	await gm.get_tree().process_frame
	var barz := bz.get("bar") as BossHpBar
	var dock := hud.get_node_or_null("MobileSeedDock") as Control
	var gold := hud._gold_panel as Control
	var wp_mob := hud.weather_pill
	var wp_mob_ok := wp_mob != null and wp_mob.position.y < 40.0 and wp_mob.position.x + wp_mob.size.x <= hud.lives_panel.offset_left + 1.0
	var mob_in_bounds := wp_mob_ok and barz != null and barz._panel.position.y <= 12.0 and barz._panel.size.y <= 56.0 \
		and barz._panel.size.x >= 380.0 and barz._panel.size.x <= 485.0 \
		and (barz._panel.position.x + barz._panel.size.x <= wp_mob.position.x + 1.0)
	if mob_in_bounds and dock != null and dock.visible:
		mob_in_bounds = barz._panel.position.x >= dock.position.x + dock.size.x - 1.0
	var mob_ok := mob_in_bounds and (not wm.visible) and barz != null and barz._panel.visible and barz.get_theme_id() == "zomboss_mech"
	# M: No countdown text across normal, strong-push, and final-15s urgent states; VFX warning activates cleanly
	var m_norm_empty := barz != null and (not barz._timer_lbl.visible) and barz._timer_lbl.text == ""
	var zb_z := bz.get("boss") as ZombieBase
	zb_z.trait_state["_boss_strong_push"] = true
	barz.sync_state(1, barz._max_total_hp)
	var m_sp_sb := barz._track.get_theme_stylebox("panel") as StyleBoxFlat if barz != null else null
	var m_sp_ok := barz != null and (not barz._timer_lbl.visible) and barz._timer_lbl.text == "" and barz._strong_push_seen and m_sp_sb != null and m_sp_sb.border_color.r > 0.65
	zb_z.trait_state["_boss_timer_start_sec"] = BattleClock.now_sec() - (BossEscapeService.get_hard_timeout_sec("dr_zomboss") - 8.0)
	barz.sync_state(1, barz._max_total_hp)
	var m_urg_ok := barz != null and (not barz._timer_lbl.visible) and barz._timer_lbl.text == "" and barz._warn_mode and barz._warn_urgency > 0.0 and barz._flash_rect.color.a > 0.0
	r.call("_ok", m_norm_empty and m_sp_ok and m_urg_ok,
		"BOSSBAR-M: Boss 血槽全面移除倒计时文字，强攻与末15秒切换纯特效脉冲预警",
		"norm=%s sp=%s urg=%s fa=%.2f" % [str(m_norm_empty), str(m_sp_ok), str(m_urg_ok), barz._flash_rect.color.a if barz else -1.0])

	PlatformProfile.set_mobile_preview(false)
	HudLayoutHelper.apply_top_bar_layout(hud)
	await gm.get_tree().process_frame
	var wp_desk_ok := hud.weather_pill != null and hud.weather_pill.position.y < 40.0 and hud.weather_pill.position.x + hud.weather_pill.size.x <= hud.lives_panel.offset_left + 1.0
	var switched_desk := wp_desk_ok and barz != null and (not barz._vertical) and barz._panel.position.y >= 8.0 \
		and barz._panel.position.x >= hud.seed_bank_panel.offset_right + 6.0 and (barz._panel.position.x + barz._panel.size.x <= hud.weather_pill.position.x + 1.0) and (not wm.visible)
	r.call("_ok", mob_ok and switched_desk,
		"BOSSBAR-E: 移动端天气图标停靠生命左侧、Boss 细血槽居左零重叠，切回 PC 端保持一致",
		"mob=%s(y=%.0f h=%.0f w=%.0f wp_x=%.0f) desk=%s" % [
			str(mob_ok), barz._panel.position.y if barz else -1.0,
			barz._panel.size.y if barz else -1.0, barz._panel.size.x if barz else -1.0,
			wp_mob.position.x if wp_mob else -1.0, str(switched_desk),
		])
	var zz := bz.get("boss") as ZombieBase
	if is_instance_valid(zz): zz.is_active = false; zz.queue_free()
	await gm.get_tree().process_frame

	# G: Desktop flat 40px frameless single-track trough clears Row 5 completely & zero Y scale on phase shift
	var bg := _spawn_test_boss(gm, "baiguling_lord", 3)
	await gm.get_tree().process_frame
	await gm.get_tree().process_frame
	var barg := bg.get("bar") as BossHpBar
	var plaque_sb := barg._panel.get_theme_stylebox("panel") as StyleBoxFlat if barg != null else null
	var g_ok := barg != null and barg._panel.size.y <= 41.0 and (barg._panel.position.y + barg._panel.size.y) <= 96.0 \
		and plaque_sb != null and plaque_sb.bg_color.a < 0.01 \
		and barg._portrait_bg.size.x <= 40.0 and barg._hp_gloss.size.y <= 2.5
	if barg != null: barg.sync_state(2, barg._max_total_hp)
	var no_y_pop := barg != null and is_equal_approx(barg._panel.scale.y, 1.0)
	r.call("_ok", g_ok and no_y_pop,
		"BOSSBAR-G: PC 端去背板单轨细槽完全避开第 5 行草坪，2px 高光且转阶段零 Y 缩放",
		"h=%.0f b=%.0f bg_a=%.2f gloss=%.1f sy=%.2f" % [
			barg._panel.size.y if barg else -1.0, (barg._panel.position.y + barg._panel.size.y) if barg else -1.0,
			plaque_sb.bg_color.a if plaque_sb else -1.0, barg._hp_gloss.size.y if barg else -1.0,
			barg._panel.scale.y if barg else -1.0,
		])

	# H: 12-card narrow top gap automatically switches to right-roadside vertical stone pillar (outside Col 9 x<=1060)
	var orig_bank_r := hud.seed_bank_panel.offset_right
	hud.seed_bank_panel.offset_right = hud.weather_pill.position.x - 180.0
	BossHpBarStyle.refresh_all_bars(gm.get_tree())
	await gm.get_tree().process_frame
	var h_vert := barg != null and barg._vertical and barg._panel.position.x >= 1060.0 and barg._panel.size.x <= 40.0 and barg._panel.size.y >= 200.0
	var h_dbg := "vert=%s x=%.0f w=%.0f h=%.0f" % [str(barg._vertical if barg else false), barg._panel.position.x if barg else -1.0, barg._panel.size.x if barg else -1.0, barg._panel.size.y if barg else -1.0]
	hud.seed_bank_panel.offset_right = orig_bank_r
	BossHpBarStyle.refresh_all_bars(gm.get_tree())
	await gm.get_tree().process_frame
	r.call("_ok", h_vert, "BOSSBAR-H: 顶栏空档不足（如 12 卡）自动切换右路边缘竖向石柱血槽（不压草坪）", h_dbg)

	# I: Dual Boss side-by-side non-overlap on desktop top-fence & mobile & reflow
	var bi2 := _spawn_test_boss(gm, "pansidong_queen", 1)
	await gm.get_tree().process_frame
	await gm.get_tree().process_frame
	var bari1 := barg; var bari2 := bi2.get("bar") as BossHpBar
	var i_desk := bari1 != null and bari2 != null and (not bari1._vertical) and (not bari2._vertical) \
		and bari1._panel.position.x + bari1._panel.size.x + 4.0 <= bari2._panel.position.x
	var i_dbg := "desk(b1=%.0f..%.0f b2=%.0f..%.0f)" % [
		bari1._panel.position.x, bari1._panel.position.x + bari1._panel.size.x,
		bari2._panel.position.x, bari2._panel.position.x + bari2._panel.size.x,
	] if (bari1 and bari2) else "null"
	PlatformProfile.set_mobile_preview(true)
	HudLayoutHelper.apply_top_bar_layout(hud)
	await gm.get_tree().process_frame
	var i_mob := bari1 != null and bari2 != null and bari1._panel.position.y <= 12.0 and bari2._panel.position.y <= 12.0 \
		and bari1._panel.position.x + bari1._panel.size.x + 4.0 <= bari2._panel.position.x
	PlatformProfile.set_mobile_preview(false)
	HudLayoutHelper.apply_top_bar_layout(hud)
	await gm.get_tree().process_frame
	var zg := bg.get("boss") as ZombieBase
	if is_instance_valid(zg): zg.is_active = false; zg.queue_free()
	await gm.get_tree().process_frame
	await gm.get_tree().process_frame
	var i_reflow := bari2 != null and bari2._panel.size.x >= 350.0
	r.call("_ok", i_desk and i_mob and i_reflow,
		"BOSSBAR-I: 双 Boss 在 PC 顶栏与移动端均并排零重叠，击杀其一后扩回单条标准宽度",
		i_dbg + " mob=%s reflow_w=%.0f" % [str(i_mob), bari2._panel.size.x if bari2 else -1.0])

	# J: Click-through + hover patrol inspect + tap exact-HP peek (3s) + Row 1 overlap 0.45 fade + 15s warn lock
	var zj := bi2.get("boss") as ZombieBase
	var barj := bari2
	var j_pass := barj != null and barj._panel.mouse_filter == Control.MOUSE_FILTER_IGNORE \
		and barj._portrait_bg.mouse_filter == Control.MOUSE_FILTER_IGNORE \
		and barj._track.mouse_filter == Control.MOUSE_FILTER_IGNORE
	var med_ctr := barj._portrait_bg.get_global_rect().get_center() if barj != null else Vector2.ZERO
	var ov := BossPatrolZoneOverlay.ensure(gm)
	var j_hov := barj != null and barj.check_passive_hover_at(med_ctr) and ov != null and ov.is_showing(zj)
	barj._hovering_medallion = false
	var tr_ctr := barj._track.get_global_rect().get_center() if barj != null else Vector2.ZERO
	var j_peek := barj != null and barj.check_passive_press_at(tr_ctr) and (" / " in barj._hp_lbl.text)
	var prev_gs := gm.game_state
	gm.game_state = GameManager.GameState.PAUSED
	var j_pause_blk := barj != null and (not barj.check_passive_hover_at(med_ctr))
	gm.game_state = prev_gs
	var sun_dummy := Node2D.new(); sun_dummy.add_to_group("suns"); sun_dummy.position = tr_ctr; gm.add_child(sun_dummy)
	if barj != null: barj.sync_state(1, barj._max_total_hp)
	var fade_a := barj._panel.modulate.a if barj else -1.0
	var j_fade := fade_a <= 0.46
	sun_dummy.queue_free()
	await gm.get_tree().process_frame
	# 主线移动 Boss 取消 150s 超时红闪，改为强攻前 10s 金橙脉冲预警（僵王 180s 红闪已在 BOSSBAR-M 校验）
	zj.trait_state["_boss_timer_start_sec"] = BattleClock.now_sec() - (BossEscapeService.STRONG_PUSH_SEC - 6.0)
	if barj != null: barj.sync_state(1, barj._max_total_hp)
	var j_ws := BossHpBarFx.get_warning_state(zj)
	var j_warn := barj != null and (not barj._timer_lbl.visible) and barj._timer_lbl.text == "" and (not barj._warn_mode) and float(j_ws.get("pre_push_u", 0.0)) > 0.2 and barj._flash_rect.color.a > 0.0 and barj._panel.modulate.a >= 0.95
	r.call("_ok", j_pass and j_hov and j_peek and j_pause_blk and j_fade and j_warn,
		"BOSSBAR-J: 全区点击穿透、被动悬停范围预览、点按血槽 3s 详显、第 1 行重叠 0.45 淡化与强攻前10s金橙预警",
		"pass=%s hov=%s peek=%s pblk=%s fade=%.2f warn=%s" % [str(j_pass), str(j_hov), str(j_peek), str(j_pause_blk), fade_a, str(j_warn)])

	# K: Kill (0 HP) vs Escape (preserved HP, desaturated, slid down)
	var bkill := _spawn_test_boss(gm, "baiguling_lord", 3)
	await gm.get_tree().process_frame
	var bark := bkill.get("bar") as BossHpBar
	bark.begin_exit(false, false)
	var k_kill := bark._exit_mode == "kill" and is_equal_approx(bark._cur_hp, 0.0) and is_equal_approx(bark._hp_fill.size.x, 0.0)
	var bk_z := bkill.get("boss") as ZombieBase
	if is_instance_valid(bk_z): bk_z.is_active = false; bk_z.queue_free()
	zj.current_armor_health = 0.0; zj.current_health = zj.current_health * 0.5
	barj.sync_state(2, barj._max_total_hp)
	var esc_base_ot := barj._base_o_t
	barj.begin_exit(true, false)
	var k_esc := barj._exit_mode == "escape" and barj._cur_hp > 0.0 and barj._hp_fill.size.x > 10.0 \
		and barj._panel.modulate.r < 0.75 and barj._panel.offset_top > esc_base_ot
	r.call("_ok", k_kill and k_esc,
		"BOSSBAR-K: 击杀归零与逃生残血灰化下移退场表现明确区分",
		"kill=%s esc=%s" % [str(k_kill), str(k_esc)])

	# N: 3-tier unit HP bar de-duplication, foot placement, #58A642 -> #D95A36, & 2.8s idle fade to 0.28
	var boss_n := _spawn_test_boss(gm, "red_eye_tyrant", 3)
	var zb_n := boss_n.get("boss") as ZombieBase
	UnitLevelPlate.sync_zombie_plate(zb_n, true, 15000.0, 30000.0)
	var n_boss_hidden := zb_n.health_bar == null or (not zb_n.health_bar.visible)
	var p_n := (load("res://scenes/plants/wallnut.tscn") as PackedScene).instantiate() as PlantBase
	gm.add_child(p_n); p_n.setup(DataRegistry.get_plant("wallnut"), 1)
	var n_full_hidden := p_n.health_bar == null or (not p_n.health_bar.visible)
	p_n.take_damage(p_n.max_effective_health * 0.2)
	var fill_ok := p_n.health_bar.get_theme_stylebox("fill") as StyleBoxFlat
	var n_green_foot := p_n.health_bar.visible and is_equal_approx(p_n.health_bar.position.y, 34.0) \
		and p_n.health_bar.size.y <= 5.5 and fill_ok != null and fill_ok.bg_color.is_equal_approx(Color("#58A642"))
	p_n.take_damage(p_n.max_effective_health * 0.55)
	var fill_low := p_n.health_bar.get_theme_stylebox("fill") as StyleBoxFlat
	var n_orange_low := fill_low != null and fill_low.bg_color.is_equal_approx(Color("#D95A36"))
	for _i: int in range(20):
		UnitLevelPlate.tick_bar_fade(p_n, 0.2)
	var n_faded := p_n.health_bar.modulate.a <= 0.30
	UnitLevelPlate.mark_damaged(p_n)
	var n_reset := p_n.health_bar.modulate.a >= 0.99
	p_n.queue_free()
	if is_instance_valid(zb_n): zb_n.is_active = false; zb_n.queue_free()
	if is_instance_valid(zj): zj.is_active = false; zj.queue_free()
	await gm.get_tree().process_frame
	r.call("_ok", n_boss_hidden and n_full_hidden and n_green_foot and n_orange_low and n_faded and n_reset,
		"BOSSBAR-N: 三级血条减法（首领隐藏头顶条、植物满血隐形/脚底5px细条/低血转橙红/停伤2.8s淡至0.28）",
		"bh=%s fh=%s gf=%s ol=%s fd=%s rs=%s" % [str(n_boss_hidden), str(n_full_hidden), str(n_green_foot), str(n_orange_low), str(n_faded), str(n_reset)])

	await r.call("_free_game", gm)
	PlatformProfile.reset_override()
	RunData.reset_run()
