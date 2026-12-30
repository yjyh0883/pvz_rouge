extends RefCounted
class_name BattleZombieIntelSuite

## 本关敌情速览改版 + 独立全屏敌情详情页 + 选卡界面联动回归测试


static func _make_sample_elite_node() -> MapNode:
	var n := MapNode.new()
	n.node_type = MapNode.NodeType.ELITE
	n.node_name = "铁桶破阵队 · 精英战"
	n.act_index = 2
	n.col = 5
	n.wave_num = 17
	n.is_available = true
	n.time_of_day = "night"
	n.terrain_preset = "chinese_garden"
	n.env_hazard = {"id": "rain", "name": "狂风暴雨", "forecast_short": "暴雨"}
	n.wave_mod = {"id": "elite", "title": "精英围城", "rank_difficulty": "normal", "elite_hp_mult": 1.15}
	var ids := [
		["frontyard_bucket_breaker", 1, false],
		["gargantuar", 1, false],
		["garden_taiji", 3, false],
		["garden_face_changer", 3, false],
		["garden_lantern", 2, false],
		["garden_tanghulu", 3, false],
		["garden_fire_breather", 2, false],
		["pogo", 3, false],
		["screendoor", 4, false],
		["bucket", 5, false],
		["ladder", 2, false],
		["garden_stilt_walker", 2, false],
		["garden_official", 3, false],
		["balloon", 2, false],
		["digger", 2, false],
		["cone", 6, false],
		["basic", 10, false],
		["flag", 3, false],
	]
	for item: Array in ids:
		var zid := str(item[0])
		var zd := DataRegistry.get_zombie(zid)
		n.zombie_preview.append({
			"id": zid,
			"name": zd.zombie_name if zd != null else zid,
			"count": int(item[1]),
			"threat": zd.threat_cost if zd != null else 10,
			"trait_tag": MapEncounterTextHelper.get_zombie_trait_label(zid, bool(item[2])),
			"rank_label": ZombieSpawnRanks.label(ZombieSpawnRanks.classify(zd, bool(item[2]))),
			"is_boss": bool(item[2]),
		})
	return n


