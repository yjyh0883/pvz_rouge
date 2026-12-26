extends VBoxContainer
class_name TerrainHintPanel

## 首次遭遇与长按特殊地形时在战斗画面左侧门廊区（x=6..154，不遮挡 5×9 草坪）展示说明卡片

const PANEL_POS := Vector2(72.0, 110.0)
const PANEL_WIDTH := 148.0
const MOBILE_PANEL_WIDTH := 208.0
const FIRST_HINT_AUTO_DISMISS_SEC := 4.5
const FIRST_HINT_STAGGER_SEC := 0.5
const DISPLAY_ORDER := [
	TerrainRule.TerrainType.POWER_TILE,
	TerrainRule.TerrainType.SUN_TILE,
	TerrainRule.TerrainType.LAVA_TILE,
	TerrainRule.TerrainType.ICE,
	TerrainRule.TerrainType.GRAVE,
	TerrainRule.TerrainType.WATER,
]

var _inspect_card: PanelContainer = null
var _inspect_holding: bool = false
var _inspect_release_timer: float = 0.0
var _inspect_fade_tween: Tween = null
var _pending_mobile_hints: Array[Dictionary] = []


func _init() -> void:
	name = "TerrainHintPanel"
	position = PANEL_POS
	var pane_w := MOBILE_PANEL_WIDTH if PlatformProfile.is_mobile() else PANEL_WIDTH
	size = Vector2(pane_w, 554.0)
	custom_minimum_size = Vector2(pane_w, 0.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 8)


func _process(delta: float) -> void:
	if _inspect_card == null or not is_instance_valid(_inspect_card):
		return
	if _inspect_holding or _inspect_release_timer <= 0.0:
		return
	var real_dt := delta / maxf(0.05, Engine.time_scale)
	_inspect_release_timer -= real_dt
	if _inspect_release_timer <= 0.0:
		hide_inspect_card()


func show_first_time_hints(grid_manager: GridManager) -> Array[String]:
	dismiss_all()
	var shown_ids: Array[String] = []
	if grid_manager == null:
		return shown_ids

	var present_types: Array[int] = []
	for cell_var in grid_manager.cells:
		var cell := cell_var as Cell
		if cell == null:
			continue
		if not (cell.terrain_type in present_types):
			present_types.append(cell.terrain_type)

	for t in DISPLAY_ORDER:
		if not (t in present_types):
			continue
		var meta := TerrainRule.get_terrain_meta(t)
		if meta.is_empty():
			continue
		var tid := str(meta.get("id", ""))
		if tid == "" or SaveService.has_seen_terrain(tid):
			continue
		if PlatformProfile.is_mobile():
			_pending_mobile_hints.append({"type": t, "meta": meta, "id": tid})
		else:
			SaveService.mark_terrain_seen(tid)
			_add_hint_card(t, meta, FIRST_HINT_AUTO_DISMISS_SEC + float(shown_ids.size()) * FIRST_HINT_STAGGER_SEC)
		shown_ids.append(tid)
	_show_next_mobile_hint()
	return shown_ids


func _show_next_mobile_hint() -> void:
	if not PlatformProfile.is_mobile() or has_inspect_card():
		return
	for child in get_children():
		if is_instance_valid(child) and not child.is_queued_for_deletion():
			if child is Control and not bool(child.get_meta("dismissing", false)): child.visible = true
			return
	if _pending_mobile_hints.is_empty():
		return
	var next: Dictionary = _pending_mobile_hints.pop_front()
	SaveService.mark_terrain_seen(str(next["id"]))
	_add_hint_card(int(next["type"]), next["meta"], FIRST_HINT_AUTO_DISMISS_SEC)


