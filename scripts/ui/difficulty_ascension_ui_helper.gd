extends RefCounted
class_name DifficultyAscensionUiHelper

## 难度选择独立页内的单轨进阶（A0–A15）与休闲锁止控制条


static func build_bar(diff_id: String, asc_lv: int, on_step: Callable) -> PanelContainer:
	var is_casual: bool = DifficultyConfig.is_casual(diff_id)
	var max_unl: int = AscensionConfig.MAX_ASCENSION if UnlockService.bypass_for_test else MetaProgressionService.get_unlocked_ascension()
	var shown_lv: int = 0 if is_casual else clampi(asc_lv, 0, AscensionConfig.MAX_ASCENSION)

	var pc: PanelContainer = PanelContainer.new()
	pc.name = "AscensionStepperBar"
	pc.custom_minimum_size = Vector2(784.0, 56.0)
	var bg_col: Color = Color(0.95, 0.91, 0.80, 0.98) if not is_casual else Color(0.88, 0.93, 0.84, 0.96)
	var rim_col: Color = Color(0.66, 0.48, 0.24, 0.96) if not is_casual else Color(0.32, 0.62, 0.30, 0.96)
	var sb: StyleBoxFlat = PvzSeedPacketHelper.make_frame_style(bg_col, rim_col, 2, 9)
	sb.content_margin_left = 12; sb.content_margin_right = 12; sb.content_margin_top = 6; sb.content_margin_bottom = 6
	pc.add_theme_stylebox_override("panel", sb)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	pc.add_child(row)

	var minus_btn: Button = Button.new()
	minus_btn.name = "AscMinusButton"
	minus_btn.text = "−"
	minus_btn.custom_minimum_size = Vector2(44.0, 40.0)
	minus_btn.focus_mode = Control.FOCUS_NONE
	minus_btn.disabled = is_casual or shown_lv <= 0
	VisualAssets.apply_stone_button_style(minus_btn)
	minus_btn.pressed.connect(func() -> void:
		if on_step.is_valid(): on_step.call(maxi(0, shown_lv - 1))
	)
	row.add_child(minus_btn)

	var title_txt: String = "休闲模式 · 不计进阶解锁" if is_casual else ("进阶 A%d / %d" % [shown_lv, AscensionConfig.MAX_ASCENSION])
	var info_vb: VBoxContainer = VBoxContainer.new()
	info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	info_vb.add_theme_constant_override("separation", 1)
	info_vb.add_child(PvzSeedPacketHelper.make_ink_lbl(title_txt, FontStyles.sz(16, 18), Color(0.14, 0.42, 0.14) if is_casual else FontStyles.INK_PARCHMENT_PRIMARY, HORIZONTAL_ALIGNMENT_CENTER, false, true))

	var rule_txt: String = "独立轻松体验，可随时切回标准启用 A0–A15 进阶" if is_casual else ("标准基准，无额外限制（已解锁 A%d）" % max_unl if shown_lv == 0 else str(AscensionConfig.get_tier(shown_lv).get("desc", "")))
	var rule_l: Label = PvzSeedPacketHelper.make_ink_lbl(rule_txt, FontStyles.sz(12, 13), FontStyles.INK_PARCHMENT_MUTED, HORIZONTAL_ALIGNMENT_CENTER, false, false)
	rule_l.clip_text = true
	rule_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	info_vb.add_child(rule_l)
	row.add_child(info_vb)

	var plus_btn: Button = Button.new()
	plus_btn.name = "AscPlusButton"
	plus_btn.text = "+"
	plus_btn.custom_minimum_size = Vector2(44.0, 40.0)
	plus_btn.focus_mode = Control.FOCUS_NONE
	plus_btn.disabled = is_casual or shown_lv >= max_unl
	VisualAssets.apply_stone_button_style(plus_btn)
	plus_btn.pressed.connect(func() -> void:
		if on_step.is_valid(): on_step.call(mini(max_unl, shown_lv + 1))
	)
	row.add_child(plus_btn)

	return pc
