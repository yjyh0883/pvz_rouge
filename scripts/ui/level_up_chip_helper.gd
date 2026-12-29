extends RefCounted
class_name LevelUpChipHelper



const SKIP_GOLD: = 20


static func get_reroll_cost(run_data: Node) -> int:
	if ItemRelicBonusHelper.has_free_chip_reroll(run_data):
		return 0
	return 15 + RunModifierHelper.get_chip_rerolls(run_data) * 10


static func apply_picked_chip(run_data: Node, choice: Dictionary) -> void :
	if run_data == null or choice.is_empty():
		return
	RunTelemetryService.choose(run_data, "chip", "pick", choice)
	RunModifierHelper.reset_chip_rerolls(run_data)
	var kind: = str(choice.get("kind", ""))
	if kind == "brain_trait":
		BrainLevelTraitService.apply_trait(run_data, choice)
		run_data.call("record_buff_acquired", str(choice.get("title", "大脑特性")), str(choice.get("stat_label", "")), "brain_trait")
	elif kind == "mutator":
		BuildArchetypeService.apply_mutator_chip(run_data, choice)
	elif kind == "duo":
		RunModifierHelper.add_duo(run_data, str(choice.get("id", "")))
		run_data.call("record_buff_acquired", str(choice.get("title", "双核共振")), str(choice.get("stat_label", "")), "duo")
	else:
		run_data.call("apply_stat_deltas", {str(choice["stat"]): float(choice["val"])})
		run_data.call("record_buff_acquired", str(choice.get("title", "芯片")), str(choice.get("stat_label", "")), "chip")
	run_data.set("pending_level_ups", maxi(0, int(run_data.get("pending_level_ups")) - 1))


static func try_reroll(run_data: Node) -> bool:
	if run_data == null:
		return false
	if ItemRelicBonusHelper.has_free_chip_reroll(run_data):
		RunTelemetryService.choose(run_data, "chip", "reroll")
		ItemRelicBonusHelper.consume_free_chip_reroll(run_data)
		return true
	var cost: = get_reroll_cost(run_data)
	if not bool(run_data.call("spend_gold", cost)):
		return false
	RunTelemetryService.choose(run_data, "chip", "reroll")
	RunModifierHelper.inc_chip_rerolls(run_data)
	return true


static func skip_chip(run_data: Node) -> int:
	if run_data == null:
		return 0
	RunModifierHelper.reset_chip_rerolls(run_data)
	run_data.call("add_gold", SKIP_GOLD)
	run_data.set("pending_level_ups", maxi(0, int(run_data.get("pending_level_ups")) - 1))
	RunTelemetryService.choose(run_data, "chip", "skip")
	run_data.call("record_buff_acquired", "跳过大脑芯片", "+%dG 补偿" % SKIP_GOLD, "chip")
	return SKIP_GOLD


static func ensure_action_bar(parent: Control, pos: Vector2, width: float, on_reroll: Callable, on_skip: Callable, visible_now: bool = true) -> HBoxContainer:
	if parent == null:
		return null
	var bar: = parent.get_node_or_null("ChipActionBar") as HBoxContainer
	if bar == null:
		bar = HBoxContainer.new()
		bar.name = "ChipActionBar"
		bar.alignment = BoxContainer.ALIGNMENT_CENTER
		bar.add_theme_constant_override("separation", 18)
		parent.add_child(bar)
	bar.position = pos;bar.size = Vector2(width, 40);bar.visible = visible_now
	for c in bar.get_children():
		c.queue_free()
	if not visible_now:
		return bar
	var cost: = get_reroll_cost(RunData)
	var rr: = Button.new();rr.custom_minimum_size = Vector2(210, 42)
	rr.text = "免费重随芯片" if cost == 0 else ("重随芯片 (%dG)" % cost)
	rr.disabled = not RunData.can_afford_gold(cost)
	rr.add_theme_font_size_override("font_size", FontStyles.sz(15, 18, 21))
	VisualAssets.apply_stone_button_style(rr)
	rr.pressed.connect(on_reroll)
	bar.add_child(rr)

	var sk: = Button.new();sk.custom_minimum_size = Vector2(190, 42)
	sk.text = "跳过 +%dG" % SKIP_GOLD
	sk.add_theme_font_size_override("font_size", FontStyles.sz(15, 18, 21))
	VisualAssets.apply_small_button_style(sk)
	sk.pressed.connect(on_skip)
	bar.add_child(sk)
	return bar


