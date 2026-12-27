extends RefCounted
class_name SecretSeedPopoverHelper

## 战前种子弹窗增强与神秘种子收藏夹（扩展 HeroSelectMetaHelper 现有 SeedPopover，零重复 UI）


static func resolve_for_ui(ui: Control) -> Dictionary:
	if ui == null:
		return {"is_secret": false, "secret_id": "", "map_seed": 0, "fixed_map": false, "display_seed": "", "locked": false, "raw": ""}
	var si := ui.get("_seed_input") as LineEdit
	var raw := si.text if si != null else ""
	var cached_raw := str(ui.get_meta("_secret_cached_raw", ""))
	var cached_seed := int(ui.get_meta("_secret_rand_seed", 0))
	var pre := SecretSeedCatalog.parse_input(raw, cached_seed, false)
	if bool(pre.get("is_secret", false)) and not bool(pre.get("fixed_map", false)):
		if cached_seed <= 0 or cached_raw != raw.strip_edges().to_upper():
			cached_seed = RunRngService.generate_random_seed()
			ui.set_meta("_secret_rand_seed", cached_seed)
			ui.set_meta("_secret_cached_raw", raw.strip_edges().to_upper())
			pre = SecretSeedCatalog.parse_input(raw, cached_seed, false)
	else:
		ui.set_meta("_secret_cached_raw", "")
		ui.set_meta("_secret_rand_seed", 0)
	return pre


static func enhance_popover(ui: HeroSelectUI, pop: Panel, si: LineEdit, seed_btn: Button) -> void:
	if ui == null or pop == null or si == null:
		return
	var mob: bool = PlatformProfile.is_mobile()
	var btn_h: float = 42.0 if mob else 36.0
	pop.position = Vector2(912.0, 58.0)
	pop.size = Vector2(338.0, 154.0 if not mob else 160.0)
	si.max_length = 32
	si.size = Vector2(310.0, 38.0 if mob else 36.0)
	si.placeholder_text = "留空随机 / 彩蛋口令 (如 PAINFUL)"

	var status_lbl := PvzSeedPacketHelper.make_ink_lbl("支持复合种子：口令:数字 或 SEED:数字", FontStyles.sz(13, 18, 19), Color(0.92, 0.86, 0.72))
	status_lbl.name = "SecretSeedStatus"
	status_lbl.position = Vector2(14, 70)
	status_lbl.size = Vector2(310, 24)
	status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pop.add_child(status_lbl)

	# 下移现有清空/完成按钮并增设“神秘种子”收藏夹开关
	var btns: Array[Button] = []
	for c in pop.get_children():
		if c is Button:
			btns.append(c as Button)
	if btns.size() >= 2:
		btns[0].position = Vector2(14, 102); btns[0].size = Vector2(76, btn_h)
		btns[1].position = Vector2(248, 102); btns[1].size = Vector2(76, btn_h)

	var drawer_btn := Button.new()
	drawer_btn.name = "SecretDrawerToggle"
	drawer_btn.position = Vector2(96, 102)
	drawer_btn.size = Vector2(146, btn_h)
	drawer_btn.add_theme_font_size_override("font_size", FontStyles.sz(13, 18, 19))
	VisualAssets.apply_stone_button_style(drawer_btn)
	pop.add_child(drawer_btn)

	var drawer := VBoxContainer.new()
	drawer.name = "SecretSeedDrawer"
	drawer.position = Vector2(14, 148 if not mob else 154)
	drawer.size = Vector2(310, 336)
	drawer.add_theme_constant_override("separation", 5)
	drawer.visible = false
	pop.add_child(drawer)

	var refresh_cb := func() -> void:
		_refresh_status(ui, pop, si, seed_btn, status_lbl, drawer_btn, drawer)

	drawer_btn.pressed.connect(func() -> void:
		Sfx.play("ui_click", 0.04)
		drawer.visible = not drawer.visible
		pop.size = Vector2(338.0, 496.0 if drawer.visible else (154.0 if not mob else 160.0))
		if drawer.visible:
			_populate_drawer(ui, si, drawer, refresh_cb)
	)

	si.text_changed.connect(func(_t: String) -> void:
		refresh_cb.call()
	)
	refresh_cb.call()


