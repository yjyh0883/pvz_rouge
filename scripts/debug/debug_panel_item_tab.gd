extends RefCounted
class_name DebugPanelItemTab

## 调试面板「🎁饰品」分页构建器（搜索 / 筛选 / 批量获得与移除，复用 CheatLoadoutTools）

const COUNTS := [1, 2, 5]


static func _rarity_color(it: ItemData) -> Color:
	return DebugThemeHelper.COL_DANGER.darkened(0.38) if it.is_curse else DebugThemeHelper.COL_NEUTRAL


static func _matches_filter(it: ItemData, filter_key: String, owned_counts: Dictionary) -> bool:
	match filter_key:
		"owned":
			return int(owned_counts.get(it.item_id, 0)) > 0
		"common":
			return (not it.is_curse) and it.rarity == "common"
		"rare":
			return (not it.is_curse) and it.rarity == "rare"
		"epic":
			return (not it.is_curse) and (it.rarity in ["epic", "legend"])
		"curse":
			return it.is_curse
		_:
			return true


static func build(host: Control, cp: Node) -> Callable:
	var search := LineEdit.new()
	search.placeholder_text = "搜索饰品名 / ID..."
	search.add_theme_font_size_override("font_size", 12)
	host.add_child(search)

	var state := {"filter": "all", "mode": "add"}
	var filter_row := HBoxContainer.new()
	filter_row.add_theme_constant_override("separation", 3)
	host.add_child(filter_row)
	var filter_btns: Dictionary = {}

	var ctrl_row := HBoxContainer.new()
	ctrl_row.add_theme_constant_override("separation", 4)
	var sync_holder: Array[Callable] = []
	var mode_add_btn := DebugPanelTabs._make_btn("＋获得", DebugThemeHelper.COL_ACTIVE_OK, func() -> void:
		state["mode"] = "add"
		if not sync_holder.is_empty(): sync_holder[0].call()
	, 24.0)
	var mode_rem_btn := DebugPanelTabs._make_btn("－移除", DebugThemeHelper.COL_NEUTRAL, func() -> void:
		state["mode"] = "remove"
		if not sync_holder.is_empty(): sync_holder[0].call()
	, 24.0)
	mode_add_btn.add_theme_font_size_override("font_size", 11)
	mode_rem_btn.add_theme_font_size_override("font_size", 11)
	var cnt_opt := OptionButton.new()
	for n in COUNTS:
		cnt_opt.add_item("×%d" % n)
	cnt_opt.add_theme_font_size_override("font_size", 11)
	ctrl_row.add_child(mode_add_btn)
	ctrl_row.add_child(mode_rem_btn)
	ctrl_row.add_child(cnt_opt)
	host.add_child(ctrl_row)

	var info_lbl := DebugPanelTabs._make_label("", Color(0.96, 0.88, 0.52), 11)
	info_lbl.clip_text = true
	host.add_child(info_lbl)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	scroll.add_child(grid)
	host.add_child(scroll)

	var refresh_holder: Array[Callable] = []
	var sync_mode := func() -> void:
		var is_add := str(state["mode"]) == "add"
		DebugThemeHelper.style_toggle(mode_add_btn, is_add, DebugThemeHelper.COL_ACTIVE_OK)
		DebugThemeHelper.style_toggle(mode_rem_btn, not is_add, DebugThemeHelper.COL_DANGER)
	sync_holder.append(sync_mode)
	sync_mode.call()

	var refresh := func(kw: String = "") -> void:
		if not is_instance_valid(grid) or cp == null or cp.get_tree() == null:
			return
		for ch in grid.get_children():
			grid.remove_child(ch)
			ch.queue_free()
		var dr := cp.get_tree().root.get_node_or_null("DataRegistry")
		var rd := cp.get_tree().root.get_node_or_null("RunData")
		if dr == null:
			return
		var owned_counts := {}
		var owned_total := 0
		if rd != null:
			for oid_v in (rd.get("owned_items") as Array):
				var oid := str(oid_v)
				owned_counts[oid] = int(owned_counts.get(oid, 0)) + 1
				owned_total += 1
		if info_lbl.text == "" or info_lbl.text.begins_with("当前持有饰品"):
			info_lbl.text = "当前持有饰品：%d 件" % owned_total
		var items: Array = dr.call("get_all_items") as Array
		var sorted_items: Array[ItemData] = []
		for it_v in items:
			if it_v is ItemData:
				sorted_items.append(it_v as ItemData)
		sorted_items.sort_custom(func(a: ItemData, b: ItemData) -> bool:
			var oa := int(owned_counts.get(a.item_id, 0)) > 0
			var ob := int(owned_counts.get(b.item_id, 0)) > 0
			if oa != ob:
				return oa
			return a.item_id < b.item_id
		)
		var q := kw.strip_edges().to_lower()
		var fk := str(state["filter"])
		for it in sorted_items:
			if not _matches_filter(it, fk, owned_counts):
				continue
			if q != "" and not (q in it.item_id.to_lower()) and not (q in it.item_name.to_lower()):
				continue
			var oc := int(owned_counts.get(it.item_id, 0))
			var btn_txt := ("%s ×%d" % [it.item_name, oc]) if oc > 0 else it.item_name
			var it_id := it.item_id
			var btn := DebugPanelTabs._make_btn(btn_txt, _rarity_color(it), func() -> void:
				var qty := int(COUNTS[cnt_opt.selected])
				var gm := DebugActions.get_game_manager(cp.get_tree())
				var res := CheatLoadoutTools.execute(PackedStringArray(["item", str(state["mode"]), it_id, str(qty)]), gm)
				info_lbl.text = res
				if not refresh_holder.is_empty():
					refresh_holder[0].call(search.text)
			, 28.0)
			btn.add_theme_font_size_override("font_size", 11)
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.clip_text = true
			var tag := "诅咒" if it.is_curse else it.rarity
			btn.tooltip_text = "%s (%s · %s)\n%s" % [it.item_name, it.item_id, tag, it.description]
			grid.add_child(btn)
	refresh_holder.append(refresh)

	for pair in [["all", "全部"], ["owned", "已持"], ["common", "普通"], ["rare", "稀有"], ["epic", "史诗"], ["curse", "诅咒"]]:
		var fk := str(pair[0])
		var fb := DebugPanelTabs._make_btn(str(pair[1]), DebugThemeHelper.COL_ACTIVE if fk == "all" else DebugThemeHelper.COL_NEUTRAL, func() -> void:
			state["filter"] = fk
			for k_v in filter_btns:
				DebugThemeHelper.style_toggle(filter_btns[k_v] as Button, str(k_v) == fk, DebugThemeHelper.COL_ACTIVE)
			refresh.call(search.text)
		, 22.0)
		fb.add_theme_font_size_override("font_size", 10)
		filter_row.add_child(fb)
		filter_btns[fk] = fb

	search.text_changed.connect(func(txt: String) -> void: refresh.call(txt))
	refresh.call("")
	return func() -> void: refresh.call(search.text)