static func run(r: Node) -> void:
	print("\n--- [BattleZombieIntel] 战斗僵尸速览与独立敌情页回归测试 ---")
	PlatformProfile.set_mobile_preview(false)
	PlatformProfile.set_safe_margins_override(0.0, 0.0, 0.0, 0.0)
	RunData.start_brain_run("ocd", ["peashooter", "sunflower", "magnet_shroom", "snow_pea", "tall_nut", "cherry_bomb"], "day_frontyard", "normal", 8831)
	var tree := r.get_tree()
	var host := Control.new()
	host.size = Vector2(1280.0, 720.0)
	tree.root.add_child(host)
	var insp := MapNodeInspector.new()
	insp.size = Vector2(384.0, 628.0)
	host.add_child(insp)
	var elite := _make_sample_elite_node()
	insp.inspect_node(elite, false, true)
	await tree.process_frame

	# INTEL-1: Sidebar shows up to 6 zombie thumbnail cards and full-width "查看本关僵尸详情" button
	var ibtn := insp.get_node_or_null(BattleZombieIntelRenderer.INTEL_BTN_NAME) as Button
	var i1_ok := insp._zombie_scroll.visible and insp._zombie_grid.visible \
		and insp._zombie_grid.get_child_count() <= BattleZombieIntelRenderer.SIDEBAR_PREVIEW_LIMIT \
		and ibtn != null and ibtn.visible and ibtn.text == "查看本关僵尸详情" and ibtn.size.x >= 340.0
	r.call("_ok", i1_ok,
		"INTEL-1: 地图侧栏展示最多 6 种僵尸速览卡并保留全宽「查看本关僵尸详情」按钮",
		"vis=%s cnt=%d btn=%s w=%.0f" % [str(insp._zombie_scroll.visible), insp._zombie_grid.get_child_count(), ibtn.text if ibtn else "", ibtn.size.x if ibtn else 0.0])

	# INTEL-2: Clicking the intel button opens BattleZombieIntelOverlay with all 18 zombies
	ibtn.emit_signal("pressed")
	await tree.process_frame
	var ov := host.get_node_or_null(BattleZombieIntelOverlay.OVERLAY_NAME) as BattleZombieIntelOverlay
	var first_ov_card := ov._grid.get_child(0) as Button if (ov != null and ov._grid.get_child_count() > 0) else null
	var i2_ok := ov != null and ov._grid.columns == 4 and ov._grid.get_child_count() == 18 \
		and first_ov_card != null and first_ov_card.custom_minimum_size.x >= 134.0 and first_ov_card.custom_minimum_size.y >= 136.0
	r.call("_ok", i2_ok,
		"INTEL-2: 点击侧栏僵尸卡直达全屏敌情页并定位该僵尸，左侧 4 列大卡完整展示 18 种",
		"ov=%s sel=%s cnt=%d sz=%s" % [str(ov != null), ov.get_selected_zombie_id() if ov else "", ov._grid.get_child_count() if ov else -1, str(first_ov_card.custom_minimum_size if first_ov_card else Vector2.ZERO)])

	# INTEL-3: Filter partition + battle-scaled HP/armor & counter evaluation
	var i3_ok := false
	var i3_dbg := ""
	if ov != null:
		ov.set_filter("elite_boss")
		var c_eb := ov.get_filtered_entries().size()
		ov.set_filter("special")
		var c_sp := ov.get_filtered_entries().size()
		ov.set_filter("regular")
		var c_rg := ov.get_filtered_entries().size()
		ov.set_filter("all")
		ov.select_zombie("bucket")
		var zd_b := DataRegistry.get_zombie("bucket")
		var mult := DeckAdvisor.estimate_zombie_hp_mult("bucket", false, elite.wave_num, elite)
		var exp_hp := str(int(round(zd_b.max_health * mult)))
		var exp_arm := str(int(round(zd_b.armor_health * mult)))
		var mg := ov._right_bg.get_node_or_null(BattleZombieIntelRenderer.METRIC_GRID_NAME) as GridContainer
		var mg_txt := ""
		if mg != null:
			for card in mg.get_children():
				for l in card.get_children():
					if l is Label: mg_txt += " " + (l as Label).text
		var body_txt := ov._detail_body.text
		i3_ok = (c_eb > 0 and c_sp > 0 and c_rg > 0 and (c_eb + c_sp + c_rg == 18)) \
			and (exp_hp in mg_txt) and (exp_arm in mg_txt) \
			and ("磁力菇" in body_txt) and ("当前卡组应对评估" in body_txt)
		i3_dbg = "eb=%d sp=%d rg=%d hp=%s arm=%s" % [c_eb, c_sp, c_rg, exp_hp, exp_arm]
		ov.queue_free()
		await tree.process_frame
	r.call("_ok", i3_ok,
		"INTEL-3: 分级筛选精确分区且右侧展示本关倍率血甲与卡组克制评估", i3_dbg)

	# INTEL-4: SeedChooserOverlay street zombie stage (no preview header/hint) + Android Back closes only intel overlay
	var chooser := SeedChooserOverlay.open_for_node(host, elite, Callable(), true)
	await tree.process_frame
	var hdr_removed := chooser._right_panel.get_node_or_null("HeaderPill") == null \
		and chooser._right_panel.get_node_or_null("SeedZombieIntelBtn") == null \
		and chooser._right_panel.get_node_or_null("StreetHintPill") == null
	var s_chip := chooser._zombie_box.get_child(0) as Button
	var street_bg := chooser.find_child("StreetLawnBg", true, false) as TextureRect
	var seen_pos: Dictionary = {}
	var street_ok := street_bg != null and street_bg.texture != null and chooser._zombie_box.get_child_count() == 18
	for zc in chooser._zombie_box.get_children():
		if zc is Button and (zc as Button).z_index > 0:
			seen_pos[(zc as Button).position] = true
		else:
			street_ok = false
	street_ok = street_ok and seen_pos.size() >= 10
	var i4_ok := hdr_removed and s_chip != null and street_ok
	if i4_ok:
		s_chip.emit_signal("pressed")
		await tree.process_frame
		var ov2 := chooser.get_node_or_null(BattleZombieIntelOverlay.OVERLAY_NAME) as BattleZombieIntelOverlay
		i4_ok = ov2 != null and ov2.layer == 98 and ov2.get_selected_zombie_id() == "frontyard_bucket_breaker"
		if i4_ok:
			MobileViewportHelper.reset_back_state()
			ov2.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
			chooser.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
			await tree.process_frame
			i4_ok = is_instance_valid(chooser) and not chooser.is_queued_for_deletion() and chooser.get_node_or_null(BattleZombieIntelOverlay.OVERLAY_NAME) == null
	chooser.queue_free()
	await tree.process_frame
	r.call("_ok", i4_ok,
		"INTEL-4: 选卡页移除右上预览牌与点击提示条，保留街边僵尸点击查看详情且返回键仅关闭敌情页",
		"street=%s pos=%d hdr_removed=%s" % [str(street_ok), seen_pos.size(), str(hdr_removed)])

	# INTEL-5: Non-combat / locked hides button + Mobile mode works cleanly
	var shop := MapNode.new()
	shop.node_type = MapNode.NodeType.SHOP; shop.node_name = "商店"; shop.is_available = true
	insp.inspect_node(shop, false, true)
	var non_combat_hide := ibtn != null and not ibtn.visible
	elite.is_available = false
	insp.inspect_node(elite, false, true)
	var locked_hide := ibtn != null and not ibtn.visible
	host.queue_free()
	await tree.process_frame

	PlatformProfile.set_mobile_preview(true)
	var m_host := Control.new()
	m_host.size = Vector2(1280.0, 720.0)
	tree.root.add_child(m_host)
	var m_insp := MapNodeInspector.new()
	m_insp.size = Vector2(384.0, 628.0)
	m_host.add_child(m_insp)
	elite.is_available = true
	m_insp.inspect_node(elite, false, true)
	await tree.process_frame
	var m_btn := m_insp.get_node_or_null(BattleZombieIntelRenderer.INTEL_BTN_NAME) as Button
	var m_wbtn := m_insp._env_flow.find_child(MapWeatherIntelHelper.WEATHER_BTN_NAME, true, false) as Button
	var m_ok := m_btn != null and m_btn.visible and m_btn.size.x >= 340.0 and (m_btn.position.y + m_btn.size.y <= 554.0) \
		and m_wbtn != null and m_wbtn.visible and (not m_wbtn.disabled) and m_wbtn.icon != null
	if m_ok:
		m_btn.emit_signal("pressed")
		await tree.process_frame
		var m_ov := m_host.get_node_or_null(BattleZombieIntelOverlay.OVERLAY_NAME) as BattleZombieIntelOverlay
		m_ok = m_ov != null and m_ov._grid.get_child_count() == 18
	m_host.queue_free()
	await tree.process_frame

	# INTEL-6: Weather magnifier icon beside weather chip; locked weather opens popup displaying ?
	PlatformProfile.set_mobile_preview(false)
	SaveService._ensure_seen_hints_cache()
	var saved_hints: Array[String] = SaveService._seen_hints_cache.duplicate()
	SaveService._seen_hints_cache.erase("weather_rain")
	SaveService._seen_hints_cache.erase("weather_overcast")
	SaveService._seen_hints_cache.erase("weather_haze_fog")
	var w_host := Control.new(); w_host.size = Vector2(1280.0, 720.0); tree.root.add_child(w_host)
	var w_insp := MapNodeInspector.new(); w_insp.size = Vector2(384.0, 628.0); w_host.add_child(w_insp)
	w_insp.inspect_node(elite, false, true)
	await tree.process_frame
	var w_b := w_insp._env_flow.find_child(MapWeatherIntelHelper.WEATHER_BTN_NAME, true, false) as Button
	var old_bottom_w := w_insp.get_node_or_null(MapWeatherIntelHelper.WEATHER_BTN_NAME)
	var mag_ok := w_b != null and old_bottom_w == null and w_b.visible and (not w_b.disabled) and w_b.icon != null
	var locked_popup_ok := false
	if mag_ok:
		w_b.emit_signal("pressed")
		await tree.process_frame
		var w_ov_l := w_host.get_node_or_null(BattleWeatherDetailOverlay.OVERLAY_NAME) as BattleWeatherDetailOverlay
		if w_ov_l != null:
			var t_lbl := w_ov_l.find_child("TitleLabel", true, false) as Label
			var w_card := w_ov_l.find_child("WeatherCard_rain", true, false) as Panel
			var n_lbl := w_card.find_child("WeatherNameLabel", true, false) as Label if w_card != null else null
			var body_r := w_card.find_child("WeatherBodyRtl", true, false) as RichTextLabel if w_card != null else null
			var mg_l := w_card.find_child("MetricGrid", true, false) as GridContainer if w_card != null else null
			var vals_q := mg_l != null and mg_l.get_child_count() == 4
			if vals_q:
				for mc in mg_l.get_children():
					var lbls := mc.find_children("*", "Label", true, false)
					if lbls.size() < 2 or (lbls[1] as Label).text != "?":
						vals_q = false
			locked_popup_ok = t_lbl != null and ("?" in t_lbl.text) and (not ("狂风暴雨" in t_lbl.text)) \
				and w_card != null and (not bool(w_card.get_meta("weather_unlocked", true))) \
				and n_lbl != null and n_lbl.text == "?" and vals_q \
				and body_r != null and ("?" in body_r.text) and (not ("持续降雨" in body_r.text))
			w_ov_l.queue_free()
			await tree.process_frame

	# Mixed unlock: overcast locked + haze_fog unlocked
	SaveService._seen_hints_cache.append("weather_haze_fog")
	var mix_node := _make_sample_elite_node()
	mix_node.env_hazard = {"id": "overcast", "primary": "overcast", "overlay": "haze_fog", "name": "阴天 · 轻雾"}
	w_insp.inspect_node(mix_node, false, true)
	await tree.process_frame
	var mix_b := w_insp._env_flow.find_child(MapWeatherIntelHelper.WEATHER_BTN_NAME, true, false) as Button
	var mix_ok := false
	if mix_b != null:
		mix_b.emit_signal("pressed")
		await tree.process_frame
		var w_ov_m := w_host.get_node_or_null(BattleWeatherDetailOverlay.OVERLAY_NAME) as BattleWeatherDetailOverlay
		if w_ov_m != null:
			var c_ov := w_ov_m.find_child("WeatherCard_overcast", true, false) as Panel
			var c_hf := w_ov_m.find_child("WeatherCard_haze_fog", true, false) as Panel
			var n_ov := c_ov.find_child("WeatherNameLabel", true, false) as Label if c_ov != null else null
			var n_hf := c_hf.find_child("WeatherNameLabel", true, false) as Label if c_hf != null else null
			mix_ok = c_ov != null and (not bool(c_ov.get_meta("weather_unlocked", true))) and n_ov != null and n_ov.text == "?" \
				and c_hf != null and bool(c_hf.get_meta("weather_unlocked", false)) and n_hf != null and n_hf.text == "轻度雾霾"
			w_ov_m.queue_free()
			await tree.process_frame

	# Unlocked weather shows real details
	SaveService._seen_hints_cache.append("weather_rain")
	w_insp.inspect_node(elite, false, true)
	await tree.process_frame
	var w_b2 := w_insp._env_flow.find_child(MapWeatherIntelHelper.WEATHER_BTN_NAME, true, false) as Button
	var ov_open_ok := false
	if w_b2 != null:
		w_b2.emit_signal("pressed")
		await tree.process_frame
		var w_ov := w_host.get_node_or_null(BattleWeatherDetailOverlay.OVERLAY_NAME) as BattleWeatherDetailOverlay
		if w_ov != null:
			var wc_r := w_ov.find_child("WeatherCard_rain", true, false) as Panel
			var nr := wc_r.find_child("WeatherNameLabel", true, false) as Label if wc_r != null else null
			ov_open_ok = w_ov.layer == 98 and w_ov.get_weather_ids() == ["rain"] \
				and wc_r != null and bool(wc_r.get_meta("weather_unlocked", false)) \
				and nr != null and nr.text == "狂风暴雨" \
				and w_host.get_node_or_null(WeatherAlmanacOverlay.OVERLAY_NAME) == null
			w_ov.queue_free()
			await tree.process_frame

	# Clear weather node has magnifier beside "晴朗" and opens clear details
	var clear_node := _make_sample_elite_node()
	clear_node.env_hazard = {"id": "clear", "primary": "clear", "overlay": "none", "name": "晴朗草坪"}
	w_insp.inspect_node(clear_node, false, true)
	await tree.process_frame
	var w_bc := w_insp._env_flow.find_child(MapWeatherIntelHelper.WEATHER_BTN_NAME, true, false) as Button
	var clear_ok := false
	if w_bc != null and w_bc.visible:
		w_bc.emit_signal("pressed")
		await tree.process_frame
		var w_ov_c := w_host.get_node_or_null(BattleWeatherDetailOverlay.OVERLAY_NAME) as BattleWeatherDetailOverlay
		if w_ov_c != null:
			var wc_c := w_ov_c.find_child("WeatherCard_clear", true, false) as Panel
			var nc := wc_c.find_child("WeatherNameLabel", true, false) as Label if wc_c != null else null
			clear_ok = wc_c != null and bool(wc_c.get_meta("weather_unlocked", false)) and nc != null and nc.text == "晴朗草坪"
			w_ov_c.queue_free()
			await tree.process_frame

	# Non-combat & masked hide magnifier
	var shop2 := MapNode.new(); shop2.node_type = MapNode.NodeType.SHOP; shop2.node_name = "商店"; shop2.is_available = true
	w_insp.inspect_node(shop2, false, true)
	var w_nc_hide := w_insp._env_flow.find_child(MapWeatherIntelHelper.WEATHER_BTN_NAME, true, false) == null
	elite.is_available = false
	w_insp.inspect_node(elite, false, true)
	var w_lk_hide := not w_insp._env_flow.visible
	w_host.queue_free()
	await tree.process_frame
	SaveService._seen_hints_cache = saved_hints
	PlatformProfile.reset_override()
	RunData.reset_run()
	r.call("_ok", non_combat_hide and locked_hide and m_ok,
		"INTEL-5: 非战斗/未解锁节点隐藏入口，移动端布局不越界且可正常打开 18 种敌情页",
		"nc=%s lk=%s mob=%s" % [str(non_combat_hide), str(locked_hide), str(m_ok)])
	r.call("_ok", mag_ok and locked_popup_ok and mix_ok and ov_open_ok and clear_ok and w_nc_hide and w_lk_hide,
		"INTEL-6: 天气旁放大镜可点开详情，未解锁天气在弹窗内显示 ?，混合/已解锁/晴朗及隐藏态均正常",
		"mag=%s lq=%s mix=%s ov=%s clr=%s nc=%s lk=%s" % [str(mag_ok), str(locked_popup_ok), str(mix_ok), str(ov_open_ok), str(clear_ok), str(w_nc_hide), str(w_lk_hide)])

	# INTEL-7: Street mob expands small rosters to 10 (no flag dup), preserves proportions, stays on road
	var small_node := MapNode.new()
	small_node.node_type = MapNode.NodeType.BATTLE; small_node.node_name = "前院遭遇"; small_node.col = 1; small_node.wave_num = 1; small_node.is_available = true
	small_node.zombie_preview = [
		{"id": "cone", "name": "路障僵尸", "trait_tag": "护甲"},
		{"id": "basic", "name": "普通僵尸", "trait_tag": "常规"},
		{"id": "imp", "name": "小鬼僵尸", "trait_tag": "疾速"},
		{"id": "flag", "name": "旗帜僵尸", "trait_tag": "先锋"},
	]
	var prop_node := MapNode.new()
	prop_node.node_type = MapNode.NodeType.BATTLE; prop_node.node_name = "巨人试炼"; prop_node.col = 5; prop_node.wave_num = 5; prop_node.is_available = true
	prop_node.zombie_preview = [
		{"id": "imp", "name": "小鬼僵尸", "trait_tag": "疾速"},
		{"id": "basic", "name": "普通僵尸", "trait_tag": "常规"},
		{"id": "gargantuar", "name": "巨人僵尸", "trait_tag": "重装"},
	]
	var st_host := Control.new(); tree.root.add_child(st_host)
	var sc_small := SeedChooserOverlay.open_for_node(st_host, small_node, Callable(), true)
	await tree.process_frame
	var flag_cnt := 0; var dup_common := 0; var bounds_ok := true
	var vsz_st := sc_small.get_viewport().get_visible_rect().size
	var bg_w_st := maxf(vsz_st.y * (1400.0 / 600.0), vsz_st.x)
	var grass_r_st := (vsz_st.x - bg_w_st) + bg_w_st * 0.71
	var small_cnt := sc_small._zombie_box.get_child_count()
	for ch in sc_small._zombie_box.get_children():
		var zb := ch as Button
		if zb == null: bounds_ok = false; continue
		var smeta := zb.get_meta("_street_slot", {}) as Dictionary
		var szid := str(smeta.get("zid", ""))
		if szid == "flag": flag_cnt += 1
		elif szid in ["basic", "cone", "imp"]: dup_common += 1
		var sp_n := zb.get_node_or_null("Sprite") as TextureRect
		if sp_n == null: bounds_ok = false; continue
		var foot_x := sc_small._right_panel.position.x + sc_small._zombie_box.position.x + zb.position.x + sp_n.position.x + sp_n.size.x * float(smeta.get("foot_cx_norm", 0.5))
		if foot_x < grass_r_st or foot_x > vsz_st.x - 20.0:
			bounds_ok = false
	sc_small.queue_free()
	var sc_prop := SeedChooserOverlay.open_for_node(st_host, prop_node, Callable(), true)
	await tree.process_frame
	var h_imp := 0.0; var h_basic := 0.0; var h_garg := 0.0
	for ch in sc_prop._zombie_box.get_children():
		var zb := ch as Button
		if zb == null: continue
		var smeta := zb.get_meta("_street_slot", {}) as Dictionary
		var sp_n := zb.get_node_or_null("Sprite") as TextureRect
		if sp_n == null: continue
		var szid := str(smeta.get("zid", ""))
		if szid == "imp" and h_imp == 0.0: h_imp = sp_n.size.y
		elif szid == "basic" and h_basic == 0.0: h_basic = sp_n.size.y
		elif szid == "gargantuar" and h_garg == 0.0: h_garg = sp_n.size.y
	sc_prop.queue_free()
	st_host.queue_free()
	await tree.process_frame
	var prop_ok := h_imp > 30.0 and h_basic > h_imp and h_garg > h_basic
	var crowd_ok := small_cnt == SeedStreetLayoutHelper.TARGET_MIN_CROWD and flag_cnt == 1 and dup_common == 9 and bounds_ok
	r.call("_ok", crowd_ok and prop_ok,
		"INTEL-7: 小阵容同类补齐至10只(旗帜不重复)、体型比例真实(小鬼<普通<巨人)且全员落脚在路面内",
		"cnt=%d flag=%d dup=%d bounds=%s h=(%.1f,%.1f,%.1f)" % [small_cnt, flag_cnt, dup_common, str(bounds_ok), h_imp, h_basic, h_garg])

	# INTEL-8: Read-only BattleEliteEntryAlert triggers ONLY for T3 elites & merges per row
	var alert_host := Control.new(); tree.root.add_child(alert_host)
	var alert := BattleEliteEntryAlert.new(); alert_host.add_child(alert)
	await tree.process_frame
	var fake_basic := Node2D.new(); fake_basic.set_script(preload("res://scripts/zombies/zombie_base.gd"))
	fake_basic.set("zombie_data", DataRegistry.get_zombie("basic")); fake_basic.set("row", 1); fake_basic.set_meta("spawn_rank", 0)
	var fake_boss := Node2D.new(); fake_boss.set_script(preload("res://scripts/zombies/zombie_base.gd"))
	fake_boss.set("zombie_data", DataRegistry.get_zombie("gargantuar")); fake_boss.set("is_boss", true); fake_boss.set("row", 2); fake_boss.set_meta("spawn_rank", 4)
	var fake_elite := Node2D.new(); fake_elite.set_script(preload("res://scripts/zombies/zombie_base.gd"))
	fake_elite.set("zombie_data", DataRegistry.get_zombie("bucket")); fake_elite.set("row", 2); fake_elite.set_meta("spawn_rank", 3)
	alert._on_zombie_spawned(fake_basic)
	var ign_basic := alert.get_active_tag_count() == 0
	alert._on_zombie_spawned(fake_boss)
	var ign_boss := alert.get_active_tag_count() == 0
	alert._on_zombie_spawned(fake_elite)
	var show_elite := alert.get_active_tag_count() == 1 and alert.get_tag_for_row(2) != null
	alert._on_zombie_spawned(fake_elite)
	var merged_row := alert.get_active_tag_count() == 1
	fake_basic.queue_free(); fake_boss.queue_free(); fake_elite.queue_free(); alert_host.queue_free()
	await tree.process_frame
	r.call("_ok", ign_basic and ign_boss and show_elite and merged_row,
		"INTEL-8: 战斗右缘精英预警仅响应T3精英(忽略T0/首领)，同行合并且只读无副作用",
		"b=%s bs=%s e=%s m=%s" % [str(ign_basic), str(ign_boss), str(show_elite), str(merged_row)])
