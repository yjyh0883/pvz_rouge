extends VBoxContainer
class_name TerrainHintPanel

## Unified top-right terrain hint panel (single card or compact multi-terrain digest card).

const PANEL_POS := Vector2(1008.0, 104.0)
const PANEL_WIDTH := 264.0
const MOBILE_PANEL_WIDTH := 248.0
const FIRST_HINT_AUTO_DISMISS_SEC := 4.5
const FIRST_HINT_STAGGER_SEC := 0.5
const DIGEST_BASE_DISMISS_SEC := 5.5
const DIGEST_PER_EXTRA_SEC := 0.8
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
	var pane_w: float = _current_width()
	size = Vector2(pane_w, 520.0)
	custom_minimum_size = Vector2(pane_w, 0.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 8)


func _current_width() -> float:
	return MOBILE_PANEL_WIDTH if PlatformProfile.is_mobile() else PANEL_WIDTH


func _process(delta: float) -> void:
	if _inspect_card == null or not is_instance_valid(_inspect_card):
		return
	if _inspect_holding or _inspect_release_timer <= 0.0:
		return
	var real_dt: float = delta / maxf(0.05, Engine.time_scale)
	_inspect_release_timer -= real_dt
	if _inspect_release_timer <= 0.0:
		hide_inspect_card()


func show_first_time_hints(grid_manager: GridManager) -> Array[String]:
	dismiss_all()
	var shown_ids: Array[String] = []
	if grid_manager == null:
		return shown_ids

	var present_types: Array[int] = []
	for cell_var: Variant in grid_manager.cells:
		var cell: Cell = cell_var as Cell
		if cell == null:
			continue
		if not (cell.terrain_type in present_types):
			present_types.append(cell.terrain_type)

	var unseen: Array[Dictionary] = []
	for t: int in DISPLAY_ORDER:
		if not (t in present_types):
			continue
		if t == TerrainRule.TerrainType.ICE and FrozenLakeService.is_active(grid_manager):
			continue
		var meta: Dictionary = TerrainRule.get_terrain_meta(t)
		if meta.is_empty():
			continue
		var tid: String = str(meta.get("id", ""))
		if tid == "" or SaveService.has_seen_terrain(tid):
			continue
		SaveService.mark_terrain_seen(tid)
		unseen.append({"type": t, "meta": meta, "id": tid})
		shown_ids.append(tid)

	if unseen.size() == 1:
		_add_hint_card(int(unseen[0]["type"]), unseen[0]["meta"] as Dictionary, FIRST_HINT_AUTO_DISMISS_SEC)
	elif unseen.size() >= 2:
		var dur: float = DIGEST_BASE_DISMISS_SEC + minf(2.4, float(unseen.size() - 2) * DIGEST_PER_EXTRA_SEC)
		_add_digest_card(unseen, dur)
	return shown_ids


func _show_next_mobile_hint() -> void:
	_reveal_next_auto_card()


func _reveal_next_auto_card() -> void:
	if has_inspect_card():
		return
	for child: Node in get_children():
		if is_instance_valid(child) and not child.is_queued_for_deletion():
			if child is Control and not bool(child.get_meta("dismissing", false)):
				(child as Control).visible = true
				BattleHintLaneHelper.sync(get_parent())
				return
	if _pending_mobile_hints.is_empty():
		BattleHintLaneHelper.sync(get_parent())
		return
	var next: Dictionary = _pending_mobile_hints.pop_front() as Dictionary
	SaveService.mark_terrain_seen(str(next["id"]))
	_add_hint_card(int(next["type"]), next["meta"] as Dictionary, FIRST_HINT_AUTO_DISMISS_SEC)


func show_inspect_card(terrain_type: int) -> bool:
	var meta: Dictionary = TerrainRule.get_terrain_meta(terrain_type)
	if meta.is_empty():
		return false
	LawnPotionUiHelper.dismiss_potion_note(get_parent())
	CellInspectController.dismiss_plant_card_in_hud(get_parent())
	if _inspect_fade_tween != null and _inspect_fade_tween.is_valid():
		_inspect_fade_tween.kill()
		_inspect_fade_tween = null
	if _inspect_card != null and is_instance_valid(_inspect_card):
		remove_child(_inspect_card)
		_inspect_card.queue_free()
		_inspect_card = null
	for child: Node in get_children():
		if child is Control:
			(child as Control).visible = false
	_inspect_holding = true
	_inspect_release_timer = 0.0
	_inspect_card = _build_card(terrain_type, meta, true)
	_inspect_card.modulate.a = 0.0
	add_child(_inspect_card)
	move_child(_inspect_card, 0)
	var tw: Tween = _inspect_card.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(_inspect_card, "modulate:a", 1.0, 0.14)
	_inspect_fade_tween = tw
	BattleHintLaneHelper.sync(get_parent())
	return true


