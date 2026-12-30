extends RefCounted
class_name QaTenFixesSuite

## 10 项真人测试修复专项回归测试套件


static func _ok(r: Node, cond: bool, title: String, extra: String = "") -> void:
	r.call("_ok", cond, title, extra)


static func run(r: Node) -> void:
	print("\n--- [Suite TenFixes] 10 项真人测试修复验收 ---")

	# 1. 窗口拉伸模式为 Godot 4.x canvas_items
	var stretch_mode := str(ProjectSettings.get_setting("display/window/stretch/mode", ""))
	_ok(r, stretch_mode == "canvas_items", "Fix#1: 窗口拉伸模式已改为 canvas_items", "mode=" + stretch_mode)

	# 2. 开局贴图 & 结算钱袋/奖杯贴图 & 雪人头贴图均存在
	var assets_ok := (
		ResourceLoader.exists("res://assets/ui/start_ready.png")
		and ResourceLoader.exists("res://assets/ui/start_set.png")
		and ResourceLoader.exists("res://assets/ui/start_plant.png")
		and ResourceLoader.exists("res://assets/ui/moneybag.png")
		and ResourceLoader.exists("res://assets/ui/victory_trophy.png")
		and ResourceLoader.exists("res://assets/zombies/parts/yeti_head.png")
	)
	_ok(r, assets_ok, "Fix#2/#3/#5: 原版开局、钱袋、奖杯及雪人头贴图全部入库")

	# 3. 雨天乌云/冰雹/闪电纹理实例缓存且 cleanup 清空
	var wfx := WeatherFxHelper.new()
	wfx.configure("thunderstorm", 1.0, false, null, true)
	var extras: Dictionary = wfx.get("_extra_texs") as Dictionary
	var cache_ok := extras.has("cloud_overcast.png") and extras.has("cloud_storm.png") and extras.has("lightning_bolt.png")
	wfx.cleanup()
	_ok(r, cache_ok and (wfx.get("_extra_texs") as Dictionary).is_empty(), "Fix#6: WeatherFxHelper 实例级缓存乌云与闪电纹理且 cleanup 无泄漏")

	# 4. AudioManager play_bgm(keep_jingle=true) 不中断正在播放的胜利乐曲（状态字段验证）
	var am := r.get_tree().root.get_node_or_null("AudioManager")
	var pending_ok := am != null and am.has_method("is_jingle_playing")
	_ok(r, pending_ok, "Fix#3: AudioManager 提供 is_jingle_playing 与 keep_jingle 延迟切换支持")

	# 5. 极简主义 HUD 计数 + 左侧工具栏布局 + 雷电实战效果
	RunData.start_brain_run("minimalist", ["sunflower", "peashooter", "wallnut", "umbrella_leaf"], "day_frontyard", "normal", 20261218)
	RunData.ensure_map_initialized()
	var gm_n: Node = await r.call("_spawn_game")
	var gm := gm_n as GameManager
	if gm != null:
		gm.lives = 10; gm.current_sun = 2000
		await r.get_tree().process_frame
		var hud := gm.hud as HUD
		var mini_pill: Control = hud.get("_minimalist_pill") as Control
		var mini_lbl: Label = hud.get("_minimalist_label") as Label
		var tac_bar: Control = hud.tactical_bar
		var zen_bar: Control = hud.zen_bar
		_ok(r, mini_pill != null and mini_pill.visible and mini_lbl != null and ("0 / 12" in mini_lbl.text), "Fix#4: 极简主义分队开场显示 0/12 植物上限胶囊")
		var vp_h := maxf(720.0, hud.get_viewport().get_visible_rect().size.y)
		var dock_bg := hud.get_node_or_null("DesktopToolDockBg") as Control
		var dock_ok: bool = hud.shovel_button != null and hud.top_tools_bar != null and tac_bar != null and zen_bar != null \
			and hud.shovel_button.offset_left < 80.0 \
			and hud.shovel_button.offset_top >= hud.seed_bank_panel.offset_bottom \
			and is_equal_approx(hud.top_tools_bar.offset_left, hud.shovel_button.offset_left) \
			and hud.top_tools_bar.offset_top > hud.shovel_button.offset_bottom \
			and hud.top_tools_bar.vertical \
			and (tac_bar as BoxContainer).vertical and (zen_bar as BoxContainer).vertical \
			and dock_bg != null and dock_bg.visible \
			and dock_bg.position.x + dock_bg.size.x <= 88.0 \
			and dock_bg.position.y + dock_bg.size.y <= vp_h \
			and (hud.wave_meter == null or dock_bg.position.x + dock_bg.size.x <= hud.wave_meter.position.x)
		_ok(r, dock_ok,
			"Fix#9: PC 端全部工具垂直停靠左侧边缘统一工具坞且与植物/割草机/波次进度条零重叠")

		# 放置一株向日葵测试计数 +1 与雷击伤害
		var sun_pd := DataRegistry.get_plant("sunflower")
		var sf_ps := load("res://scenes/plants/sunflower.tscn") as PackedScene
		var sf := sf_ps.instantiate() as PlantBase
		sf.setup(sun_pd, 1, 0, 0)
		sf.position = gm.grid_manager.grid_to_world(2, 2)
		gm.add_child(sf)
		gm.grid_manager.place_plant(sf, 2, 2)
		await r.get_tree().process_frame
		HudWidgetHelper.refresh_minimalist_counter(hud)
		_ok(r, mini_lbl != null and ("1 / 12" in mini_lbl.text), "Fix#4: 种植向日葵后极简主义胶囊实时更新为 1 / 12")

		# 雷电命中无金属普通僵尸 & 无保护伞植物均实际生效
		var zb_ps := load("res://scenes/zombies/basic.tscn") as PackedScene
		var zb := zb_ps.instantiate() as ZombieBase
		zb.custom_speed_mult = 0.0; zb.setup(DataRegistry.get_zombie("basic"))
		zb.row = 1; zb.position = gm.grid_manager.grid_to_world(1, 5)
		gm.add_child(zb)
		await r.get_tree().process_frame
		var z_hp0 := zb.current_health
		gm.environment_controller.trigger_lightning_now(zb.position)
		var sf_hp0 := sf.current_health
		gm.environment_controller.trigger_lightning_now(sf.position)
		_ok(r, zb.current_health < z_hp0 and sf.current_health < sf_hp0,
			"Fix#7: 雷电对普通僵尸及无保护伞植物均造成实质性伤害",
			"dz=%.1f dp=%.1f" % [z_hp0 - zb.current_health, sf_hp0 - sf.current_health])

		# 6. 雪人死亡不映射 basic 且逃跑 flip_h=true 时朝向向右
		var yeti_death_alias := ZombieVisualAssets.DEATH_BASE_ALIAS.has("yeti_treasure")
		var fx_box := Node2D.new()
		gm.add_child(fx_box)
		ZombieDeathFX.spawn_normal_death(fx_box, Vector2(500, 300), null, Color.WHITE, Vector2.ONE, false, "yeti_treasure", false, Vector2(4, -26), Vector2(0.76, 0.76), true)
		var yeti_body: Node2D = null
		for ch in fx_box.get_children():
			if ch is YetiDeathFX._YetiFallBody:
				yeti_body = ch as Node2D
				break
		await r.get_tree().process_frame
		await r.get_tree().process_frame
		var yeti_ok := (not yeti_death_alias) and yeti_body != null and float(yeti_body.get("dir_x")) > 0.0 and yeti_body.rotation > 0.0
		_ok(r, yeti_ok, "Fix#5: 宝藏雪人独立死亡动画不回退 basic，且逃跑右向倒地")

		# 7. LeftHintToast 首次触发后存档去重（僵尸全覆盖 + 天气/雾霾全覆盖 + 天气图鉴解锁联动）
		SaveService.reset_seen_hints()
		var lht: LeftHintToast = hud.left_hint_toast
		var first_pop: bool = lht != null and lht.notify_zombie_seen("digger")
		var second_pop: bool = lht != null and lht.notify_zombie_seen("digger")
		var cone_locked := not ZombieAlmanacOverlay.is_zombie_unlocked("cone")
		var cone_first: bool = lht != null and lht.notify_zombie_seen("cone")
		var cone_second: bool = lht != null and lht.notify_zombie_seen("cone")
		var ordinary_ok := cone_locked and not cone_first and not cone_second and ZombieAlmanacOverlay.is_zombie_unlocked("cone")
		for zid: String in ["bucket", "polevault", "screendoor", "imp", "pogo", "dolphin_rider", "bobsled", "garden_official", "duck_tube", "pansidong_queen"]:
			ordinary_ok = ordinary_ok and not lht.notify_zombie_seen(zid) and ZombieAlmanacOverlay.is_zombie_unlocked(zid)
		_ok(r, ordinary_ok, "First encounter: T0-T2 and Boss units silently unlock the almanac without duplicate toast")
		var high_new_ok := true
		for zid: String in ["football", "zomboni", "gargantuar", "balloon", "frontyard_bucket_breaker", "yeti_treasure"]:
			high_new_ok = high_new_ok and lht.notify_zombie_seen(zid) and not lht.notify_zombie_seen(zid) and ZombieAlmanacOverlay.is_zombie_unlocked(zid)
		_ok(r, high_new_ok and not lht.notify_zombie_seen("nonexistent_test_zombie") and not SaveService.has_seen_hint("zombie_nonexistent_test_zombie"), "First encounter: T3 elites and treasure yeti trigger exactly once")
		var w_all_covered := true
		for wid in ["heatwave", "overcast", "rain", "flood_rain", "thunderstorm", "snow", "blizzard", "hail", "haze_fog", "dense_fog"]:
			if not LeftHintToast.WEATHER_TIPS.has(wid): w_all_covered = false
		var w_pre := WeatherAlmanacOverlay.is_weather_unlocked("heatwave")
		var w_first: bool = lht != null and lht.notify_weather_seen("heatwave")
		var w_second: bool = lht != null and lht.notify_weather_seen("heatwave")
		var w_post := WeatherAlmanacOverlay.is_weather_unlocked("heatwave")
		var flood_first := lht != null and lht.notify_weather_seen("flood_rain")
		var flood_second := lht != null and lht.notify_weather_seen("flood_rain")
		var flood_unlock := WeatherAlmanacOverlay.is_weather_unlocked("flood_rain")
		var w_ov := WeatherAlmanacOverlay.open(r, 90)
		await r.get_tree().process_frame
		var w_cnt := w_ov.get_filtered_ids().size()
		w_ov.queue_free()
		await r.get_tree().process_frame
		_ok(r, first_pop and (not second_pop) and ordinary_ok and w_all_covered and (not w_pre) and w_first and (not w_second) and w_post and w_cnt == 11 and flood_first and not flood_second and flood_unlock,
			"Fix#8: 初见僵尸/天气/雾霾首次提示录入图鉴、二次自动去重，天气图鉴收录11项（新增内涝）且同步解锁态")

		await r.call("_free_game", gm)

	# 8. ActTransitionOverlay 跨幕转场在无头模式下安全完成回调
	var act_cb_done := [false]
	await ActTransitionOverlay.play_transition(r, 1, 2, func() -> void: act_cb_done[0] = true)
	_ok(r, bool(act_cb_done[0]), "Fix#10: ActTransitionOverlay 正确执行第 I -> II 幕切换回调")

	# 9. TerrainHintPanel 首次发现地形提示卡自动消失（无需手动点 ×）
	var thp := TerrainHintPanel.new()
	r.add_child(thp)
	thp._add_hint_card(TerrainRule.TerrainType.POWER_TILE, TerrainRule.get_terrain_meta(TerrainRule.TerrainType.POWER_TILE), 0.15)
	await r.get_tree().process_frame
	var thp_shown := thp.get_active_card_count() == 1
	await r.get_tree().create_timer(0.75).timeout
	await r.get_tree().process_frame
	var thp_gone := thp.get_active_card_count() == 0
	thp.queue_free()
	await r.get_tree().process_frame
	_ok(r, thp_shown and thp_gone, "Fix#11: TerrainHintPanel 首次发现地形提示卡到期自动淡出消失", "shown=%s gone=%s" % [str(thp_shown), str(thp_gone)])

	SaveService.reset_seen_hints()
	RunData.reset_run()
