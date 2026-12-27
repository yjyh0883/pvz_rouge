extends CanvasLayer
class_name DifficultySelectOverlay

## 独立全屏难度选择页（不透明 PvZ 书桌 + 羊皮纸图鉴书页 + 极简 4 档大木牌阶梯）

var preview_diff_id: String = "normal"
var preview_asc: int = 0
var _original_diff_id: String = "normal"
var _brain_id: String = "ocd"
var _on_confirm: Callable = Callable()
var _on_asc_changed: Callable = Callable()

var _left_panel: Panel = null
var _left_box: VBoxContainer = null
var _left_scroll: ScrollContainer = null
var _ladder_box: VBoxContainer = null
var _asc_host: VBoxContainer = null


static func open(parent: Node, current_diff_id: String, brain_id: String, on_confirm: Callable, current_asc: int = 0, on_asc_changed: Callable = Callable()) -> DifficultySelectOverlay:
	if parent == null: return null
	var old: Node = parent.get_node_or_null("DifficultySelectOverlay")
	if old != null:
		parent.remove_child(old); old.queue_free()
	var ov: DifficultySelectOverlay = DifficultySelectOverlay.new()
	ov._original_diff_id = current_diff_id if current_diff_id != "" else "normal"
	ov.preview_diff_id = ov._original_diff_id
	ov.preview_asc = 0 if DifficultyConfig.is_casual(ov.preview_diff_id) else clampi(current_asc, 0, AscensionConfig.MAX_ASCENSION)
	ov._brain_id = brain_id if brain_id != "" else "ocd"
	ov._on_confirm = on_confirm
	ov._on_asc_changed = on_asc_changed
	parent.add_child(ov); return ov


func _ready() -> void:
	layer = 105; process_mode = Node.PROCESS_MODE_ALWAYS; name = "DifficultySelectOverlay"
	_build_ui(); _refresh_view(); MobileViewportHelper.attach_centered_layout(self)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		MobileViewportHelper.mark_back_consumed(); queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled(); queue_free()


func preview_tier(diff_id: String) -> void:
	preview_diff_id = diff_id
	if DifficultyConfig.is_casual(diff_id):
		preview_asc = 0
	_refresh_view()


func set_preview_asc(lv: int) -> void:
	var max_unl: int = AscensionConfig.MAX_ASCENSION if UnlockService.bypass_for_test else MetaProgressionService.get_unlocked_ascension()
	preview_asc = 0 if DifficultyConfig.is_casual(preview_diff_id) else clampi(lv, 0, max_unl)
	_refresh_view()


func confirm_tier(diff_id: String) -> void:
	Sfx.play("ui_click", 0.04)
	if DifficultyConfig.is_casual(diff_id):
		preview_asc = 0
	if _on_asc_changed.is_valid(): _on_asc_changed.call(preview_asc)
	if _on_confirm.is_valid(): _on_confirm.call(diff_id)
	queue_free()


