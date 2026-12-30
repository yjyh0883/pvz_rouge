extends RefCounted
class_name BattleHintLaneHelper

## Unified top-right reading lane for desktop and mobile battle hints (zero Autoload static refs).
## Priority: Manual Inspect (PotionLabNote or TerrainHintPanel inspect) > LeftHintToast > Auto TerrainHintPanel.

const DESKTOP_LANE_WIDTH := 264.0
const MOBILE_LANE_WIDTH := 248.0
const DESKTOP_TOP_Y := 104.0
const MOBILE_TOP_Y := 76.0
const MOBILE_TOP_Y_BELOW_PILL := 188.0
const RIGHT_MARGIN := 8.0
const VERTICAL_BOSS_BAR_CLEARANCE := 44.0


static func _has_right_vertical_boss_bar(hud: Node, vw: float) -> bool:
	if hud == null or not is_instance_valid(hud) or not hud.is_inside_tree():
		return false
	var tree: SceneTree = hud.get_tree()
	if tree == null:
		return false
	for bv: Variant in tree.get_nodes_in_group("boss_hp_bars"):
		var bar: Node = bv as Node
		if bar == null or not is_instance_valid(bar) or bar.is_queued_for_deletion():
			continue
		if not bool(bar.get("_vertical")):
			continue
		var panel: Control = bar.get("_panel") as Control
		if panel != null and is_instance_valid(panel) and panel.visible and panel.offset_left > vw * 0.5:
			return true
	return false


static func get_lane_rect(hud: Node) -> Rect2:
	var mobile: bool = PlatformProfile.is_mobile()
	var lane_w: float = MOBILE_LANE_WIDTH if mobile else DESKTOP_LANE_WIDTH
	var vp: Viewport = hud.get_viewport() if (hud != null and is_instance_valid(hud)) else null
	var vsz: Vector2 = vp.get_visible_rect().size if vp != null else Vector2(1280.0, 720.0)
	var vw: float = maxf(1280.0, vsz.x)
	var sm: Dictionary = PlatformProfile.get_safe_margins_viewport(vp) if vp != null else {"right": 0.0, "top": 0.0}
	var sr: float = float(sm.get("right", 0.0))
	var st: float = float(sm.get("top", 0.0))
	var mini_pill: Control = hud.get("_minimalist_pill") as Control if hud != null else null
	var mini_vis: bool = mini_pill != null and is_instance_valid(mini_pill) and mini_pill.visible
	var right_clear: float = RIGHT_MARGIN + (VERTICAL_BOSS_BAR_CLEARANCE if (not mobile and _has_right_vertical_boss_bar(hud, vw)) else 0.0)
	var lane_y: float = st + (MOBILE_TOP_Y_BELOW_PILL if (mobile and mini_vis) else (MOBILE_TOP_Y if mobile else DESKTOP_TOP_Y))
	var lane_x: float = vw - sr - right_clear - lane_w
	if mobile and hud != null and is_instance_valid(hud):
		var tool_r: Rect2 = MobileToolRailHelper.get_occupied_rect(hud)
		if tool_r.has_area():
			var cand_h: float = 150.0
			var cand_rect := Rect2(lane_x, lane_y, lane_w, cand_h)
			if cand_rect.intersects(tool_r.grow(6.0)):
				var dock := hud.get_node_or_null("MobileSeedDock") as Control
				var min_x: float = (dock.get_global_rect().end.x + 10.0) if (dock != null and dock.visible) else 12.0
				lane_x = maxf(min_x, tool_r.position.x - 10.0 - lane_w)
	return Rect2(lane_x, lane_y, lane_w, 520.0)


static func _compute_layout_sig(hud: Node) -> String:
	var r: Rect2 = get_lane_rect(hud)
	var tr: Rect2 = MobileToolRailHelper.get_occupied_rect(hud) if PlatformProfile.is_mobile() else Rect2()
	return "%.0f|%.0f|%.0f|%d|%.0f|%.0f|%.0f" % [r.position.x, r.position.y, r.size.x, 1 if PlatformProfile.is_mobile() else 0, tr.position.x, tr.position.y, tr.size.x]


static func layout(hud: Node) -> void:
	if hud == null or not is_instance_valid(hud):
		return
	var r: Rect2 = get_lane_rect(hud)
	var terrain: Control = hud.get_node_or_null("TerrainHintPanel") as Control
	if terrain != null and is_instance_valid(terrain):
		terrain.custom_minimum_size.x = r.size.x
		terrain.size.x = r.size.x
		terrain.position = r.position
	var toast: Control = hud.get_node_or_null("LeftHintToast") as Control
	if toast != null and is_instance_valid(toast):
		toast.custom_minimum_size.x = r.size.x
		toast.size.x = r.size.x
		toast.position = r.position
	var potion: Control = hud.get_node_or_null(LawnPotionUiHelper.NOTE_NAME) as Control
	if potion != null and is_instance_valid(potion) and not potion.is_queued_for_deletion():
		potion.custom_minimum_size.x = r.size.x
		potion.size.x = r.size.x
		potion.position = r.position
	hud.set_meta("_hint_lane_sig", "%.0f|%.0f|%.0f|%d" % [r.position.x, r.position.y, r.size.x, 1 if PlatformProfile.is_mobile() else 0])


