extends RefCounted
class_name IZombiePotionShelf


static func build(parent: Control, offers: Array, refresh: Callable) -> void :
	var stack: = VBoxContainer.new()
	stack.position = Vector2(28, 72)
	stack.size.x = 944.0
	stack.add_theme_constant_override("separation", 16)
	parent.add_child(stack)
	var names: Array[String] = []
	for id: String in IZombiePotionRuntime.belt:
		names.append(str(IZombiePotionCatalog.get_offer(id)["short"]))
	var stock: String = "  ·  ".join(names)
	_add_label(stack, "腰带 %d/%d%s" % [names.size(), IZombiePotionRuntime.BELT_SIZE, "  ·  " + stock if not stock.is_empty() else ""], 18, Color("e2cdfb"))
	for offer: Dictionary in offers:
		var id: String = offer["id"]
		var price: int = int(offer["price"])
		var row: = HBoxContainer.new()
		row.add_theme_constant_override("separation", 18)
		stack.add_child(row)
		var bottle_tex: Texture2D = LawnPotionVisual.get_bottle_texture(id)
		if bottle_tex != null:
			var ico := TextureRect.new()
			ico.custom_minimum_size = Vector2(32.0, 38.0)
			ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ico.texture = bottle_tex
			row.add_child(ico)
		else:
			var spacer := Control.new()
			spacer.custom_minimum_size = Vector2(32.0, 38.0)
			spacer.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var dot := ColorRect.new()
			dot.size = Vector2(20.0, 20.0)
			dot.position = Vector2(6.0, 9.0)
			dot.color = Color(offer["color"] as Color, 0.72)
			dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			spacer.add_child(dot)
			row.add_child(spacer)
		var info: = VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		_add_label(info, str(offer["name"]), 19, offer["color"])
		var description: Label = _add_label(info, str(offer["desc"]), 14, Color("e9e5ef"))
		description.custom_minimum_size.x = 585
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var purchase: = Button.new()
		purchase.name = "BuyPotion_" + id
		purchase.custom_minimum_size = Vector2(132, 44)
		purchase.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		purchase.focus_mode = Control.FOCUS_NONE
		purchase.disabled = not IZombiePotionRuntime.can_buy(id, IZombieMode.zomboss_coins, offers)
		purchase.text = "已售出" if id in IZombiePotionRuntime.bought_at_supply else "购买 %d币" % price
		if IZombiePotionRuntime.belt.size() >= IZombiePotionRuntime.BELT_SIZE:
			purchase.tooltip_text = ""
		elif IZombiePotionRuntime.belt.count(id) >= IZombiePotionRuntime.DUPLICATE_CAP:
			purchase.tooltip_text = ""
		VisualAssets.apply_cta_button_style(purchase)
		purchase.pressed.connect( func() -> void :
			var spent: int = IZombiePotionRuntime.buy(id, IZombieMode.zomboss_coins, offers)
			if spent > 0:
				IZombieMode.zomboss_coins -= spent
				IZombieSaveService.save_checkpoint()
				Sfx.play("ui_click", 0.04)
				refresh.call())
		row.add_child(purchase)


static func _add_label(parent: Node, text: String, size: int, color: Color) -> Label:
	var label: = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label