func _build_ui() -> void:
	# 不透明暖木书桌底 + 地图木桌纹理，彻底杜绝透出底层界面文字
	var solid_bg: ColorRect = ColorRect.new(); solid_bg.name = "DimOverlay"
	solid_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	solid_bg.color = Color(0.20, 0.12, 0.06, 1.0); add_child(solid_bg)

	var desk_tex: TextureRect = TextureRect.new(); desk_tex.name = "Background"
	desk_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	desk_tex.texture = VisualAssets.get_texture("res://assets/backgrounds/map_bg.jpg")
	desk_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	desk_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	desk_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desk_tex.modulate = Color(0.46, 0.36, 0.24, 1.0); add_child(desk_tex)

	var stage: Control = Control.new(); stage.name = "RootStage"
	stage.position = Vector2.ZERO; stage.size = Vector2(1280.0, 720.0)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(stage)

	var top: Panel = Panel.new(); top.position = Vector2(28.0, 14.0); top.size = Vector2(1224.0, 56.0)
	top.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_oak_panel_style())
	stage.add_child(top)

	var back_btn: Button = Button.new(); back_btn.name = "BackButton"
	back_btn.position = Vector2(10.0, 6.0); back_btn.size = Vector2(146.0, 44.0)
	back_btn.text = "← 返回"; back_btn.focus_mode = Control.FOCUS_NONE
	back_btn.add_theme_font_size_override("font_size", FontStyles.sz(16, 18))
	VisualAssets.apply_stone_button_style(back_btn)
	back_btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); queue_free())
	top.add_child(back_btn)

	var title_l: Label = PvzSeedPacketHelper.make_dark_lbl("挑 战 难 度", FontStyles.sz(26, 28), Color(1.0, 0.92, 0.36), HORIZONTAL_ALIGNMENT_CENTER, true)
	title_l.position = Vector2(240.0, 4.0); title_l.size = Vector2(744.0, 48.0)
	title_l.add_theme_constant_override("outline_size", 4); top.add_child(title_l)

	var brain_pill: PanelContainer = PanelContainer.new()
	brain_pill.position = Vector2(990.0, 7.0); brain_pill.size = Vector2(222.0, 42.0)
	brain_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bp_sb: StyleBoxFlat = PvzSeedPacketHelper.make_frame_style(Color(0.28, 0.16, 0.07, 0.98), Color(0.84, 0.64, 0.28), 2, 8)
	bp_sb.content_margin_left = 10; bp_sb.content_margin_right = 10
	brain_pill.add_theme_stylebox_override("panel", bp_sb)
	var b_row: HBoxContainer = HBoxContainer.new(); b_row.alignment = BoxContainer.ALIGNMENT_CENTER
	b_row.add_theme_constant_override("separation", 8); b_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var emblem_px: float = 36.0 if PlatformProfile.is_mobile() else 30.0
	var b_emb: Control = BrainSelectStep1Helper.build_emblem(_brain_id, str(BrainTraitCatalog.get_trait(_brain_id).get("icon_plant_id", "peashooter")), emblem_px)
	b_emb.custom_minimum_size = Vector2(emblem_px, emblem_px); b_row.add_child(b_emb)
	var b_short: String = str(BrainTraitCatalog.get_trait(_brain_id).get("name", "")).replace("大脑", "")
	b_row.add_child(PvzSeedPacketHelper.make_dark_lbl(b_short, FontStyles.sz(16, 18), Color(1.0, 0.96, 0.80), HORIZONTAL_ALIGNMENT_LEFT, true))
	brain_pill.add_child(b_row); top.add_child(brain_pill)

	_left_panel = Panel.new(); _left_panel.name = "LeftDashboardPanel"
	_left_panel.position = Vector2(28.0, 84.0); _left_panel.size = Vector2(424.0, 610.0)
	stage.add_child(_left_panel)
	_left_box = VBoxContainer.new(); _left_box.position = Vector2(18.0, 14.0); _left_box.size = Vector2(388.0, 582.0)
	_left_box.add_theme_constant_override("separation", 8); _left_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_left_panel.add_child(_left_box)

	var right_host: Control = Control.new(); right_host.name = "RightLadderHost"
	right_host.position = Vector2(468.0, 84.0); right_host.size = Vector2(784.0, 610.0)
	stage.add_child(right_host)
	_asc_host = VBoxContainer.new()
	_asc_host.position = Vector2.ZERO; _asc_host.size = Vector2(784.0, 58.0)
	right_host.add_child(_asc_host)
	_ladder_box = VBoxContainer.new()
	_ladder_box.position = Vector2(0.0, 66.0); _ladder_box.size = Vector2(784.0, 544.0)
	_ladder_box.add_theme_constant_override("separation", 8)
	right_host.add_child(_ladder_box)


func _refresh_view() -> void:
	var pv: Dictionary = DifficultySelectHelper.get_tier_view(preview_diff_id, _brain_id)
	var rim: Color = pv["rim"] as Color
	if _left_panel != null:
		var l_sb: StyleBoxFlat = PvzSeedPacketHelper.make_parchment_style()
		l_sb.border_color = rim.lerp(PvzSeedPacketHelper.PARCHMENT_BORDER, 0.35)
		l_sb.set_border_width_all(3); l_sb.border_width_bottom = 6
		_left_panel.add_theme_stylebox_override("panel", l_sb)
	DifficultySelectHelper.render_left_dashboard(_left_box, preview_diff_id, _brain_id)
	if _left_scroll != null: _left_scroll.scroll_vertical = 0
	_render_ladder()


func _render_ladder() -> void:
	if _asc_host != null:
		for c: Node in _asc_host.get_children():
			_asc_host.remove_child(c); c.queue_free()
		_asc_host.add_child(DifficultyAscensionUiHelper.build_bar(preview_diff_id, preview_asc, set_preview_asc))
	for c: Node in _ladder_box.get_children():
		_ladder_box.remove_child(c); c.queue_free()
	for tier: Dictionary in DifficultyConfig.get_all_tiers():
		_ladder_box.add_child(_build_tier_row(str(tier.get("id", "normal"))))


