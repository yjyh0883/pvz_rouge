extends CanvasLayer
class_name IZombiePreviewDialog



const PANEL_PATH: = "res://assets/ui/dialog_panel.png"
const HEADER_PATH: = "res://assets/ui/dialog_header.png"
const BRAIN_ICON_PATH: = "res://assets/ui/icon_brain.png"
const BATTLE_SCENE: String = "res://scenes/izombie_game.tscn"


static func enter_from_menu(host: Node) -> void :
	if IZombieSaveService.read_checkpoint().is_empty():
		IZombieMode.enter()
		host.get_tree().change_scene_to_file(BATTLE_SCENE)
	elif not host.has_node("IZombieContinueDialog"):
		open(host)


static func open(host: Node, layer_index: int = 110) -> IZombiePreviewDialog:
	if host == null:
		return null
	var ov: = IZombiePreviewDialog.new()
	ov.name = "IZombieContinueDialog"
	ov.layer = layer_index
	host.add_child(ov)
	return ov


func _ready() -> void :
	process_mode = Node.PROCESS_MODE_ALWAYS
	var checkpoint: Dictionary = IZombieSaveService.read_checkpoint()

	var bg: = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.0, 0.0, 0.0, 0.56)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bg)

	var root: = Control.new()
	root.position = Vector2(360, 128)
	root.size = Vector2(560, 464)
	add_child(root)

	var frame: = NinePatchRect.new()
	frame.position = Vector2(0, 44)
	frame.size = Vector2(560, 420)
	frame.texture = VisualAssets.get_texture(PANEL_PATH)
	frame.patch_margin_left = 48
	frame.patch_margin_top = 56
	frame.patch_margin_right = 56
	frame.patch_margin_bottom = 106
	root.add_child(frame)

	var skull: = TextureRect.new()
	skull.position = Vector2(154, 0)
	skull.size = Vector2(236, 80)
	skull.texture = VisualAssets.get_texture(HEADER_PATH)
	skull.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	skull.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	skull.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(skull)

	var vb: = VBoxContainer.new()
	vb.position = Vector2(52, 86)
	vb.size = Vector2(440, 250)
	vb.add_theme_constant_override("separation", 10)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(vb)

	var hdr: = HBoxContainer.new()
	hdr.alignment = BoxContainer.ALIGNMENT_CENTER
	hdr.add_theme_constant_override("separation", 10)
	hdr.add_child(VisualAssets.make_icon(BRAIN_ICON_PATH, 32.0))
	var title: = Label.new()
	title.text = "我是僵尸"
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(0.95, 0.86, 0.46))
	title.add_theme_color_override("font_outline_color", Color(0.1, 0.08, 0.05))
	title.add_theme_constant_override("outline_size", 5)
	FontStyles.apply_title(title)
	hdr.add_child(title)
	vb.add_child(hdr)

	var summary: = Label.new()
	var saved_stage: int = int(checkpoint.get("stage", 1))
	var at_supply: bool = not (checkpoint.get("supply", {}) as Dictionary).is_empty()
	summary.text = "%s %d/%d\n僵王币 %d" % ["补给站" if at_supply else "第 %d 关" % saved_stage, saved_stage, IZombieMode.MAX_STAGES, int(checkpoint.get("coins", 0))]
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary.add_theme_font_size_override("font_size", 16)
	summary.add_theme_color_override("font_color", Color(0.9, 0.92, 0.86))
	FontStyles.apply_body(summary)
	vb.add_child(summary)

	_add_action(root, "继续攻城", 54.0, func() -> void :
		if IZombieSaveService.restore_checkpoint():
			get_tree().change_scene_to_file(BATTLE_SCENE)
		else:
			summary.text = "读取存档失败"
	)
	var new_button: Button = _add_action(root, "新一局", 210.0, func() -> void :
		IZombieMode.enter()
		get_tree().change_scene_to_file(BATTLE_SCENE)
	)
	new_button.tooltip_text = "开始新一局会覆盖当前检查点"
	_add_action(root, "返回", 366.0, queue_free)


func _add_action(root: Control, label: String, x: float, action: Callable) -> Button:
	var button: Button = Button.new()
	button.position = Vector2(x, 350)
	button.size = Vector2(140, 48)
	button.text = label
	button.add_theme_font_size_override("font_size", 19)
	VisualAssets.apply_stone_button_style(button)
	button.pressed.connect(action)
	root.add_child(button)
	return button


func _unhandled_input(event: InputEvent) -> void :
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_ESCAPE:
		queue_free()
		get_viewport().set_input_as_handled()