func release_inspect_card(auto_hide_delay: float = 2.8) -> void:
	_inspect_holding = false
	_inspect_release_timer = maxf(0.1, auto_hide_delay)


func hide_inspect_card() -> void:
	_inspect_holding = false
	_inspect_release_timer = 0.0
	if _inspect_card != null and is_instance_valid(_inspect_card) and not _inspect_card.is_queued_for_deletion():
		var target: PanelContainer = _inspect_card
		_inspect_card = null
		_dismiss_card(target)
	BattleHintLaneHelper.sync(get_parent())


func has_inspect_card() -> bool:
	return _inspect_card != null and is_instance_valid(_inspect_card) and not _inspect_card.is_queued_for_deletion()


func get_active_card_count() -> int:
	var count: int = 0
	for child: Node in get_children():
		if is_instance_valid(child) and not child.is_queued_for_deletion():
			count += 1
	return count


func get_waiting_auto_count() -> int:
	var count: int = _pending_mobile_hints.size()
	var occluded: bool = (not visible) or has_inspect_card()
	if occluded:
		for child: Node in get_children():
			if not is_instance_valid(child) or child.is_queued_for_deletion():
				continue
			if child == _inspect_card or bool(child.get_meta("dismissing", false)):
				continue
			count += 1
	return count


func dismiss_all() -> void:
	_pending_mobile_hints.clear()
	_inspect_card = null
	_inspect_holding = false
	_inspect_release_timer = 0.0
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	BattleHintLaneHelper.sync(get_parent())


func _add_hint_card(terrain_type: int, meta: Dictionary, auto_dismiss_sec: float = FIRST_HINT_AUTO_DISMISS_SEC) -> void:
	var card: PanelContainer = _build_card(terrain_type, meta, false)
	_mount_timed_card(card, auto_dismiss_sec)


func _add_digest_card(entries: Array[Dictionary], auto_dismiss_sec: float) -> void:
	var card: PanelContainer = TerrainHintCardHelper.build_digest_card(
		entries,
		_current_width(),
		func(c: PanelContainer) -> void: _dismiss_card(c)
	)
	_mount_timed_card(card, auto_dismiss_sec)


func _mount_timed_card(card: PanelContainer, auto_dismiss_sec: float) -> void:
	card.modulate.a = 0.0
	add_child(card)
	var dur: float = maxf(0.1, auto_dismiss_sec)
	var tw: Tween = card.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(card, "modulate:a", 1.0, 0.20)
	var bar: ColorRect = card.find_child("AutoDismissBar", true, false) as ColorRect
	if bar != null:
		bar.pivot_offset = Vector2.ZERO
		bar.scale = Vector2.ONE
		tw.tween_property(bar, "scale:x", 0.0, dur)
	else:
		tw.tween_interval(dur)
	tw.tween_callback(func() -> void:
		if is_instance_valid(self) and is_instance_valid(card):
			_dismiss_card(card)
	)
	card.set_meta("auto_tw", tw)
	BattleHintLaneHelper.sync(get_parent())


func _build_card(terrain_type: int, meta: Dictionary, is_inspect: bool) -> PanelContainer:
	return TerrainHintCardHelper.build_card(
		terrain_type,
		meta,
		is_inspect,
		_current_width(),
		func(card: PanelContainer) -> void: _dismiss_card(card)
	)


func _dismiss_card(card: PanelContainer) -> void:
	if not is_instance_valid(card) or card.is_queued_for_deletion() or bool(card.get_meta("dismissing", false)):
		return
	card.set_meta("dismissing", true)
	var auto_tw: Variant = card.get_meta("auto_tw") if card.has_meta("auto_tw") else null
	if auto_tw is Tween and (auto_tw as Tween).is_valid():
		(auto_tw as Tween).kill()
	var tw: Tween = card.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(card, "modulate:a", 0.0, 0.18)
	tw.tween_callback(func() -> void:
		if is_instance_valid(card):
			if card.get_parent() == self:
				remove_child(card)
			card.queue_free()
		_reveal_next_auto_card()
	)
