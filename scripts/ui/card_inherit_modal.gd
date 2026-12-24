extends RefCounted
class_name CardInheritModal

static func open(parent: Node, rd: Node, on_success: Callable, on_cancel: Callable = Callable()) -> void:
	var popup := ConfirmationDialog.new(); popup.name = "CardInheritDialog"
	popup.title = "移栽传功（每幕一次）"
	popup.ok_button_text = "分解并传承"
	popup.cancel_button_text = "取消"
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(470, 180)
	popup.add_child(box)
	var donor := OptionButton.new(); var target := OptionButton.new(); var info := Label.new()
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size = Vector2(450, 74)
	box.add_child(donor); box.add_child(target); box.add_child(info)
	var deck: Array = rd.get("deck")
	var dr := parent.get_tree().root.get_node_or_null("DataRegistry")
	for i in range(deck.size()):
		var slot := deck[i] as Dictionary
		var pid := str(slot.get("plant_id", ""))
		var pd := dr.call("get_plant", pid) as PlantData if dr != null else null
		var title := "%s %d阶" % [pd.plant_name if pd != null else pid, int(slot.get("star", 1))]
		if CardInheritService.donor_exp(slot) > 0: donor.add_item(title + "（供体）", i)
		if int(slot.get("star", 1)) < 4: target.add_item(title + "（继承）", i)
	var update := func() -> void:
		var res := CardInheritService.preview(rd, donor.get_selected_id() if donor.item_count > 0 else -1, target.get_selected_id() if target.item_count > 0 else -1)
		popup.get_ok_button().disabled = not bool(res.get("ok", false))
		if bool(res.get("ok", false)):
			var next: Dictionary = res["next"]
			info.text = "永久移除供体（不返金币），继承 %d EXP；目标变为 %d阶 EXP %d。确认后本幕不可再次使用。" % [int(res["exp"]), int(next["star"]), int(next["exp"])]
		else: info.text = str(res.get("reason", "不可传承"))
	donor.item_selected.connect(func(_i: int) -> void: update.call())
	target.item_selected.connect(func(_i: int) -> void: update.call())
	popup.confirmed.connect(func() -> void:
		var res := CardInheritService.transfer(rd, donor.get_selected_id(), target.get_selected_id())
		popup.queue_free()
		if bool(res.get("ok", false)): on_success.call("移栽传功成功：继承 %d EXP" % int(res["exp"]))
		elif on_cancel.is_valid(): on_cancel.call()
	)
	popup.canceled.connect(func() -> void:
		popup.queue_free()
		if on_cancel.is_valid(): on_cancel.call()
	)
	parent.add_child(popup)
	update.call()
	popup.popup_centered(Vector2i(500, 245))