static func render_compact_chips(container: Container, on_picked: Callable) -> void :
	for c in container.get_children():
		c.queue_free()
	var telemetry_choices: Array[Dictionary] = ShopService.roll_level_up_choices(4)
	RunTelemetryService.present(RunData, "chip", telemetry_choices)
	for ch in telemetry_choices:
		var btn: = Button.new()
		btn.custom_minimum_size = Vector2(174, 186);btn.flat = false
		var kind: = str(ch.get("kind", ""))
		var is_mut: = kind == "mutator"; var is_duo: = kind == "duo"; var is_brain: = kind == "brain_trait"
		var r: = str(ch.get("rarity", "common"))
		var is_epic: = r == "epic"; var is_rare: = r == "rare"
		var bg_c: = Color(0.28, 0.12, 0.24, 0.98) if is_duo else (Color(0.18, 0.12, 0.3, 0.98) if is_brain else (Color(0.14, 0.2, 0.28, 0.98) if is_mut else (Color(0.24, 0.12, 0.32, 0.98) if is_epic else (Color(0.16, 0.22, 0.34, 0.96) if is_rare else Color(0.2, 0.14, 0.08, 0.96)))))
		var bd_c: = Color(1.0, 0.46, 0.88, 1.0) if is_duo else (Color(1.0, 0.72, 0.36, 1.0) if is_brain else (Color(0.42, 0.92, 0.98, 1.0) if is_mut else (Color(1.0, 0.78, 0.2, 1.0) if is_epic else (Color(0.38, 0.78, 1.0, 1.0) if is_rare else Color(0.75, 0.56, 0.22, 1.0)))))
		btn.add_theme_stylebox_override("normal", VisualAssets.make_wood_panel_style(bg_c, bd_c))
		btn.add_theme_stylebox_override("hover", VisualAssets.make_wood_panel_style(Color(0.28, 0.22, 0.12, 0.98), Color(1.0, 0.9, 0.25, 1.0)))
		var vb: = VBoxContainer.new();vb.set_anchors_preset(Control.PRESET_FULL_RECT)
		vb.offset_left = 10;vb.offset_top = 12;vb.offset_right = -10;vb.offset_bottom = -10
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE;vb.add_theme_constant_override("separation", 6);btn.add_child(vb)
		var tag_txt: = ("【大脑特性·%s】" % str(ch.get("arch_name", ""))) if is_brain else ("【双核共振】" if is_duo else ("【流派·%s】" % str(ch.get("arch_name", "")) if is_mut else ("【★ 史诗】" if is_epic else ("【稀有】" if is_rare else "【芯片】"))))
		var tag_l: = _lbl(tag_txt, 13, bd_c);tag_l.clip_text = true;tag_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS;vb.add_child(tag_l)
		var ttl_l: = _lbl(str(ch["title"]), 17, Color(1.0, 0.92, 0.38));ttl_l.clip_text = true;ttl_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS;vb.add_child(ttl_l)
		var sc: = ScrollContainer.new();sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED;sc.mouse_filter = Control.MOUSE_FILTER_PASS;TouchScrollGestureController.attach(sc, "vertical", true)
		var st_l: = _lbl(str(ch["stat_label"]), 13, Color(0.98, 0.96, 0.88));st_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(st_l);vb.add_child(sc)
		btn.pressed.connect(on_picked.bind(ch, bd_c))
		container.add_child(btn)


static func _lbl(txt: String, sz: int, col: Color) -> Label:
	var l: = Label.new()
	l.text = txt;l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", FontStyles.sz(sz, 18, maxi(20, sz + 3)));l.add_theme_color_override("font_color", col)
	l.add_theme_constant_override("outline_size", 2)
	return l
