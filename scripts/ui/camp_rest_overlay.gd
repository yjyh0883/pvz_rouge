extends Control
class_name CampRestOverlay

## 杀戮尖塔风格「花园休整营地」全屏界面（适配 1280×720 与 2000×909 宽屏手机，含 4 大条件工坊）

const OVERLAY_NAME: String = "CampRestOverlay"

var _rd: Node = null
var _on_resolved: Callable = Callable()
var _travel_mode: bool = false
var _event_data: Dictionary = {}
var _resolved: bool = false
var _picker_host: Control = null
var _prev_bgm_id: String = ""


static func open(host: Node, rd: Node, on_resolved: Callable = Callable(), travel_mode: bool = false) -> CampRestOverlay:
	if host == null:
		return null
	var old: Node = host.get_node_or_null(OVERLAY_NAME)
	if old != null:
		old.queue_free()
	var ov := CampRestOverlay.new()
	ov.name = OVERLAY_NAME
	ov._rd = rd
	ov._on_resolved = on_resolved
	ov._travel_mode = travel_mode
	host.add_child(ov)
	return ov


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 65
	if not is_in_group("mvh_font_refresh"):
		add_to_group("mvh_font_refresh")
	MobileViewportHelper.attach_hud_resize(self)
	var am := Sfx.get_manager()
	if am != null: _prev_bgm_id = str(am.get("current_bgm_id"))
	Sfx.bgm("zombies_on_your_lawn", 0.55)
	_refresh_ui()


func _exit_tree() -> void:
	if _prev_bgm_id != "" and _prev_bgm_id != "zombies_on_your_lawn":
		var am := Sfx.get_manager()
		if am != null and is_instance_valid(am) and am.is_inside_tree():
			Sfx.bgm(_prev_bgm_id, 0.55)


func on_display_adapt_changed() -> void:
	if not _resolved:
		_refresh_ui()


func _refresh_ui() -> void:
	for ch: Node in get_children():
		remove_child(ch)
		ch.queue_free()
	_picker_host = null

	var vsz: Vector2 = get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(1280.0, 720.0)
	if size.x < 10.0 or size.y < 10.0:
		position = Vector2.ZERO; size = vsz

	var tod: String = "day" if (_travel_mode or _rd == null) else RunTimeService.resolve_time_of_day(int(RunTimeService.get_state(_rd).get("total_hours", RunTimeService.START_HOUR)))
	var bspec: Dictionary = CampRestCardHelper.resolve_backdrop_spec(tod)
	var bg := TextureRect.new(); bg.name = "Background"
	bg.set_anchors_preset(Control.PRESET_FULL_RECT); bg.position = Vector2.ZERO; bg.size = vsz
	bg.texture = VisualAssets.get_texture(str(bspec["tex"]))
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(bg)
	var dim := ColorRect.new(); dim.name = "DimOverlay"
	dim.set_anchors_preset(Control.PRESET_FULL_RECT); dim.position = Vector2.ZERO; dim.size = vsz
	dim.color = bspec["dim"] as Color; dim.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(dim)

	_event_data = CampRestService.build_event(_rd, _travel_mode)
	var m: Dictionary = ShopMobileLayoutHelper.compute_layout_metrics(get_viewport())
	var stage_w: float = float(m["stage_w"]); var ox: float = float(m["ox"]); var oy: float = float(m["oy"])
	_build_top_bar(ox + 20.0, oy + 10.0, float(m["top_w"]))
	CampRestCardHelper.build_campfire_backdrop(self, _rd, ox + stage_w * 0.5, oy + 636.0, tod)
	var hdr := Pvz1UiStyle.make_wood_label("花园休整营地 · 选择一项行动", 26, 26, Pvz1UiStyle.GOLD_TEXT, true, false, HORIZONTAL_ALIGNMENT_CENTER)
	hdr.position = Vector2(ox + 20.0, oy + 78.0); hdr.size = Vector2(float(m["top_w"]), 42.0); add_child(hdr)
	_render_choice_cards(_event_data.get("choices", []) as Array, ox, oy, stage_w)