func show_inspect_card(terrain_type: int) -> bool:
	var meta := TerrainRule.get_terrain_meta(terrain_type)
	if meta.is_empty():
		return false
	if _inspect_fade_tween != null and _inspect_fade_tween.is_valid():
		_inspect_fade_tween.kill()
		_inspect_fade_tween = null
	if _inspect_card != null and is_instance_valid(_inspect_card):
		remove_child(_inspect_card)
		_inspect_card.queue_free()
		_inspect_card = null
	if PlatformProfile.is_mobile():
		for child in get_children():
			if child is Control: child.visible = false
	_inspect_holding = true
	_inspect_release_timer = 0.0
	_inspect_card = _build_card(terrain_type, meta, true)
	_inspect_card.modulate.a = 0.0
	add_child(_inspect_card)
	move_child(_inspect_card, 0)
	var tw := _inspect_card.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(_inspect_card, "modulate:a", 1.0, 0.14)
	return true


func release_inspect_card(auto_hide_delay: float = 2.8) -> void:
	_inspect_holding = false
	_inspect_release_timer = maxf(0.1, auto_hide_delay)


func hide_inspect_card() -> void:
	_inspect_holding = false
	_inspect_release_timer = 0.0
	if _inspect_card != null and is_instance_valid(_inspect_card) and not _inspect_card.is_queued_for_deletion():
		var target := _inspect_card
		_inspect_card = null
		_dismiss_card(target)


func has_inspect_card() -> bool:
	return _inspect_card != null and is_instance_valid(_inspect_card) and not _inspect_card.is_queued_for_deletion()


func get_active_card_count() -> int:
	var count := 0
	for child in get_children():
		if is_instance_valid(child) and not child.is_queued_for_deletion():
			count += 1
	return count


func dismiss_all() -> void:
	_pending_mobile_hints.clear()
	_inspect_card = null
	_inspect_holding = false
	_inspect_release_timer = 0.0
	for child in get_children():
		remove_child(child)
		child.queue_free()


func _add_hint_card(terrain_type: int, meta: Dictionary, auto_dismiss_sec: float = FIRST_HINT_AUTO_DISMISS_SEC) -> void:
	var card := _build_card(terrain_type, meta, false)
	card.modulate.a = 0.0
	add_child(card)
	var tw := card.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(card, "modulate:a", 1.0, 0.24)
	tw.tween_interval(maxf(0.1, auto_dismiss_sec))
	tw.tween_callback(func() -> void:
		if is_instance_valid(self) and is_instance_valid(card):
			_dismiss_card(card)
	)
	card.set_meta("auto_tw", tw)


