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
		if t == TerrainRule.TerrainType.ICE and FrozenLakeService.is_active(grid_manager):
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
	var pane_w: float = MOBILE_PANEL_WIDTH if PlatformProfile.is_mobile() else PANEL_WIDTH
	return TerrainHintCardHelper.build_card(terrain_type, meta, is_inspect, pane_w, func(card: PanelContainer) -> void: _dismiss_card(card))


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