func _build_top_bar(x: float, y: float, w: float) -> void:
	var bar := Panel.new()
	bar.position = Vector2(x, y); bar.size = Vector2(w, 56.0)
	bar.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_board())
	add_child(bar)

	var hp: int = int(_rd.get("run_lives")) if _rd != null else 5
	var max_hp: int = RunModifierHelper.get_max_lives(_rd)
	var dmg: int = (_rd.get("damaged_mower_rows") as Array).size() if _rd != null else 0
	var max_m: int = maxi(0, 5 - RunModifierHelper.get_removed_mower_rows(_rd).size())
	var hp_lbl := Pvz1UiStyle.make_wood_label("♥ %d/%d   推车 %d/%d" % [hp, max_hp, maxi(0, max_m - dmg), max_m], 18, 18, Color(1.0, 0.93, 0.42), true, false, HORIZONTAL_ALIGNMENT_LEFT)
	hp_lbl.position = Vector2(18.0, 8.0); hp_lbl.size = Vector2(280.0, 40.0)
	bar.add_child(hp_lbl)

	var gold_pill := Panel.new()
	gold_pill.position = Vector2(304.0, 8.0); gold_pill.size = Vector2(148.0, 40.0); gold_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gold_pill.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_pill(Color(0.24, 0.17, 0.06, 0.96), Color(0.96, 0.78, 0.2, 1.0), 8, 0, 0))
	var coin := VisualAssets.make_icon("res://assets/ui/coin_gold.png", 22.0); coin.position = Vector2(10.0, 9.0); gold_pill.add_child(coin)
	var g_lbl := Pvz1UiStyle.make_wood_label("%dG" % (int(_rd.get("gold")) if _rd != null else 0), 18, 18, Pvz1UiStyle.GOLD_TEXT, true, false, HORIZONTAL_ALIGNMENT_CENTER)
	g_lbl.set_anchors_preset(Control.PRESET_FULL_RECT); g_lbl.offset_left = 30.0; g_lbl.offset_right = -6.0
	gold_pill.add_child(g_lbl); bar.add_child(gold_pill)

	var time_txt: String = "无尽旅行营地" if (_travel_mode or _rd == null) else CampRestService.format_time_status(_rd)
	var t_lbl := Pvz1UiStyle.make_wood_label(time_txt, 17, 18, Color(0.88, 0.96, 1.0), true, false, HORIZONTAL_ALIGNMENT_LEFT)
	t_lbl.position = Vector2(468.0, 8.0); t_lbl.size = Vector2(420.0, 40.0); t_lbl.clip_text = true; bar.add_child(t_lbl)

	var rx: float = w - 16.0
	if _travel_mode:
		var back_btn := Button.new(); back_btn.name = "CampBackBtn"; back_btn.text = "返回"
		back_btn.size = Vector2(96.0, 40.0); rx -= 96.0; back_btn.position = Vector2(rx, 8.0); rx -= 10.0
		ShopMobileLayoutHelper.style_utility_button(back_btn, FontStyles.sz(16, 18, 18))
		back_btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); queue_free()); bar.add_child(back_btn)

	var build_btn := Button.new(); build_btn.name = "CampBuildBtn"; build_btn.text = "构筑"
	build_btn.size = Vector2(106.0, 40.0); rx -= 106.0; build_btn.position = Vector2(rx, 8.0); rx -= 10.0
	ShopMobileLayoutHelper.style_utility_button(build_btn, FontStyles.sz(16, 18, 18))
	build_btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); MapRunInspectorOverlay.open(self, "items")); bar.add_child(build_btn)

	if CampRestService.has_tier4_branch_plant(_rd):
		var t4_btn := Button.new(); t4_btn.name = "CampTier4Btn"; t4_btn.text = "4阶改造"
		t4_btn.size = Vector2(126.0, 40.0); rx -= 126.0; t4_btn.position = Vector2(rx, 8.0)
		VisualAssets.apply_cta_button_style(t4_btn); UiLockIconHelper.tighten_button_margins(t4_btn, 8, 4)
		t4_btn.focus_mode = Control.FOCUS_NONE; t4_btn.add_theme_font_size_override("font_size", FontStyles.sz(16, 18, 18))
		t4_btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); Tier4BranchModal.open(self, _rd, func() -> void: _refresh_ui())); bar.add_child(t4_btn)


