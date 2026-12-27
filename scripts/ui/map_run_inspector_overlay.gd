extends CanvasLayer
class_name MapRunInspectorOverlay

## 路线图底部栏点开的分队 / 饰品与圣物 / 已拥有植物三页签详览弹层

const OVERLAY_NAME: String = "MapRunInspectorOverlay"

var active_tab: String = "items"
var _body: VBoxContainer = null
var _tab_btns: Dictionary = {}


static func open(host: Node, initial_tab: String = "items") -> MapRunInspectorOverlay:
	if host == null:
		return null
	var existing: MapRunInspectorOverlay = host.get_node_or_null(OVERLAY_NAME) as MapRunInspectorOverlay
	if existing != null and is_instance_valid(existing):
		existing.switch_tab(initial_tab)
		return existing
	var ov: MapRunInspectorOverlay = MapRunInspectorOverlay.new()
	ov.name = OVERLAY_NAME
	ov.layer = 55
	ov.active_tab = initial_tab
	host.add_child(ov)
	return ov


func _ready() -> void:
	_build_shell()
	switch_tab(active_tab)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	Sfx.play("ui_click", 0.04)
	queue_free()


func _build_shell() -> void:
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.02, 0.01, 0.72)
	dim.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			_close()
	)
	root.add_child(dim)

	var win: Panel = Panel.new()
	win.name = "InspectorWindow"
	win.position = Vector2(120.0, 70.0)
	win.size = Vector2(1040.0, 580.0)
	win.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.12, 0.09, 0.06, 0.97), Color(0.66, 0.50, 0.24, 0.96)))
	root.add_child(win)

	var tab_bar: HBoxContainer = HBoxContainer.new()
	tab_bar.position = Vector2(20.0, 14.0); tab_bar.size = Vector2(880.0, 40.0)
	tab_bar.add_theme_constant_override("separation", 10)
	win.add_child(tab_bar)

	var item_cnt: int = RunData.boss_relics.size() + RunData.owned_items.size()
	for sp: Variant in [
		["brain", "TabBrain", "分队与属性"],
		["items", "TabItems", "饰品与圣物 (%d)" % item_cnt],
		["plants", "TabPlants", "已拥有植物 (%d)" % RunData.deck.size()],
	]:
		var arr: Array = sp as Array
		var key: String = str(arr[0])
		var btn: Button = Button.new()
		btn.name = str(arr[1]); btn.text = str(arr[2])
		btn.custom_minimum_size = Vector2(190.0, 38.0)
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", FontStyles.sz(14, 16, 18))
		btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); switch_tab(key))
		tab_bar.add_child(btn)
		_tab_btns[key] = btn

	var close_btn: Button = Button.new()
	close_btn.name = "CloseButton"; close_btn.text = "关闭"
	close_btn.position = Vector2(924.0, 14.0); close_btn.size = Vector2(96.0, 38.0)
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.add_theme_font_size_override("font_size", FontStyles.sz(14, 16, 18))
	VisualAssets.apply_stone_button_style(close_btn)
	close_btn.pressed.connect(_close)
	win.add_child(close_btn)

	var sep: ColorRect = ColorRect.new()
	sep.position = Vector2(20.0, 62.0); sep.size = Vector2(1000.0, 2.0)
	sep.color = Color(0.56, 0.42, 0.20, 0.65); sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	win.add_child(sep)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.position = Vector2(20.0, 74.0); scroll.size = Vector2(1000.0, 488.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	win.add_child(scroll)

	_body = VBoxContainer.new()
	_body.name = "InspectorBody"
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 12)
	scroll.add_child(_body)


func switch_tab(tab_key: String) -> void:
	active_tab = tab_key if tab_key in ["brain", "items", "plants"] else "items"
	for k: Variant in _tab_btns:
		var ks: String = str(k)
		var btn: Button = _tab_btns[ks] as Button
		if ks == active_tab: VisualAssets.apply_cta_button_style(btn)
		else: VisualAssets.apply_stone_button_style(btn)
	if _body == null: return
	for ch: Node in _body.get_children():
		_body.remove_child(ch); ch.queue_free()
	match active_tab:
		"brain": MapRunInfoRenderer.render_brain_tab(_body)
		"plants": MapRunInfoRenderer.render_plants_tab(_body)
		_: MapRunInfoRenderer.render_items_tab(_body)