static func _refresh_status(ui: HeroSelectUI, _pop: Panel, si: LineEdit, seed_btn: Button, status_lbl: Label, drawer_btn: Button, _drawer: VBoxContainer) -> void:
	var core_cl := SecretSeedMetaService.get_core_clear_count()
	var disc_n := 0
	for sid: String in SecretSeedCatalog.CORE_IDS:
		if SecretSeedMetaService.is_discovered(sid):
			disc_n += 1
	drawer_btn.text = "神秘种子 %d/6 · 印%d" % [disc_n, core_cl]
	var parsed := resolve_for_ui(ui)
	var last_played := str(ui.get_meta("_secret_last_sfx", ""))
	if bool(parsed.get("locked", false)):
		var left := maxi(0, SecretSeedCatalog.CORE_IDS.size() - core_cl)
		status_lbl.text = "🔒 未解锁：再集齐 %d 枚彩蛋贴纸" % left
		status_lbl.add_theme_color_override("font_color", Color(0.95, 0.56, 0.42))
		si.add_theme_stylebox_override("focus", PvzSeedPacketHelper.make_frame_style(Color(1.0, 0.96, 0.90), Color(0.92, 0.36, 0.30), 2, 5))
		seed_btn.modulate = Color.WHITE
		ui.set_meta("_secret_last_sfx", "")
	elif bool(parsed.get("is_secret", false)):
		var sid := str(parsed.get("secret_id", ""))
		var col := SecretSeedCatalog.get_color(sid)
		var mode_tag := "固定#%d" % int(parsed["map_seed"]) if bool(parsed.get("fixed_map", false)) else "随机图"
		status_lbl.text = "★ 彩蛋：%s（%s）" % [SecretSeedCatalog.get_display_name(sid), mode_tag]
		status_lbl.add_theme_color_override("font_color", col)
		si.add_theme_stylebox_override("focus", PvzSeedPacketHelper.make_frame_style(Color(1.0, 0.98, 0.92), col, 3, 5))
		seed_btn.modulate = col
		if last_played != sid:
			ui.set_meta("_secret_last_sfx", sid)
			Sfx.play("dave_short", 0.05, -2.0)
	else:
		status_lbl.text = "支持复合种子：口令:数字 或 SEED:数字"
		status_lbl.add_theme_color_override("font_color", Color(0.88, 0.82, 0.68))
		si.add_theme_stylebox_override("focus", PvzSeedPacketHelper.make_frame_style(Color(1.0, 0.98, 0.90), PvzSeedPacketHelper.GOLD_RIM, 2, 5))
		seed_btn.modulate = Color(1.0, 0.92, 0.45) if si.text.strip_edges() != "" else Color.WHITE
		ui.set_meta("_secret_last_sfx", "")


static func _populate_drawer(ui: HeroSelectUI, si: LineEdit, drawer: VBoxContainer, refresh_cb: Callable) -> void:
	for c in drawer.get_children():
		c.queue_free()
	var ids := SecretSeedCatalog.get_all_ids(SecretSeedMetaService.is_dave_chaos_unlocked())
	for sid: String in ids:
		var def := SecretSeedCatalog.get_def(sid)
		var disc := SecretSeedMetaService.is_discovered(sid)
		var cleared := SecretSeedMetaService.is_cleared(sid)
		var row := Button.new()
		row.custom_minimum_size = Vector2(310, 44 if PlatformProfile.is_mobile() else 38)
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.add_theme_font_size_override("font_size", FontStyles.sz(13, 18, 19))
		row.clip_text = true
		if disc or cleared:
			var badge := "✓ " if cleared else "★ "
			row.text = "%s%s  [%s]" % [badge, str(def["name"]), str(def["canon"])]
			row.tooltip_text = str(def["summary"])
			var col := SecretSeedCatalog.get_color(sid)
			row.add_theme_color_override("font_color", col)
			row.pressed.connect(func() -> void:
				Sfx.play("ui_click", 0.04)
				si.text = str(def["canon"])
				refresh_cb.call()
			)
		else:
			row.text = "???  " + str(def["riddle"])
			row.disabled = true
			row.add_theme_color_override("font_disabled_color", Color(0.86, 0.82, 0.74))
		VisualAssets.apply_stone_button_style(row)
		drawer.add_child(row)
