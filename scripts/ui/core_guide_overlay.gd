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
	var dim: = ColorRect.new();dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.04, 0.03, 0.78);add_child(dim)
	var win: = Panel.new();win.position = Vector2(120, 65);win.size = Vector2(1040, 590)
	win.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.15, 0.11, 0.06, 0.98), Color(0.76, 0.56, 0.24, 1.0)))
	add_child(win)

	var title_icon: = VisualAssets.make_icon("res://assets/ui/ui_guide.png", 30.0)
	title_icon.position = Vector2(22, 14);win.add_child(title_icon)
	var title: = Label.new();title.position = Vector2(58, 14);title.size = Vector2(380, 34)
	title.text = "核心玩法"
	title.add_theme_font_size_override("font_size", FontStyles.sz(22, 24));FontStyles.apply_title(title)
	title.add_theme_constant_override("outline_size", 2)
	title.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45));win.add_child(title)

	var close_btn: = Button.new();close_btn.position = Vector2(920, 12);close_btn.size = Vector2(96, 36)
	close_btn.text = "ESC";close_btn.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 20));VisualAssets.apply_stone_button_style(close_btn)
	close_btn.pressed.connect( func() -> void : Sfx.play("ui_click", 0.04);queue_free())
	win.add_child(close_btn)

	var grid: = GridContainer.new();grid.position = Vector2(24, 62);grid.size = Vector2(992, 504)
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16);grid.add_theme_constant_override("v_separation", 14)
	win.add_child(grid)

	for spec in _build_cards():
		var card: = Panel.new();card.custom_minimum_size = Vector2(488, 158)
		card.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.11, 0.09, 0.05, 0.94), Color(0.56, 0.42, 0.18, 0.92)))
		var ico: = VisualAssets.make_icon(str(spec["icon"]), 60.0 if PlatformProfile.is_mobile() else 52.0)
		ico.position = Vector2(22, 24);card.add_child(ico)
		var head: = Label.new();head.position = Vector2(90, 20);head.size = Vector2(376, 30)
		head.text = str(spec["title"])
		head.add_theme_font_size_override("font_size", FontStyles.sz(18, 20))
		head.add_theme_color_override("font_color", Color(1.0, 0.9, 0.42))
		head.add_theme_constant_override("outline_size", 2)
		FontStyles.apply_title(head);card.add_child(head)
		var body: = Label.new();body.position = Vector2(90, 54);body.size = Vector2(378, 90)
		body.text = str(spec["body"])
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_theme_font_size_override("font_size", FontStyles.sz(14, 19))
		body.add_theme_color_override("font_color", FontStyles.INK_DARK_PRIMARY)
		body.add_theme_constant_override("outline_size", 1)
		FontStyles.apply_body(body);card.add_child(body)
		grid.add_child(card)


func _build_cards() -> Array[Dictionary]:
	var k_bt: = SaveService.get_key_label(SaveService.get_action_keycode("bullet_time"))
	var k_gl: = SaveService.get_key_label(SaveService.get_action_keycode("glove"))
	var k_fc: = SaveService.get_key_label(SaveService.get_action_keycode("focus_fire"))
	var k_sh: = SaveService.get_key_label(SaveService.get_action_keycode("shovel"))
	var k_ps: = SaveService.get_key_label(SaveService.get_action_keycode("pause"))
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
		{
			"icon": "res://assets/ui/ui_controls.png", 
			"title": "快捷键", 
			"body": "[%s] 缓时 · [%s] 手套 · [%s] 铲子 · [%s] 暂停（[%s] 集火仅操盘手）" % [k_bt, k_gl, k_sh, k_ps, k_fc], 
		}, 
		{
			"icon": "res://assets/ui/ui_log.png", 
			"title": "本地日志", 
			"body": "仅存本地，主菜单左下角可打开", 
		}, 
	]