func _build_card(terrain_type: int, meta: Dictionary, is_inspect: bool) -> PanelContainer:
	var accent: Color = meta.get("accent", Color(0.85, 0.72, 0.36)) as Color
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(MOBILE_PANEL_WIDTH if PlatformProfile.is_mobile() else PANEL_WIDTH, 0.0)
	card.size_flags_horizontal = Control.SIZE_FILL
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE if is_inspect else Control.MOUSE_FILTER_STOP
	var sb := VisualAssets.make_wood_panel_style(Color(0.13, 0.10, 0.07, 0.95), accent)
	sb.set_border_width_all(2)
	sb.content_margin_left = 9.0
	sb.content_margin_right = 9.0
	sb.content_margin_top = 7.0
	sb.content_margin_bottom = 8.0
	card.add_theme_stylebox_override("panel", sb)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	card.add_child(vbox)

	var top_tag := Label.new()
	top_tag.text = "地形速览" if is_inspect else "首次发现地形"
	top_tag.add_theme_font_size_override("font_size", FontStyles.sz(11, 18, 20))
	top_tag.add_theme_color_override("font_color", Color(0.76, 0.94, 1.0) if is_inspect else Color(1.0, 0.88, 0.44))
	top_tag.add_theme_color_override("font_outline_color", Color(0.04, 0.04, 0.04))
	top_tag.add_theme_constant_override("outline_size", 1)
	vbox.add_child(top_tag)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	vbox.add_child(header)

	var brick_tex := TerrainTileVisuals.get_tile_texture(terrain_type)
	if brick_tex != null:
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(38.0, 40.0) if PlatformProfile.is_mobile() else Vector2(26.0, 30.0)
		icon.texture = brick_tex
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		header.add_child(icon)
	else:
		var swatch := Panel.new()
		swatch.custom_minimum_size = Vector2(28.0, 28.0) if PlatformProfile.is_mobile() else Vector2(18.0, 18.0)
		var sw_sb := StyleBoxFlat.new()
		sw_sb.bg_color = meta.get("swatch", accent) as Color
		sw_sb.border_color = accent
		sw_sb.set_border_width_all(1); sw_sb.set_corner_radius_all(3)
		swatch.add_theme_stylebox_override("panel", sw_sb)
		header.add_child(swatch)

	var title_box := VBoxContainer.new()
	title_box.add_theme_constant_override("separation", 0)
	header.add_child(title_box)

	var title_lbl := Label.new()
	title_lbl.text = str(meta.get("name", ""))
	title_lbl.add_theme_font_size_override("font_size", FontStyles.sz(14, 20, 24))
	title_lbl.add_theme_color_override("font_color", accent)
	title_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.04, 0.04))
	title_lbl.add_theme_constant_override("outline_size", 2)
	title_box.add_child(title_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = str(meta.get("tag", ""))
	sub_lbl.add_theme_font_size_override("font_size", FontStyles.sz(11, 17, 20))
	sub_lbl.add_theme_color_override("font_color", FontStyles.INK_DARK_SECONDARY)
	sub_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.04, 0.04))
	sub_lbl.add_theme_constant_override("outline_size", 1)
	title_box.add_child(sub_lbl)

	var desc_lbl := Label.new()
	desc_lbl.text = str(meta.get("brief", meta.get("desc", "")))
	desc_lbl.custom_minimum_size = Vector2(186.0 if PlatformProfile.is_mobile() else 126.0, 0.0)
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.add_theme_font_size_override("font_size", FontStyles.sz(12, 19, 22))
	desc_lbl.add_theme_color_override("font_color", FontStyles.INK_DARK_PRIMARY)
	desc_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.04, 0.04))
	desc_lbl.add_theme_constant_override("outline_size", 1)
	FontStyles.apply_body(desc_lbl)
	vbox.add_child(desc_lbl)

	if not is_inspect:
		var ok_btn := Button.new()
		ok_btn.text = "×"
		ok_btn.custom_minimum_size = Vector2(186.0, 36.0) if PlatformProfile.is_mobile() else Vector2(126.0, 24.0)
		ok_btn.add_theme_font_size_override("font_size", FontStyles.sz(12, 19, 22))
		_style_dismiss_button(ok_btn, accent)
		ok_btn.pressed.connect(func() -> void: _dismiss_card(card))
		vbox.add_child(ok_btn)
	return card


func _style_dismiss_button(btn: Button, accent: Color) -> void:
	var n_sb := StyleBoxFlat.new()
	n_sb.bg_color = Color(0.26, 0.20, 0.12, 0.95)
	n_sb.border_color = Color(accent.r, accent.g, accent.b, 0.75)
	n_sb.set_border_width_all(1); n_sb.set_corner_radius_all(5)
	var h_sb := n_sb.duplicate() as StyleBoxFlat
	h_sb.bg_color = Color(0.36, 0.28, 0.16, 0.98)
	btn.add_theme_stylebox_override("normal", n_sb)
	btn.add_theme_stylebox_override("hover", h_sb)
	btn.add_theme_stylebox_override("pressed", n_sb)
	btn.add_theme_stylebox_override("focus", h_sb)
	btn.add_theme_color_override("font_color", Color(1.0, 0.96, 0.78))


func _dismiss_card(card: PanelContainer) -> void:
	if not is_instance_valid(card) or card.is_queued_for_deletion() or bool(card.get_meta("dismissing", false)):
		return
	card.set_meta("dismissing", true)
	var auto_tw: Variant = card.get_meta("auto_tw", null)
	if auto_tw is Tween and (auto_tw as Tween).is_valid():
		(auto_tw as Tween).kill()
	var tw := card.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(card, "modulate:a", 0.0, 0.18)
	tw.tween_callback(func() -> void:
		if is_instance_valid(card):
			if card.get_parent() == self: remove_child(card)
			card.queue_free()
		_show_next_mobile_hint()
	)
