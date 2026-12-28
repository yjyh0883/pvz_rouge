extends RefCounted
class_name DebugPanelTabs

## 调试面板 4 个分页内容构建器（快捷 / 种植 / 僵尸 / 关卡）

const WEATHER_OPTIONS := [
	["clear", "晴朗草坪"], ["rain", "狂风暴雨"], ["thunderstorm", "雷暴强袭"],
	["snow", "纷飞降雪"], ["blizzard", "极寒暴雪"], ["hail", "冰雹突袭"],
	["heatwave", "晴热酷暑"], ["overcast", "阴云蔽日"],
	["silk_miasma", "悬丝毒瘴"], ["bone_gale", "蚀骨阴风"], ["osmanthus_mist", "烟雨桂岚"],
]

const TERRAIN_OPTIONS := [
	["standard", "标准草坪"], ["pool_canal", "运河泳池"], ["power_tiles", "能量丰沛"],
	["sun_ruins", "失落金砖"], ["lava_rift", "熔岩裂谷"], ["ice_lanes", "寒霜滑道"],
	["frost_basin", "冰火盆地"], ["frozen_lake", "冰封湖面"], ["graves", "墓碑荒地"], ["cursed_crypt", "诅咒墓阵"],
	["roof", "屋顶瓦坡"], ["baiguling_ridge", "白骨岭荒冢"], ["pansidong_cavern", "盘丝洞幽谷"],
	["chinese_garden", "中式园林"], ["scorch_roof", "月夜终顶"],
]

const AFFIX_OPTIONS := [
	["", "无词缀"], ["giant", "巨化"], ["frenzied", "狂暴"],
	["armored_plus", "重装+"], ["frost_immune", "抗寒"], ["tenacious", "韧性"], ["vanguard", "先锋"],
]

const DLC_PREFIXES := ["canal_", "garden_", "pansidong_", "baiguling_", "rainforest_"]


static func _make_btn(text: String, bg: Color, on_press: Callable, min_h: float = 26.0) -> Button:
	return DebugThemeHelper.make_flat_btn(text, bg, on_press, min_h, 11)


static func _make_label(txt: String, col: Color = DebugThemeHelper.TXT_MUTED, sz: int = 10) -> Label:
	return DebugThemeHelper.make_label(txt, col, sz)


static func build_quick_tab(host: Control, cp: Node) -> Callable:
	return DebugPanelQuickTab.build(host, cp)


static func build_plant_tab(host: Control, cp: Node) -> void:
	var search := LineEdit.new(); search.placeholder_text = "搜索植物名 / ID..."
	search.add_theme_font_size_override("font_size", 12)
	host.add_child(search)

	var ctrl_row := HBoxContainer.new(); ctrl_row.add_theme_constant_override("separation", 6)
	var star_opt := OptionButton.new()
	for s in range(1, 5):
		star_opt.add_item("%d阶" % s)
	ctrl_row.add_child(star_opt)
	var ign_chk := CheckBox.new(); ign_chk.text = "无视地形"; ign_chk.button_pressed = true
	ign_chk.add_theme_font_size_override("font_size", 11)
	ctrl_row.add_child(ign_chk)
	ctrl_row.add_child(_make_btn("🧹擦除", DebugThemeHelper.COL_NEUTRAL, func() -> void: cp.call("set_brush", "eraser", "", 1, true, 1, "", false), 24.0))
	ctrl_row.add_child(_make_btn("清坪", DebugThemeHelper.COL_DANGER, func() -> void:
		var gm := DebugActions.get_game_manager(cp.get_tree())
		if gm != null: DebugActions.clear_all_plants(gm)
	, 24.0))
	host.add_child(ctrl_row)

	var scroll := ScrollContainer.new(); scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var grid := GridContainer.new(); grid.columns = 2; grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 4); grid.add_theme_constant_override("v_separation", 3)
	scroll.add_child(grid); host.add_child(scroll)

	var foot := HBoxContainer.new(); foot.add_theme_constant_override("separation", 4)
	foot.add_child(_make_btn("取消笔刷", DebugThemeHelper.COL_NEUTRAL, func() -> void: cp.call("clear_brush"), 24.0))
	host.add_child(foot)

	var refresh := func(kw: String) -> void:
		for ch in grid.get_children():
			grid.remove_child(ch); ch.queue_free()
		var dr := cp.get_tree().root.get_node_or_null("DataRegistry")
		if dr == null: return
		var ids: Array = dr.call("get_all_plant_ids") as Array
		ids.sort()
		var q := kw.strip_edges().to_lower()
		for raw_id in ids:
			var pid := str(raw_id)
			var pd := dr.call("get_plant", pid) as PlantData
			var nm := pd.plant_name if pd != null else pid
			if q != "" and not (q in pid.to_lower()) and not (q in nm.to_lower()):
				continue
			var btn := _make_btn(nm, DebugThemeHelper.COL_NEUTRAL, func() -> void:
				cp.call("set_brush", "plant", pid, star_opt.selected + 1, ign_chk.button_pressed, 1, "", false)
			, 25.0)
			btn.tooltip_text = pid
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			grid.add_child(btn)
	search.text_changed.connect(refresh)
	refresh.call("")


