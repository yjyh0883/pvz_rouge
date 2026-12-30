extends RefCounted
class_name TerrainHintCardHelper

## Builds unified dark-oak single terrain cards and multi-terrain digest cards (zero Autoload static refs).


static func build_card(terrain_type: int, meta: Dictionary, is_inspect: bool, pane_w: float, on_dismiss: Callable) -> PanelContainer:
	var mobile: bool = PlatformProfile.is_mobile()
	var accent: Color = meta.get("accent", Color(0.85, 0.72, 0.36)) as Color
	var card: PanelContainer = BattleHintCardStyle.make_card_shell(accent, pane_w)

	var wrap_v := VBoxContainer.new()
	wrap_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap_v.add_theme_constant_override("separation", 5)
	card.add_child(wrap_v)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 9)
	wrap_v.add_child(row)

	var icon_sz := Vector2(36.0, 36.0) if mobile else Vector2(32.0, 32.0)
	var brick_tex: Texture2D = _get_hint_icon(terrain_type)
	var fallback_col: Color = meta.get("swatch", accent) as Color
	row.add_child(BattleHintCardStyle.make_icon_well(brick_tex, fallback_col, icon_sz, accent))

	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 3)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)

	var tag_txt: String = "地形速览" if is_inspect else str(meta.get("tag", ""))
	var tag_col: Color = Color(0.74, 0.92, 1.0) if is_inspect else accent.lightened(0.25)
	var close_cb: Callable = func() -> void:
		if on_dismiss.is_valid():
			on_dismiss.call(card)
	col.add_child(BattleHintCardStyle.make_header_row(
		str(meta.get("name", "")),
		BattleHintCardStyle.TITLE_COLOR,
		not is_inspect,
		close_cb,
		tag_txt,
		tag_col
	))

	var clean_brief: String = _clean_brief(str(meta.get("brief", meta.get("desc", ""))))
	if clean_brief != "":
		col.add_child(BattleHintCardStyle.make_body_label(clean_brief, BattleHintCardStyle.BODY_COLOR, 12, 16))

	if not is_inspect:
		wrap_v.add_child(BattleHintCardStyle.make_progress_bar(accent))
	return card


static func build_digest_card(entries: Array[Dictionary], pane_w: float, on_dismiss: Callable) -> PanelContainer:
	var mobile: bool = PlatformProfile.is_mobile()
	var gold := Color(1.0, 0.84, 0.28, 0.96)
	var card: PanelContainer = BattleHintCardStyle.make_card_shell(gold, pane_w)

	var wrap_v := VBoxContainer.new()
	wrap_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap_v.add_theme_constant_override("separation", 5)
	card.add_child(wrap_v)

	var close_cb: Callable = func() -> void:
		if on_dismiss.is_valid():
			on_dismiss.call(card)
	wrap_v.add_child(BattleHintCardStyle.make_header_row(
		"本关新地形（%d种）" % entries.size(),
		BattleHintCardStyle.TITLE_COLOR,
		true,
		close_cb
	))

	var list_v := VBoxContainer.new()
	list_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list_v.add_theme_constant_override("separation", 3)
	wrap_v.add_child(list_v)

	var icon_sz := Vector2(20.0, 20.0) if mobile else Vector2(18.0, 18.0)
	for entry: Dictionary in entries:
		var t_type: int = int(entry.get("type", 0))
		var meta: Dictionary = entry.get("meta", {}) as Dictionary
		if meta.is_empty():
			continue
		list_v.add_child(_build_digest_row(t_type, meta, icon_sz))

	var footer_txt: String = "长按地块查看详细数值" if mobile else "按住地块查看详细数值"
	var footer := BattleHintCardStyle.make_body_label(footer_txt, BattleHintCardStyle.MUTED_COLOR, 11, 13)
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	wrap_v.add_child(footer)

	wrap_v.add_child(BattleHintCardStyle.make_progress_bar(gold))
	return card


static func _build_digest_row(terrain_type: int, meta: Dictionary, icon_sz: Vector2) -> PanelContainer:
	var accent: Color = meta.get("accent", Color(0.85, 0.72, 0.36)) as Color
	var row_panel := PanelContainer.new()
	row_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rsb := StyleBoxFlat.new()
	rsb.bg_color = BattleHintCardStyle.ROW_BG
	rsb.border_color = accent.lightened(0.12)
	rsb.set_border_width_all(0)
	rsb.border_width_left = 3
	rsb.set_corner_radius_all(4)
	rsb.content_margin_left = 5.0
	rsb.content_margin_right = 5.0
	rsb.content_margin_top = 2.0
	rsb.content_margin_bottom = 2.0
	row_panel.add_theme_stylebox_override("panel", rsb)

	var hbox := HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 6)
	row_panel.add_child(hbox)

	var tex: Texture2D = _get_hint_icon(terrain_type)
	var fallback_col: Color = meta.get("swatch", accent) as Color
	hbox.add_child(BattleHintCardStyle.make_icon_well(tex, fallback_col, icon_sz, accent))

	var name_lbl := BattleHintCardStyle.make_body_label(str(meta.get("name", "")), accent.lightened(0.25), 12, 14)
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	FontStyles.apply_title(name_lbl)
	name_lbl.add_theme_constant_override("outline_size", 1)
	hbox.add_child(name_lbl)

	var sum_txt: String = str(meta.get("summary", meta.get("compact", "")))
	var sum_lbl := BattleHintCardStyle.make_body_label(sum_txt, BattleHintCardStyle.BODY_COLOR, 12, 14)
	sum_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	sum_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sum_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sum_lbl.clip_text = true
	sum_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hbox.add_child(sum_lbl)
	return row_panel


static func _get_hint_icon(terrain_type: int) -> Texture2D:
	if terrain_type == TerrainRule.TerrainType.GRAVE:
		var grave_tex: Texture2D = TerrainTileVisuals.get_grave_texture(Vector2i.ZERO)
		if grave_tex != null:
			return grave_tex
	return TerrainTileVisuals.get_tile_texture(terrain_type)


static func _clean_brief(raw_brief: String) -> String:
	var lines: Array[String] = []
	for line_v: String in raw_brief.split("\n", false):
		var clean: String = line_v.strip_edges().trim_prefix("·").strip_edges()
		if clean != "":
			lines.append(clean)
	return "\n".join(lines)