static func sync(hud: Node) -> void:
	if hud == null or not is_instance_valid(hud):
		return
	var sig: String = _compute_layout_sig(hud)
	if str(hud.get_meta("_hint_lane_sig", "")) != sig:
		layout(hud)
	var terrain: Control = hud.get_node_or_null("TerrainHintPanel") as Control
	var toast: Control = hud.get_node_or_null("LeftHintToast") as Control
	var potion: Control = hud.get_node_or_null(LawnPotionUiHelper.NOTE_NAME) as Control
	var potion_open: bool = potion != null and is_instance_valid(potion) and not potion.is_queued_for_deletion() and potion.visible
	var inspect: bool = terrain != null and is_instance_valid(terrain) and terrain.has_method("has_inspect_card") and bool(terrain.call("has_inspect_card"))
	var encounter: bool = toast != null and is_instance_valid(toast) and toast.has_method("is_showing_hint") and bool(toast.call("is_showing_hint"))

	var allow_terrain: bool = (not potion_open) and (inspect or not encounter)
	var allow_toast: bool = (not potion_open) and (not inspect)
	if terrain != null and is_instance_valid(terrain):
		_sync_panel(terrain, allow_terrain)
	if toast != null and is_instance_valid(toast):
		_sync_panel(toast, allow_toast)

	var waiting: int = 0
	if toast != null and is_instance_valid(toast) and toast.has_method("get_queued_count"):
		waiting += int(toast.call("get_queued_count"))
		if encounter and not allow_toast:
			waiting += 1
	if terrain != null and is_instance_valid(terrain) and terrain.has_method("get_waiting_auto_count"):
		waiting += int(terrain.call("get_waiting_auto_count"))

	var visible_card: Control = null
	if potion_open:
		visible_card = potion
	elif allow_terrain and terrain != null:
		visible_card = _find_visible_child_card(terrain)
	elif allow_toast and encounter and toast != null:
		visible_card = toast.get("_active_card") as Control
	_update_queue_badge(visible_card, waiting)
	InspectGuideHelper.sync_with_lane(hud, visible_card != null)


static func has_visible_card(hud: Node) -> bool:
	if hud == null or not is_instance_valid(hud):
		return false
	var potion: Control = hud.get_node_or_null(LawnPotionUiHelper.NOTE_NAME) as Control
	if potion != null and is_instance_valid(potion) and not potion.is_queued_for_deletion() and potion.visible:
		return true
	var terrain: Control = hud.get_node_or_null("TerrainHintPanel") as Control
	if terrain != null and is_instance_valid(terrain) and terrain.visible and _find_visible_child_card(terrain) != null:
		return true
	var toast: Control = hud.get_node_or_null("LeftHintToast") as Control
	return toast != null and is_instance_valid(toast) and toast.visible and toast.has_method("is_showing_hint") and bool(toast.call("is_showing_hint"))


static func _find_visible_child_card(panel: Control) -> Control:
	if panel == null or not is_instance_valid(panel):
		return null
	for child: Node in panel.get_children():
		if not (child is Control) or child.is_queued_for_deletion() or bool(child.get_meta("dismissing", false)):
			continue
		if (child as Control).visible:
			return child as Control
	return null


static func _update_queue_badge(card: Control, waiting: int) -> void:
	if card == null or not is_instance_valid(card):
		return
	var badge: Label = card.find_child("QueueBadge", true, false) as Label
	if badge == null:
		return
	if waiting > 0:
		badge.text = "+%d" % waiting
		badge.visible = true
	else:
		badge.visible = false


static func _sync_panel(panel: Control, allow: bool) -> void:
	panel.visible = allow
	for child: Node in panel.get_children():
		if not (child is Control) or child.is_queued_for_deletion() or bool(child.get_meta("dismissing", false)):
			continue
		if not child.has_meta("auto_tw"):
			continue
		var tw: Tween = child.get_meta("auto_tw") as Tween
		if tw == null or not tw.is_valid():
			continue
		var paused: bool = bool(child.get_meta("_hint_lane_paused", false))
		var suspend: bool = (not allow) or (not (child as Control).visible)
		if suspend and not paused:
			tw.pause()
			child.set_meta("_hint_lane_paused", true)
		elif not suspend and paused:
			tw.play()
			child.remove_meta("_hint_lane_paused")
