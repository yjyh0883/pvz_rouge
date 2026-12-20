extends CanvasLayer
class_name IZombiePreviewDialog

## 「我是僵尸」僵王种僵尸肉鸽模式预告弹窗（PvZ1 dialog_panel + skull header 风格）

const PANEL_PATH := "res://assets/ui/dialog_panel.png"
const HEADER_PATH := "res://assets/ui/dialog_header.png"
const BRAIN_ICON_PATH := "res://assets/ui/icon_brain.png"


static func open(host: Node, layer_index: int = 110) -> IZombiePreviewDialog:
	if host == null:
		return null
	var ov := IZombiePreviewDialog.new()
	ov.layer = layer_index
	host.add_child(ov)
	return ov


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var mode_data := GameModeCatalog.get_mode(GameModeCatalog.MODE_I_ZOMBIE)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.0, 0.0, 0.0, 0.56)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bg)

	var root := Control.new()
	root.position = Vector2(360, 128)
	root.size = Vector2(560, 464)
	add_child(root)

	var frame := NinePatchRect.new()
	frame.position = Vector2(0, 44)
	frame.size = Vector2(560, 420)
	frame.texture = VisualAssets.get_texture(PANEL_PATH)
	frame.patch_margin_left = 48
	frame.patch_margin_top = 56
	frame.patch_margin_right = 56
	frame.patch_margin_bottom = 106
	root.add_child(frame)

	var skull := TextureRect.new()
	skull.position = Vector2(154, 0)
	skull.size = Vector2(236, 80)
	skull.texture = VisualAssets.get_texture(HEADER_PATH)
	skull.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	skull.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	skull.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(skull)

	var vb := VBoxContainer.new()
	vb.position = Vector2(52, 86)
	vb.size = Vector2(440, 250)
	vb.add_theme_constant_override("separation", 10)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.alignment = BoxContainer.ALIGNMENT_CENTER
	hdr.add_theme_constant_override("separation", 10)
	hdr.add_child(VisualAssets.make_icon(BRAIN_ICON_PATH, 32.0))
	var title := Label.new()
	title.text = "我是僵尸 · 敬请期待"
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(0.95, 0.86, 0.46))
	title.add_theme_color_override("font_outline_color", Color(0.10, 0.08, 0.05))
	title.add_theme_constant_override("outline_size", 5)
	FontStyles.apply_title(title)
	hdr.add_child(title)
	vb.add_child(hdr)

	var summary := Label.new()
	summary.text = str(mode_data.get("summary", ""))
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary.add_theme_font_size_override("font_size", 16)
	summary.add_theme_color_override("font_color", Color(0.90, 0.92, 0.86))
	FontStyles.apply_body(summary)
	vb.add_child(summary)

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0, 1)
	sep.color = Color(0.46, 0.48, 0.62, 0.45)
	vb.add_child(sep)

	var pillars: Array = mode_data.get("pillars", []) as Array
	for item in pillars:
		var row := Label.new()
		row.text = "• " + str(item)
		row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_theme_font_size_override("font_size", 14)
		row.add_theme_color_override("font_color", Color(0.76, 0.88, 0.72))
		FontStyles.apply_body(row)
		vb.add_child(row)

	var close_btn := Button.new()
	close_btn.position = Vector2(96, 366)
	close_btn.size = Vector2(352, 74)
	close_btn.text = "知道了"
	close_btn.add_theme_font_size_override("font_size", 26)
	PvzOptionsStyleHelper.apply_slab_action_button(close_btn, Color(0.24, 0.92, 0.16), Color(0.56, 1.0, 0.36))
	close_btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); queue_free())
	root.add_child(close_btn)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_ESCAPE:
		queue_free()
		get_viewport().set_input_as_handled()