func _render_choice_cards(choices: Array, ox: float, oy: float, stage_w: float) -> void:
	if choices.is_empty(): return
	var core_idx: Array[int] = []; var ws_idx: Array[int] = []
	for i: int in range(choices.size()):
		if bool((choices[i] as Dictionary).get("is_workshop", false)): ws_idx.append(i)
		else: core_idx.append(i)
	var split_rows: bool = choices.size() >= 5 and not core_idx.is_empty() and not ws_idx.is_empty()
	var gap_x: float = 16.0; var gap_y: float = 14.0
	var rows: Array = []
	if split_rows:
		rows.append({"idxs": core_idx, "y": oy + 128.0, "h": 170.0, "compact": true, "max_w": 248.0})
		rows.append({"idxs": ws_idx, "y": oy + 128.0 + 170.0 + gap_y, "h": 162.0, "compact": true, "max_w": 248.0})
	elif choices.size() <= 5:
		var all_idx: Array[int] = []
		for i: int in range(choices.size()): all_idx.append(i)
		rows.append({"idxs": all_idx, "y": oy + 146.0, "h": 268.0, "compact": false, "max_w": 236.0})
	else:
		var half: int = int(ceil(float(choices.size()) / 2.0))
		var r1: Array[int] = []; var r2: Array[int] = []
		for i: int in range(choices.size()): (r1 if i < half else r2).append(i)
		rows.append({"idxs": r1, "y": oy + 128.0, "h": 168.0, "compact": true, "max_w": 252.0})
		rows.append({"idxs": r2, "y": oy + 128.0 + 168.0 + gap_y, "h": 162.0, "compact": true, "max_w": 252.0})
	var max_n: int = maxi(1, (rows[0]["idxs"] as Array).size())
	for ri: Variant in rows: max_n = maxi(max_n, ((ri as Dictionary)["idxs"] as Array).size())
	var cw: float = clampf(floorf((stage_w - 80.0 - float(max_n - 1) * gap_x) / float(max_n)), 186.0, float(rows[0]["max_w"]))
	for ri: Variant in rows:
		var r: Dictionary = ri as Dictionary; var idxs: Array = r["idxs"] as Array
		var r_w: float = float(idxs.size()) * cw + float(maxi(0, idxs.size() - 1)) * gap_x
		var sx: float = roundf(ox + (stage_w - r_w) * 0.5)
		for j: int in range(idxs.size()):
			var idx: int = int(idxs[j])
			var card: Button = CampRestCardHelper.build_action_card(choices[idx] as Dictionary, Vector2(cw, float(r["h"])), bool(r["compact"]), _on_pick_choice.bind(idx))
			card.position = Vector2(sx + float(j) * (cw + gap_x), float(r["y"])); add_child(card)


