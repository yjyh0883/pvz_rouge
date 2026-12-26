extends RefCounted
class_name ChallengePactUiHelper

## 节点检视器「挑战契约」按钮与弹窗助手，保持 map_node_inspector.gd <= 295 行。

const BTN_NAME: String = "ChallengePactBtn"


static func sync_inspector_button(inspector: Panel, node: MapNode, launch_btn: Button) -> void:
	if inspector == null or launch_btn == null:
		return
	var btn: Button = inspector.get_node_or_null(BTN_NAME) as Button
	var show_sign: bool = node != null and node.is_available and ChallengePactService.can_sign_pact(RunData, node)
	var show_signed: bool = node != null and node.is_available and ChallengePactService.is_node_signed(RunData, node)
	if not show_sign and not show_signed:
		if btn != null:
			btn.visible = false
		launch_btn.position.x = 14.0
		launch_btn.size.x = 356.0
		return

	if btn == null:
		btn = Button.new()
		btn.name = BTN_NAME
		btn.add_theme_font_size_override("font_size", FontStyles.sz(13, 15, 17))
		VisualAssets.apply_stone_button_style(btn)
		btn.pressed.connect(func() -> void: _on_pressed(inspector, btn))
		inspector.add_child(btn)

	btn.visible = true
	btn.position = Vector2(236.0, launch_btn.position.y)
	btn.size = Vector2(134.0, launch_btn.size.y)
	btn.set_meta("pact_node", node)
	launch_btn.position.x = 14.0
	launch_btn.size.x = 214.0
	if show_signed:
		btn.text = "已签契约"
		btn.disabled = true
		btn.tooltip_text = "本节点挑战契约已激活"
	else:
		btn.text = "挑战契约"
		btn.disabled = false
		btn.tooltip_text = "主动承接挑战换取额外赏金/逆境加冕"


static func _on_pressed(inspector: Panel, btn: Button) -> void:
	var node: MapNode = btn.get_meta("pact_node", null) as MapNode
	if node == null or not ChallengePactService.can_sign_pact(RunData, node):
		return
	var pacts: Array[Dictionary] = ChallengePactService.get_available_pacts(RunData, node)
	if pacts.is_empty():
		return
	var menu: PopupMenu = PopupMenu.new()
	inspector.add_child(menu)
	for i: int in range(pacts.size()):
		var p: Dictionary = pacts[i]
		menu.add_item("%s — %s" % [str(p["title"]), str(p["desc"])], i)
	menu.popup_hide.connect(menu.queue_free)
	menu.id_pressed.connect(func(i: int) -> void:
		if i < 0 or i >= pacts.size():
			return
		var res: Dictionary = ChallengePactService.sign_pact(RunData, node, str(pacts[i]["kind"]))
		if bool(res.get("ok", false)):
			Sfx.play("shop_buy", 0.04)
			var lbtn: Button = btn.get_parent().get_node_or_null("LaunchBtn") as Button
			if inspector.has_method("inspect_node"):
				inspector.call("inspect_node", node, false, true)
			elif lbtn != null:
				sync_inspector_button(inspector, node, lbtn)
	)
	menu.position = Vector2i(btn.get_global_transform_with_canvas().origin + Vector2(-180.0, -76.0))
	menu.popup()
