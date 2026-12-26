extends RefCounted
class_name SaveCodeDialogHelper

## 存档码导入弹窗助手（支持粘贴剪贴板 PVZR1:... 并校验恢复）


static func open(host_layer: CanvasLayer, tree: SceneTree, on_imported: Callable) -> Control:
	if host_layer == null:
		return null
	var existing := host_layer.get_node_or_null("SaveCodeImportModal") as Control
	if existing != null and is_instance_valid(existing):
		existing.queue_free()

	var root := Control.new()
	root.name = "SaveCodeImportModal"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.z_index = 20
	host_layer.add_child(root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.02, 0.68)
	root.add_child(dim)

	var vp := host_layer.get_viewport()
	var vsz := vp.get_visible_rect().size if vp != null else Vector2(1280.0, 720.0)
	var card := Panel.new()
	card.size = Vector2(680.0, 368.0)
	card.position = Vector2(roundf((vsz.x - 680.0) * 0.5), roundf((vsz.y - 368.0) * 0.5))
	card.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.16, 0.11, 0.06, 0.98), Color(0.92, 0.72, 0.24, 1.0)))
	root.add_child(card)

	var title := Label.new()
	title.text = "导入存档码（PVZR1）"
	title.position = Vector2(20.0, 14.0)
	title.size = Vector2(640.0, 32.0)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(1.0, 0.92, 0.40))
	FontStyles.apply_title(title)
	card.add_child(title)

	var tip := Label.new()
	tip.text = "请粘贴从手机或电脑「复制存档码」得到的 PVZR1:... 字符串（自动忽略换行与空格）"
	tip.position = Vector2(24.0, 48.0)
	tip.size = Vector2(632.0, 48.0) if PlatformProfile.is_mobile() else Vector2(632.0, 24.0)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.add_theme_font_size_override("font_size", FontStyles.sz(13, 18))
	tip.add_theme_color_override("font_color", Color(0.84, 0.92, 0.80))
	card.add_child(tip)

	var edit := TextEdit.new()
	edit.name = "SaveCodeTextEdit"
	edit.position = Vector2(24.0, 100.0 if PlatformProfile.is_mobile() else 78.0)
	edit.size = Vector2(632.0, 158.0 if PlatformProfile.is_mobile() else 180.0)
	edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	edit.placeholder_text = "PVZR1:..."
	edit.add_theme_font_size_override("font_size", FontStyles.sz(13, 18))
	card.add_child(edit)

	var status := Label.new()
	status.name = "SaveCodeStatus"
	status.position = Vector2(24.0, 266.0)
	status.size = Vector2(632.0, 26.0)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_theme_font_size_override("font_size", FontStyles.sz(13, 18))
	status.add_theme_color_override("font_color", Color(1.0, 0.82, 0.48))
	card.add_child(status)

	var row := HBoxContainer.new()
	row.position = Vector2(24.0, 300.0)
	row.size = Vector2(632.0, 48.0)
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)

	var paste_btn := Button.new()
	paste_btn.text = "粘贴剪贴板"
	paste_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	paste_btn.add_theme_font_size_override("font_size", FontStyles.sz(16, 20))
	paste_btn.focus_mode = Control.FOCUS_NONE
	VisualAssets.apply_stone_button_style(paste_btn)
	paste_btn.pressed.connect(func() -> void:
		Sfx.play("ui_click", 0.03)
		var clip := DisplayServer.clipboard_get().strip_edges()
		if clip == "":
			status.text = "剪贴板为空"
			status.add_theme_color_override("font_color", Color(1.0, 0.56, 0.42))
		else:
			edit.text = clip
			status.text = "已填入 %d 字符，点击「校验并导入」" % clip.length()
			status.add_theme_color_override("font_color", Color(0.76, 0.96, 0.72))
	)
	row.add_child(paste_btn)

	var import_btn := Button.new()
	import_btn.text = "校验并导入"
	import_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	import_btn.add_theme_font_size_override("font_size", FontStyles.sz(16, 20))
	import_btn.focus_mode = Control.FOCUS_NONE
	VisualAssets.apply_cta_button_style(import_btn)
	import_btn.pressed.connect(func() -> void:
		var parsed := MobileSaveBundleService.parse_import_text(edit.text)
		if not bool(parsed["ok"]):
			Sfx.play("ui_error", 0.03)
			status.text = str(parsed.get("error", "存档码校验失败"))
			status.add_theme_color_override("font_color", Color(1.0, 0.46, 0.38))
			return
		var res := MobileSaveBundleService.restore_bundle(parsed["bundle"] as Dictionary, tree, true)
		if not bool(res["ok"]):
			Sfx.play("ui_error", 0.03)
			status.text = str(res.get("error", "导入失败"))
			status.add_theme_color_override("font_color", Color(1.0, 0.46, 0.38))
			return
		Sfx.play("ui_click", 0.03)
		root.queue_free()
		if on_imported.is_valid():
			on_imported.call(res)
	)
	row.add_child(import_btn)

	var cancel_btn := Button.new()
	cancel_btn.text = "取消"
	cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel_btn.add_theme_font_size_override("font_size", FontStyles.sz(16, 20))
	cancel_btn.focus_mode = Control.FOCUS_NONE
	VisualAssets.apply_stone_button_style(cancel_btn)
	cancel_btn.pressed.connect(func() -> void:
		Sfx.play("ui_click", 0.03)
		root.queue_free()
	)
	row.add_child(cancel_btn)
	return root