static func _matches_zombie_cat(zid: String, cat: String) -> bool:
	if cat == "all":
		return true
	var is_new := zid in ZombieVisualAssets.NEW_MECH_IDS
	if cat == "new":
		return is_new
	var is_dlc := false
	for pfx in DLC_PREFIXES:
		if zid.begins_with(pfx):
			is_dlc = true
			break
	if cat == "dlc":
		return is_dlc
	return (not is_new) and (not is_dlc)


static func build_zombie_tab(host: Control, cp: Node) -> void:
	var search := LineEdit.new(); search.placeholder_text = "搜索僵尸名 / ID..."
	search.add_theme_font_size_override("font_size", 12)
	host.add_child(search)

	var cat_state := ["all"]
	var cat_row := HBoxContainer.new(); cat_row.add_theme_constant_override("separation", 4)
	var cat_btns: Dictionary = {}

	var ctrl_row := HBoxContainer.new(); ctrl_row.add_theme_constant_override("separation", 4)
	var cnt_opt := OptionButton.new()
	for n in [1, 3, 5]:
		cnt_opt.add_item("×%d" % n)
	ctrl_row.add_child(cnt_opt)
	var aff_opt := OptionButton.new(); aff_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for a in AFFIX_OPTIONS:
		aff_opt.add_item(str(a[1]))
	ctrl_row.add_child(aff_opt)
	var boss_chk := CheckBox.new(); boss_chk.text = "Boss"; boss_chk.add_theme_font_size_override("font_size", 11)
	ctrl_row.add_child(boss_chk)
	host.add_child(cat_row)
	host.add_child(ctrl_row)

	var scroll := ScrollContainer.new(); scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var grid := GridContainer.new(); grid.columns = 2; grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 4); grid.add_theme_constant_override("v_separation", 4)
	scroll.add_child(grid); host.add_child(scroll)

	var foot := HBoxContainer.new(); foot.add_theme_constant_override("separation", 4)
	foot.add_child(_make_btn("➡ 右侧刷当前", DebugThemeHelper.COL_NEUTRAL, func() -> void:
		var gm := DebugActions.get_game_manager(cp.get_tree())
		var zid := str(cp.get("brush_id"))
		if gm != null and str(cp.get("brush_mode")) == "zombie" and zid != "":
			var r := randi() % GridManager.ROWS
			var wp := Vector2(1180.0, RoofLayoutHelper.get_entity_ground_y(gm.grid_manager, r, 1180.0))
			DebugActions.spawn_zombie_at(gm, wp, r, zid, int([1, 3, 5][cnt_opt.selected]), str(AFFIX_OPTIONS[aff_opt.selected][0]), boss_chk.button_pressed)
	, 24.0))
	foot.add_child(_make_btn("取消笔刷", DebugThemeHelper.COL_NEUTRAL, func() -> void: cp.call("clear_brush"), 24.0))
	foot.add_child(_make_btn("💀 清空", DebugThemeHelper.COL_DANGER, func() -> void: cp.call("kill_all_zombies"), 24.0))
	host.add_child(foot)

	var refresh := func(kw: String) -> void:
		for ch in grid.get_children():
			grid.remove_child(ch); ch.queue_free()
		var dr := cp.get_tree().root.get_node_or_null("DataRegistry")
		if dr == null: return
		var ids: Array = dr.call("get_all_zombie_ids") as Array
		ids.sort()
		var q := kw.strip_edges().to_lower()
		var cat := str(cat_state[0])
		for raw_id in ids:
			var zid := str(raw_id)
			if not _matches_zombie_cat(zid, cat):
				continue
			var zd := dr.call("get_zombie", zid) as ZombieData
			var nm := zd.zombie_name if zd != null else zid
			if q != "" and not (q in zid.to_lower()) and not (q in nm.to_lower()):
				continue
			var btn := _make_btn(nm, DebugThemeHelper.COL_NEUTRAL, func() -> void:
				cp.call("set_brush", "zombie", zid, 1, true, int([1, 3, 5][cnt_opt.selected]), str(AFFIX_OPTIONS[aff_opt.selected][0]), boss_chk.button_pressed)
			, 25.0)
			btn.tooltip_text = zid
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			grid.add_child(btn)

	for pair in [["all", "全部"], ["classic", "经典"], ["new", "新机制"], ["dlc", "DLC"]]:
		var ck := str(pair[0])
		var cb := _make_btn(str(pair[1]), DebugThemeHelper.COL_ACTIVE if ck == "all" else DebugThemeHelper.COL_NEUTRAL, func() -> void:
			cat_state[0] = ck
			for k_v in cat_btns:
				var bb := cat_btns[k_v] as Button
				var act := (str(k_v) == ck)
				DebugThemeHelper.style_toggle(bb, act, DebugThemeHelper.COL_ACTIVE)
			refresh.call(search.text)
		, 22.0)
		cb.add_theme_font_size_override("font_size", 10)
		cat_row.add_child(cb)
		cat_btns[ck] = cb

	search.text_changed.connect(refresh)
	refresh.call("")


