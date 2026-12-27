extends CanvasLayer
class_name CoreGuideOverlay



const CARD_COUNT: = 6


static func open(parent: Node, target_layer: int = 122) -> CoreGuideOverlay:
	if parent == null:
		return null
	var ov: = CoreGuideOverlay.new()
	ov.layer = target_layer
	ov.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(ov)
	return ov


func _init() -> void :
	layer = 122
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void :
	_build_ui()
	MobileViewportHelper.attach_centered_layout(self)


func _notification(what: int) -> void :
	if what == NOTIFICATION_WM_GO_BACK_REQUEST: queue_free()


func _unhandled_input(event: InputEvent) -> void :
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()


func _build_ui() -> void :
	var dim: = ColorRect.new();dim.name = "DimOverlay";dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.04, 0.03, 0.78);add_child(dim)
	var win: = Panel.new();win.position = Vector2(120, 65);win.size = Vector2(1040, 590)
	win.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_board())
	add_child(win)

	var title_icon: = VisualAssets.make_icon("res://assets/ui/ui_guide.png", 30.0)
	title_icon.position = Vector2(22, 14);win.add_child(title_icon)
	var title: = Label.new();title.position = Vector2(58, 14);title.size = Vector2(380, 34)
	title.text = "核心玩法"
	title.add_theme_font_size_override("font_size", FontStyles.sz(22, 24));FontStyles.apply_title(title)
	title.add_theme_constant_override("outline_size", 2)
	title.add_theme_color_override("font_color", Pvz1UiStyle.GOLD_TEXT);win.add_child(title)

	var close_btn: Button = Pvz1UiStyle.make_close_button(win, Vector2(984.0, 10.0), func() -> void : Sfx.play("ui_click", 0.04);queue_free(), 42.0)
	close_btn.name = "CloseButton"

	var grid: = GridContainer.new();grid.position = Vector2(24, 62);grid.size = Vector2(992, 504)
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16);grid.add_theme_constant_override("v_separation", 14)
	win.add_child(grid)

	for spec in _build_cards():
		var card: = Panel.new();card.custom_minimum_size = Vector2(488, 158)
		card.add_theme_stylebox_override("panel", Pvz1UiStyle.make_paper_card(Pvz1UiStyle.CARD_RIM, 12, 10, Pvz1UiStyle.PAPER_BG))
		var ico: = VisualAssets.make_icon(str(spec["icon"]), 60.0 if PlatformProfile.is_mobile() else 52.0)
		ico.position = Vector2(22, 24);card.add_child(ico)
		var head: = Label.new();head.position = Vector2(90, 20);head.size = Vector2(376, 30)
		head.text = str(spec["title"])
		head.add_theme_font_size_override("font_size", FontStyles.sz(18, 20, 22))
		head.add_theme_color_override("font_color", Pvz1UiStyle.INK_DARK)
		head.add_theme_constant_override("outline_size", 0)
		head.add_theme_constant_override("shadow_offset_x", 0)
		head.add_theme_constant_override("shadow_offset_y", 0)
		FontStyles.apply_title(head);card.add_child(head)
		var body: = Label.new();body.position = Vector2(90, 54);body.size = Vector2(378, 90)
		body.text = str(spec["body"])
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_theme_font_size_override("font_size", FontStyles.sz(14, 19, 21))
		body.add_theme_color_override("font_color", Pvz1UiStyle.INK_MUTED)
		body.add_theme_constant_override("outline_size", 0)
		body.add_theme_constant_override("shadow_offset_x", 0)
		body.add_theme_constant_override("shadow_offset_y", 0)
		FontStyles.apply_body(body);card.add_child(body)
		grid.add_child(card)


func _build_cards() -> Array[Dictionary]:
	var show_keys: bool = PlatformProfile.should_show_hotkeys()
	var k_bt: = SaveService.get_key_label(SaveService.get_action_keycode("bullet_time"))
	var k_gl: = SaveService.get_key_label(SaveService.get_action_keycode("glove"))
	var k_fc: = SaveService.get_key_label(SaveService.get_action_keycode("focus_fire"))
	var k_sh: = SaveService.get_key_label(SaveService.get_action_keycode("shovel"))
	var k_ps: = SaveService.get_key_label(SaveService.get_action_keycode("pause"))
	var ctrl_card: Dictionary = {
		"icon": "res://assets/ui/ui_controls.png",
		"title": "快捷键" if show_keys else "触控操作",
		"body": ("%s 缓时 · %s 手套 · %s 铲子 · %s 暂停（%s 集火仅操盘手）" % [k_bt, k_gl, k_sh, k_ps, k_fc]) if show_keys else "拖卡种植 · 滑屏收阳 · 单击看图鉴 · 系统返回键取消/关闭",
	}
	return [
		{
			"icon": "res://assets/ui/icon_brain.png", 
			"title": "大脑倾向", 
			"body": "独立规则与成长，选角台可切换", 
		}, 
		{
			"icon": "res://assets/ui/ui_specialty.png", 
			"title": "专精与流派", 
			"body": "第1幕2层觉醒专精 · 双核共振 · 铭文", 
		}, 
		{
			"icon": "res://assets/ui/ui_weather.png", 
			"title": "地形与天气", 
			"body": "能量砖增伤 · 冰道加速 · 墓碑占格 · 水路需睡莲", 
		}, 
		{
			"icon": "res://assets/ui/ui_economy.png", 
			"title": "余阳与商店", 
			"body": "余阳结转 · 商店推荐 · 休整回血/升阶", 
		}, 
		ctrl_card,
		{
			"icon": "res://assets/ui/ui_log.png", 
			"title": "本地日志", 
			"body": "仅存本地，主菜单左下角可打开", 
		}, 
	]