func _build_tier_row(did: String) -> Control:
	var v: Dictionary = DifficultySelectHelper.get_tier_view(did, _brain_id)
	var badge_bg: Color = v["badge_bg"] as Color
	var p_ink: Color = v["parchment_ink"] as Color
	var focused: bool = (did == preview_diff_id)
	var is_cur_saved: bool = (did == _original_diff_id)
	var eff_m: String = BrainMedalHelper.get_effective_diff_medal(_brain_id, did)

	var mobile: bool = PlatformProfile.is_mobile()
	var row_h: float = 126.0
	var row_btn: Button = Button.new(); row_btn.name = "TierRow_" + did
	row_btn.custom_minimum_size = Vector2(784.0, row_h)
	row_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row_btn.focus_mode = Control.FOCUS_NONE
	row_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var sb: StyleBoxFlat = PvzSeedPacketHelper.make_frame_style(
		Color(0.98, 0.93, 0.80, 1.0) if focused else Color(0.45, 0.29, 0.14, 0.98),
		badge_bg if focused else Color(0.68, 0.45, 0.22, 1.0),
		4 if focused else 2, 10
	)
	sb.border_width_bottom = 6 if focused else 5
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.40); sb.shadow_size = 5; sb.shadow_offset = Vector2(0, 3)
	var h_sb: StyleBoxFlat = sb.duplicate() as StyleBoxFlat
	h_sb.border_color = Color(1.0, 0.86, 0.28)
	row_btn.add_theme_stylebox_override("normal", sb)
	for st: String in ["hover", "pressed", "focus"]:
		row_btn.add_theme_stylebox_override(st, h_sb)
	row_btn.pressed.connect(func() -> void:
		if focused: confirm_tier(did)
		else: Sfx.play("ui_click", 0.04); preview_tier(did)
	)

	if focused:
		var bar: ColorRect = ColorRect.new(); bar.position = Vector2(3.0, 3.0); bar.size = Vector2(10.0, row_h - 9.0)
		bar.color = badge_bg; bar.mouse_filter = Control.MOUSE_FILTER_IGNORE; row_btn.add_child(bar)
		var ptr: Label = PvzSeedPacketHelper.make_ink_lbl("▸", 32, p_ink, HORIZONTAL_ALIGNMENT_CENTER, false, true)
		ptr.position = Vector2(16.0, 44.0); ptr.size = Vector2(26.0, 46.0); row_btn.add_child(ptr)

	var ico_wrap: Panel = Panel.new()
	ico_wrap.position = Vector2(44.0 if focused else 24.0, 36.0); ico_wrap.size = Vector2(68.0, 68.0)
	ico_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ico_wrap.add_theme_stylebox_override("panel", PvzSeedPacketHelper.make_frame_style(
		Color(0.95, 0.88, 0.72, 1.0) if focused else Color(0.30, 0.18, 0.08, 0.94),
		badge_bg if (focused or eff_m != "") else Color(0.74, 0.56, 0.34, 0.92), 2, 34
	))
	var m_ico: TextureRect = VisualAssets.make_icon(BrainMedalHelper.get_medal_path(eff_m if eff_m != "" else did), 56.0)
	m_ico.position = Vector2(6.0, 6.0)
	if eff_m == "": m_ico.modulate = Color(0.86, 0.82, 0.74, 0.88)
	ico_wrap.add_child(m_ico); row_btn.add_child(ico_wrap)

	var tx: float = 124.0 if focused else 108.0
	var tw: float = 478.0 if focused else 646.0
	var title_row: HBoxContainer = HBoxContainer.new(); title_row.position = Vector2(tx, 16.0); title_row.size = Vector2(tw, 38.0)
	title_row.add_theme_constant_override("separation", 10); title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if focused:
		title_row.add_child(PvzSeedPacketHelper.make_ink_lbl(str(v["name"]), FontStyles.sz(26, 28), p_ink, HORIZONTAL_ALIGNMENT_LEFT, false, true))
	else:
		title_row.add_child(PvzSeedPacketHelper.make_dark_lbl(str(v["name"]), FontStyles.sz(24, 26), Color(1.0, 0.97, 0.86), HORIZONTAL_ALIGNMENT_LEFT, true))
	row_btn.add_child(title_row)

	var sum_l: Label = (
		PvzSeedPacketHelper.make_ink_lbl(str(v["short_summary"]), FontStyles.sz(18, 19), FontStyles.INK_PARCHMENT_PRIMARY, HORIZONTAL_ALIGNMENT_LEFT, true, false)
		if focused else
		PvzSeedPacketHelper.make_dark_lbl(str(v["short_summary"]), FontStyles.sz(17, 19), Color(1.0, 0.96, 0.86), HORIZONTAL_ALIGNMENT_LEFT, false, true)
	)
	sum_l.name = "TierSummaryLabel"
	sum_l.position = Vector2(tx, 58.0); sum_l.size = Vector2(tw, 36.0); row_btn.add_child(sum_l)
	if mobile:
		sum_l.add_theme_font_size_override("font_size", FontStyles.sz(18, 19, 20))
		sum_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	if focused:
		var sub_l: Label = PvzSeedPacketHelper.make_ink_lbl(str(v["focus_sub"]), FontStyles.sz(15, 16), FontStyles.INK_PARCHMENT_MUTED, HORIZONTAL_ALIGNMENT_LEFT, true, false)
		sub_l.position = Vector2(tx, 98.0); sub_l.size = Vector2(tw, 28.0); row_btn.add_child(sub_l)

		var cbtn: Button = Button.new(); cbtn.name = "ConfirmTierButton_" + did
		cbtn.position = Vector2(616.0, 28.0); cbtn.size = Vector2(146.0, 84.0)
		cbtn.text = "✓ 当前难度" if is_cur_saved else "✓ 确定"
		cbtn.focus_mode = Control.FOCUS_NONE
		cbtn.add_theme_font_size_override("font_size", FontStyles.sz(20, 22))
		VisualAssets.apply_cta_button_style(cbtn)
		cbtn.pressed.connect(func() -> void: confirm_tier(did))
		row_btn.add_child(cbtn)
	return row_btn