func _on_pick_choice(idx: int) -> void:
	var choices: Array = _event_data.get("choices", []) as Array
	if idx < 0 or idx >= choices.size():
		return
	var ch: Dictionary = choices[idx] as Dictionary
	var etype: String = str(ch.get("effect_type", ""))
	Sfx.play("ui_click", 0.04)
	RunTelemetryService.present(_rd, "event", choices, {"event_id": CampRestService.EVENT_ID})
	match etype:
		"camp_inscription":
			var is_free: bool = bool(ch.get("free_action", false))
			EventPlantPickerHelper.open_camp_inscription_modal(self, _rd, func(sum_txt: String) -> void:
				if is_free:
					FeedbackFX.spawn_buff_banner(self, "免费铭文赠次", sum_txt, Color(0.58, 1.0, 0.58), VisualAssets.get_texture("res://assets/ui/store/packet_upgrade.png"))
					_refresh_ui()
				else:
					RunTimeService.apply_rest(_rd, etype)
					_show_result(sum_txt)
			, is_free)
		"camp_tool_upgrade":
			ShopToolWorkshopHelper.open_camp_tool_modal(self, _rd, func(sum_txt: String) -> void:
				RunTimeService.apply_rest(_rd, etype)
				_show_result(sum_txt)
			)
		"camp_duo_lab":
			ShopLabModal.open(self, func(sum_txt: String) -> void:
				RunTimeService.apply_rest(_rd, etype)
				_show_result(sum_txt)
			, true)
		"inherit_card":
			CardInheritModal.open(self, _rd, func(sum_txt: String) -> void:
				RunTimeService.apply_rest(_rd, etype)
				_show_result(sum_txt)
			)
		"grant_plant_exp_pick":
			_open_exp_picker(ch)
		_:
			var res: Dictionary = MapEventService.apply_choice(_rd, _event_data, idx)
			_show_result(str(res.get("summary", "休整完成。")))


func _open_exp_picker(ch: Dictionary) -> void:
	if _picker_host != null: _picker_host.queue_free()
	var ov := Control.new()
	ov.name = "CampExpPickerModal"; ov.set_anchors_preset(Control.PRESET_FULL_RECT); ov.z_index = 84; ov.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new(); dim.name = "DimOverlay"; dim.set_anchors_preset(Control.PRESET_FULL_RECT); dim.color = Color(0.02, 0.03, 0.04, 0.78); ov.add_child(dim)
	var panel := Panel.new(); panel.position = Vector2(240, 120); panel.size = Vector2(800, 470); panel.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_board()); ov.add_child(panel)
	var paper := Panel.new(); paper.position = Vector2(18, 18); paper.size = Vector2(764, 434); paper.add_theme_stylebox_override("panel", Pvz1UiStyle.make_paper_panel()); panel.add_child(paper)
	var host := Control.new(); host.position = Vector2(12, 8); host.size = Vector2(740, 418); paper.add_child(host)
	var amt: int = int(ch.get("exp_amount", 1))
	EventPlantPickerHelper.show_plant_picker(host, "园丁特训 · 选择 +%d 经验植物" % amt, "grant_plant_exp_pick", amt, func(slot_idx: int) -> void:
		var res: Dictionary = MapEventService.apply_plant_pick(_rd, "grant_plant_exp_pick", slot_idx, amt, 0, null, bool(ch.get("rarity_exp_bonus", false)))
		if bool(res.get("ok", false)): RunTimeService.apply_rest(_rd, "grant_plant_exp_pick")
		Sfx.play("plant_grow", 0.04, -2.0); ov.queue_free(); _show_result(str(res.get("summary", "培养完成。")))
	, func() -> void: ov.queue_free(), false, bool(ch.get("rarity_exp_bonus", false)))
	add_child(ov); Pvz1UiStyle.mark_dismissible_modal(ov); MobileViewportHelper.attach_centered_layout(ov); _picker_host = ov


