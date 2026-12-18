extends CanvasLayer
class_name CoreGuideOverlay

## 一页核心玩法速查卡：浓缩大脑、专精、地形天气、余阳经济、动态快捷键与本地试玩日志说明

const CARD_COUNT := 6


static func open(parent: Node, target_layer: int = 122) -> CoreGuideOverlay:
	if parent == null:
		return null
	var ov := CoreGuideOverlay.new()
	ov.layer = target_layer
	ov.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(ov)
	return ov


func _init() -> void:
	layer = 122
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_build_ui()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		queue_free()


func _build_ui() -> void:
	var dim := ColorRect.new(); dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.04, 0.03, 0.78); add_child(dim)
	var win := Panel.new(); win.position = Vector2(120, 65); win.size = Vector2(1040, 590)
	win.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.15, 0.11, 0.06, 0.98), Color(0.76, 0.56, 0.24, 1.0)))
	add_child(win)

	var title := Label.new(); title.position = Vector2(24, 14); title.size = Vector2(560, 34)
	title.text = "❓ 核心玩法速查卡 · 1 页上手"
	title.add_theme_font_size_override("font_size", 22); FontStyles.apply_title(title)
	title.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45)); win.add_child(title)

	var close_btn := Button.new(); close_btn.position = Vector2(898, 12); close_btn.size = Vector2(118, 36)
	close_btn.text = "关闭 [ESC]"; VisualAssets.apply_stone_button_style(close_btn)
	close_btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); queue_free())
	win.add_child(close_btn)

	var grid := GridContainer.new(); grid.position = Vector2(24, 62); grid.size = Vector2(992, 504)
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16); grid.add_theme_constant_override("v_separation", 14)
	win.add_child(grid)

	for spec in _build_cards():
		var card := Panel.new(); card.custom_minimum_size = Vector2(488, 158)
		card.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.11, 0.09, 0.05, 0.94), Color(0.56, 0.42, 0.18, 0.92)))
		var rt := RichTextLabel.new(); rt.position = Vector2(14, 10); rt.size = Vector2(460, 138)
		rt.bbcode_enabled = true; FontStyles.apply_richtext(rt, 14, 14)
		rt.add_theme_color_override("default_color", Color(0.95, 0.93, 0.86))
		rt.text = "[color=#FFE484]【%s】[/color]\n%s" % [str(spec["title"]), str(spec["body"])]
		card.add_child(rt); grid.add_child(card)


func _build_cards() -> Array[Dictionary]:
	var k_bt := SaveService.get_key_label(SaveService.get_action_keycode("bullet_time"))
	var k_gl := SaveService.get_key_label(SaveService.get_action_keycode("glove"))
	var k_fc := SaveService.get_key_label(SaveService.get_action_keycode("focus_fire"))
	var k_sh := SaveService.get_key_label(SaveService.get_action_keycode("shovel"))
	var k_ps := SaveService.get_key_label(SaveService.get_action_keycode("pause"))
	return [
		{
			"title": "🧠 大脑倾向（开局定基调）",
			"body": "10 套大脑各自拥有独立规则、产阳限制与成长机制（如强迫症对称叠层、战狂击杀掉阳、单色重购等）。选角台左侧可逐一查看细则并搭配初始卡组。",
		},
		{
			"title": "⚡ 专精觉醒与构筑联动",
			"body": "第 1 幕第 2 层后中途觉醒 6 大流派专精。可继续凑齐 3 组以上双核共振与单卡铭文；紫卡/传奇升级卡（如大喷菇→忧郁菇、西瓜→冰瓜）需先持有对应底卡才会出现。",
		},
		{
			"title": "🌦️ 地形格子与天气适应",
			"body": "能量砖增伤、冰面令僵尸加速、墓碑占格、运河水路需睡莲或水陆植物；黑夜/迷雾强化菌菇，寒雪优先火炬供暖，冰雹与酷暑可用保护伞格挡遮阴。",
		},
		{
			"title": "☀ 余阳、经济与商店前瞻",
			"body": "每战余阳会按比例结转下场；戴夫商店第 0 格会自动扫描前方高威胁僵尸推荐对策卡，含免费刷新与特价签。休整营可回血修车、补脑细胞或指定植物升阶。",
		},
		{
			"title": "⏱ 战术技能与当前按键",
			"body": "[%s] 0.3× 缓时已取消冷却可自由开关；[%s] 手套移位；[%s] 集火锁定（支持连杀转移，手动取消按剩余时间返还冷却）；[%s] 铲除植物；[%s] 暂停菜单。" % [k_bt, k_gl, k_fc, k_sh, k_ps],
		},
		{
			"title": "📝 熟人试玩与本地日志",
			"body": "每局会自动将出牌、商店选择、战斗耗时与死因记录到本地 user://telemetry/*.jsonl，仅本地保存不上传，不含个人与设备信息。主菜单左下角点「打开对局日志目录」即可打包反馈。",
		},
	]