static func build_level_tab(host: Control, cp: Node) -> void:
	# 快捷测试预设（顶部 2×2）
	var pre_card := DebugThemeHelper.make_card()
	var pre_v := VBoxContainer.new(); pre_v.add_theme_constant_override("separation", 4)
	pre_card.add_child(pre_v)
	pre_v.add_child(_make_label("快捷测试预设（一键直达）", DebugThemeHelper.COL_AMBER, 10))
	var pre_g := GridContainer.new(); pre_g.columns = 2
	pre_g.add_theme_constant_override("h_separation", 4); pre_g.add_theme_constant_override("v_separation", 4)
	pre_v.add_child(pre_g)
	pre_g.add_child(_make_btn("⚡ 空白沙盒草坪", DebugThemeHelper.COL_ACTIVE_OK, func() -> void:
		cp.call("toggle_sandbox_mode", true)
		DebugActions.jump_to_custom_battle(cp.get_tree(), {"act": 1, "node_type": "battle", "terrain_preset": "standard", "time_of_day": "day", "weather": "clear"})
	, 26.0))
	pre_g.add_child(_make_btn("👑 第1幕 Boss", DebugThemeHelper.COL_DANGER, func() -> void:
		DebugActions.jump_to_custom_battle(cp.get_tree(), {"act": 1, "node_type": "boss", "terrain_preset": "standard", "time_of_day": "dusk", "weather": "clear"})
	, 26.0))
	pre_g.add_child(_make_btn("🤖 僵王屋顶决战", DebugThemeHelper.COL_DANGER, func() -> void:
		DebugLevelActions.jump_to_zomboss_battle(cp.get_tree())
	, 26.0))
	pre_g.add_child(_make_btn("⛈ 黑夜雷暴压测", DebugThemeHelper.COL_NEUTRAL, func() -> void:
		DebugActions.jump_to_custom_battle(cp.get_tree(), {"act": 3, "node_type": "elite", "terrain_preset": "graves", "time_of_day": "night", "weather": "thunderstorm"})
	, 26.0))
	pre_g.add_child(_make_btn("🧠 我是僵尸测试阵", DebugThemeHelper.COL_NEUTRAL, func() -> void:
		FactorComposer.clear_all_time_scale_factors()
		FactorComposer.clear_all_pause_factors(cp.get_tree())
		cp.get_tree().change_scene_to_file("res://scenes/izombie_game.tscn")
	, 26.0))
	host.add_child(pre_card)

	var cus_card := DebugThemeHelper.make_card()
	var cus_v := VBoxContainer.new(); cus_v.add_theme_constant_override("separation", 3)
	cus_card.add_child(cus_v)
	cus_v.add_child(_make_label("自定义战斗关卡", DebugThemeHelper.TXT_MUTED, 10))
	var act_opt := _add_option_row(cus_v, "幕次：", ["第 I 幕 · 阳光前院", "第 II 幕 · 泳池前院", "第 III 幕 · 永夜荒墓"])
	var type_keys := ["battle", "elite", "boss", "conveyor"]
	var type_opt := _add_option_row(cus_v, "类型：", ["普通战", "精英战", "BOSS 战", "传送带关卡"])
	var ter_names: Array[String] = []
	for t in TERRAIN_OPTIONS: ter_names.append(str(t[1]))
	var ter_opt := _add_option_row(cus_v, "地形：", ter_names)
	var tod_keys := ["dawn", "day", "dusk", "night"]
	var tod_opt := _add_option_row(cus_v, "时辰：", ["黎明", "白昼", "黄昏", "黑夜"])
	tod_opt.select(1)
	var w_names: Array[String] = []
	for w in WEATHER_OPTIONS: w_names.append(str(w[1]))
	var w_opt := _add_option_row(cus_v, "天气：", w_names)
	cus_v.add_child(_make_btn("🚀 进入自定义关卡", DebugThemeHelper.COL_ACTIVE, func() -> void:
		DebugActions.jump_to_custom_battle(cp.get_tree(), {
			"act": act_opt.selected + 1,
			"node_type": type_keys[type_opt.selected],
			"terrain_preset": str(TERRAIN_OPTIONS[ter_opt.selected][0]),
			"time_of_day": tod_keys[tod_opt.selected],
			"weather": str(WEATHER_OPTIONS[w_opt.selected][0]),
		})
	, 28.0))
	host.add_child(cus_card)

	var m_row := HBoxContainer.new(); m_row.add_theme_constant_override("separation", 4)
	m_row.add_child(_make_btn("I幕图", DebugThemeHelper.COL_NEUTRAL, func() -> void: DebugActions.jump_to_act_map(cp.get_tree(), 1), 25.0))
	m_row.add_child(_make_btn("II幕图", DebugThemeHelper.COL_NEUTRAL, func() -> void: DebugActions.jump_to_act_map(cp.get_tree(), 2), 25.0))
	m_row.add_child(_make_btn("III幕图", DebugThemeHelper.COL_NEUTRAL, func() -> void: DebugActions.jump_to_act_map(cp.get_tree(), 3), 25.0))
	m_row.add_child(_make_btn("🛒 商店", DebugThemeHelper.COL_NEUTRAL, func() -> void: DebugActions.open_shop(cp.get_tree()), 25.0))
	host.add_child(m_row)


static func _add_option_row(host: Control, label_txt: String, items: Array) -> OptionButton:
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 6)
	var l := _make_label(label_txt, Color(0.88, 0.90, 0.92), 12)
	l.custom_minimum_size = Vector2(46, 0)
	row.add_child(l)
	var opt := OptionButton.new(); opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt.add_theme_font_size_override("font_size", 12)
	for it in items:
		opt.add_item(str(it))
	row.add_child(opt)
	host.add_child(row)
	return opt