func _show_result(sum_txt: String) -> void:
	_resolved = true
	if _rd != null and _rd.has_method("record_buff_acquired"):
		_rd.call("record_buff_acquired", "花园休整营地", sum_txt.split("\n")[0], "event")
	if not _travel_mode and _rd != null and _rd.has_method("complete_pending_node"):
		_rd.call("complete_pending_node")
	for ch: Node in get_children():
		if ch.name != "Background" and ch.name != "DimOverlay" and ch.name != "LawnBg":
			remove_child(ch); ch.queue_free()
	var m: Dictionary = ShopMobileLayoutHelper.compute_layout_metrics(get_viewport())
	var ox: float = float(m["ox"]); var oy: float = float(m["oy"]); var stage_w: float = float(m["stage_w"])
	var has_up: bool = _rd != null and int(_rd.get("pending_level_ups")) > 0
	var pw: float = 840.0 if has_up else 680.0
	var ph: float = 490.0 if has_up else 300.0
	var panel := Panel.new()
	panel.position = Vector2(roundf(ox + (stage_w - pw) * 0.5), roundf(oy + (720.0 - ph) * 0.5 - 20.0))
	panel.size = Vector2(pw, ph)
	panel.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_board())
	add_child(panel)
	var hdr := Pvz1UiStyle.make_wood_label("大脑进化" if has_up else "休整完成", 24, 24, Pvz1UiStyle.GOLD_TEXT, true, false, HORIZONTAL_ALIGNMENT_CENTER)
	hdr.position = Vector2(20.0, 14.0); hdr.size = Vector2(pw - 40.0, 38.0); panel.add_child(hdr)
	var paper := Panel.new(); paper.position = Vector2(18.0, 62.0); paper.size = Vector2(pw - 36.0, 96.0 if has_up else 148.0)
	paper.add_theme_stylebox_override("panel", Pvz1UiStyle.make_paper_panel()); panel.add_child(paper)
	var res_l := Pvz1UiStyle.make_ink_label(sum_txt, 18, 18, Pvz1UiStyle.INK_DARK, true, true, HORIZONTAL_ALIGNMENT_CENTER)
	FontStyles.reading_scroll(paper, res_l, Vector2(14.0, 10.0), paper.size - Vector2(28.0, 20.0))
	if has_up:
		var lv_grid := HBoxContainer.new(); lv_grid.position = Vector2(20.0, 174.0); lv_grid.size = Vector2(pw - 40.0, 214.0)
		lv_grid.alignment = BoxContainer.ALIGNMENT_CENTER; lv_grid.add_theme_constant_override("separation", 12); panel.add_child(lv_grid)
		LevelUpChipHelper.render_compact_chips(lv_grid, func(ch_d: Dictionary, bd_c: Color) -> void:
			LevelUpChipHelper.apply_picked_chip(_rd, ch_d)
			FeedbackFX.spawn_buff_banner(self, "大脑芯片：%s" % str(ch_d["title"]), str(ch_d["stat_label"]), bd_c, VisualAssets.get_texture("res://assets/ui/icon_brain.png"))
			Sfx.play("shop_buy", 0.04); _show_result(sum_txt)
		)
		LevelUpChipHelper.ensure_action_bar(panel, Vector2(roundf((pw - 460.0) * 0.5), 406.0), 460.0, func() -> void:
			if LevelUpChipHelper.try_reroll(_rd): Sfx.play("shop_reroll", 0.04); _show_result(sum_txt)
		, func() -> void: LevelUpChipHelper.skip_chip(_rd); Sfx.play("ui_click", 0.04); _show_result(sum_txt), true)
	else:
		var done_btn := Button.new()
		done_btn.position = Vector2(roundf((pw - 260.0) * 0.5), ph - 72.0); done_btn.size = Vector2(260.0, 52.0)
		done_btn.text = "返回旅行营地" if _travel_mode else "继续规划路线"
		done_btn.add_theme_font_size_override("font_size", FontStyles.sz(20, 20, 22))
		VisualAssets.apply_cta_button_style(done_btn); done_btn.focus_mode = Control.FOCUS_NONE
		done_btn.pressed.connect(func() -> void:
			queue_free()
			if _on_resolved.is_valid(): _on_resolved.call()
		)
		panel.add_child(done_btn)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and not MobileViewportHelper.is_back_consumed_this_frame():
		if MobileViewportHelper.close_top_overlay_in(self):
			return
		if _travel_mode and not _resolved:
			MobileViewportHelper.mark_back_consumed()
			queue_free()
