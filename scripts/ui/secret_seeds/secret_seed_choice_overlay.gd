extends CanvasLayer
class_name SecretSeedChoiceOverlay

## 彩蛋种子选择弹窗（PvZ1厚木框 + 羊皮纸 + 70%遮罩）：血月开局驱魔工具二选一 & 幕末彩蛋强化三选一

signal choice_made(choice_id: String)

var _picked_id: String = ""


static func try_open_vampire_tool_pick(parent: Node, rd: Node) -> String:
	if parent == null or rd == null or not SecretSeedVampire.needs_opening_tool_pick(rd):
		return ""
	var choices: Array[Dictionary] = [
		{"id": "garlic", "title": "大蒜", "badge": "驱魔·禁疗", "desc": "吸血鬼啃咬后承受30%当前血量真伤，并陷入8s蒜毒厌食（禁疗+减速25%）。", "pid": "garlic"},
		{"id": "plantern", "title": "路灯花", "badge": "驱魔·圣光", "desc": "3×3光照内持续灼烧吸血鬼（分幕28/55/100 DPS），并压制75%吸血效率。", "pid": "plantern"},
	]
	var ov := _create(parent, "血月降临：选择你的驱魔工具", "第一幕首领战后将免费补送另一株", choices, Color(0.95, 0.34, 0.38))
	var chosen: String = await ov.choice_made
	if chosen != "":
		SecretSeedVampire.apply_tool_choice(rd, chosen)
	return chosen


static func try_open_act_upgrade(parent: Node, rd: Node) -> String:
	if parent == null or rd == null or not SecretSeedService.is_active(rd):
		return ""
	var raw_choices := SecretSeedService.get_act_upgrade_choices(rd)
	var choices: Array[Dictionary] = []
	for c in raw_choices:
		if not bool(c.get("owned", false)):
			choices.append(c)
	if choices.is_empty():
		return ""
	var sid := SecretSeedService.get_id(rd)
	var title := "彩蛋强化 · %s" % SecretSeedCatalog.get_display_name(sid)
	var ov := _create(parent, title, "击败本幕首领！选择 1 项专属彩蛋强化", choices, SecretSeedCatalog.get_color(sid))
	var chosen: String = await ov.choice_made
	if chosen != "":
		SecretSeedService.grant_upgrade(rd, chosen)
	return chosen


static func _create(parent: Node, title_txt: String, sub_txt: String, choices: Array[Dictionary], accent: Color) -> SecretSeedChoiceOverlay:
	var ov := SecretSeedChoiceOverlay.new()
	ov.layer = 115
	ov.process_mode = Node.PROCESS_MODE_ALWAYS
	ov.name = "SecretSeedChoiceOverlay"
	parent.add_child(ov)
	ov._build_ui(title_txt, sub_txt, choices, accent)
	return ov


func _build_ui(title_txt: String, sub_txt: String, choices: Array[Dictionary], accent: Color) -> void:
	var dim := ColorRect.new()
	dim.name = "DimOverlay"
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.0, 0.0, 0.0, 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var pw := 940.0 if choices.size() >= 3 else 740.0
	var ph := 456.0
	var panel := Panel.new()
	panel.position = Vector2((1280.0 - pw) * 0.5, (720.0 - ph) * 0.5)
	panel.size = Vector2(pw, ph)
	panel.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_board(Pvz1UiStyle.WOOD_BG, accent, 12))
	add_child(panel)

	var t_lbl := Label.new()
	t_lbl.text = title_txt
	t_lbl.position = Vector2(20, 16)
	t_lbl.size = Vector2(pw - 40, 40)
	t_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t_lbl.add_theme_font_size_override("font_size", FontStyles.sz(26, 26, 30))
	t_lbl.add_theme_color_override("font_color", Pvz1UiStyle.GOLD_TEXT)
	FontStyles.apply_title(t_lbl)
	panel.add_child(t_lbl)

	var s_lbl := Label.new()
	s_lbl.text = sub_txt
	s_lbl.position = Vector2(20, 56)
	s_lbl.size = Vector2(pw - 40, 28)
	s_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s_lbl.add_theme_font_size_override("font_size", FontStyles.sz(15, 18, 20))
	s_lbl.add_theme_color_override("font_color", Pvz1UiStyle.WOOD_LIGHT_TEXT)
	panel.add_child(s_lbl)

	var row := HBoxContainer.new()
	row.position = Vector2(28, 96)
	row.size = Vector2(pw - 56, 326)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	panel.add_child(row)

	var cw := (pw - 56.0 - float(choices.size() - 1) * 20.0) / maxf(1.0, float(choices.size()))
	for ch in choices:
		row.add_child(_build_card(ch, cw, accent))
	MobileViewportHelper.attach_centered_layout(self)


func _build_card(ch: Dictionary, cw: float, accent: Color) -> Panel:
	var card := Panel.new()
	card.custom_minimum_size = Vector2(cw, 322)
	card.add_theme_stylebox_override("panel", Pvz1UiStyle.make_paper_card(accent.darkened(0.25), 10, 10, Pvz1UiStyle.PAPER_BG))

	var badge := Label.new()
	badge.text = str(ch.get("badge", "彩蛋强化"))
	badge.position = Vector2(14, 12)
	badge.size = Vector2(cw - 28, 26)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 20))
	badge.add_theme_color_override("font_color", accent.darkened(0.35))
	badge.add_theme_constant_override("outline_size", 0)
	card.add_child(badge)

	var pid := str(ch.get("pid", ""))
	if pid != "":
		var sky: Control = Pvz1UiStyle.make_sky_lawn_backdrop(Vector2((cw - 84.0) * 0.5, 42.0), Vector2(84.0, 78.0))
		card.add_child(sky)
		var ico := TextureRect.new()
		ico.texture = VisualAssets.get_plant_portrait(pid)
		ico.position = Vector2((cw - 76.0) * 0.5, 43.0)
		ico.size = Vector2(76, 76)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		card.add_child(ico)

	var nm := Label.new()
	nm.text = str(ch.get("title", ""))
	nm.position = Vector2(12, 122 if pid != "" else 56)
	nm.size = Vector2(cw - 24, 34)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.add_theme_font_size_override("font_size", FontStyles.sz(22, 22, 26))
	nm.add_theme_color_override("font_color", Pvz1UiStyle.INK_DARK)
	nm.add_theme_constant_override("outline_size", 0)
	FontStyles.apply_title(nm)
	card.add_child(nm)

	var desc := Label.new()
	desc.text = str(ch.get("desc", ""))
	desc.position = Vector2(18, 160 if pid != "" else 102)
	desc.size = Vector2(cw - 36, 98 if pid != "" else 152)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", FontStyles.sz(15, 18, 20))
	desc.add_theme_color_override("font_color", Pvz1UiStyle.INK_MUTED)
	desc.add_theme_constant_override("outline_size", 0)
	card.add_child(desc)

	var btn := Button.new()
	btn.text = "选择"
	btn.position = Vector2(24, 266)
	btn.size = Vector2(cw - 48, 44)
	btn.add_theme_font_size_override("font_size", FontStyles.sz(16, 18, 20))
	VisualAssets.apply_cta_button_style(btn)
	var cid := str(ch.get("id", ""))
	btn.pressed.connect(func() -> void:
		if _picked_id != "":
			return
		_picked_id = cid
		Sfx.play("shop_buy", 0.04)
		choice_made.emit(cid)
		queue_free()
	)
	card.add_child(btn)
	return card
