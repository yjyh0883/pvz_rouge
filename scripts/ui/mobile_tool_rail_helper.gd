extends RefCounted
class_name MobileToolRailHelper

## 移动端右侧常驻单列工具栏（<=5 格）布局、背景轻暗角、取消角标与包围盒查询（零 Autoload 静态引用）

const VIGNETTE_NAME := "MobileToolRailVignette"


static func _make_vignette_tex() -> GradientTexture2D:
	var grad := Gradient.new()
	grad.set_color(0, Color(0.04, 0.02, 0.01, 0.0))
	grad.set_color(1, Color(0.04, 0.02, 0.01, 0.28))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.width = 64
	gt.height = 16
	gt.fill_from = Vector2(0.0, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	return gt


static func sync_rail(hud: HUD) -> void:
	if hud == null or not PlatformProfile.is_mobile() or not hud.has_meta("_mobile_tool_layout_ready") or hud.shovel_button == null:
		return
	var vp := hud.get_viewport()
	var vsz := vp.get_visible_rect().size if vp != null else Vector2(1280.0, 720.0)
	var vw := maxf(1280.0, vsz.x)
	var vh := maxf(720.0, vsz.y)
	var sm := PlatformProfile.get_safe_margins_viewport(vp)
	var st := float(sm["top"])
	var shovel := hud.shovel_button
	var px := shovel.offset_right - shovel.offset_left
	var gap := 6.0 if px > 68.0 else 8.0
	var col1_x := shovel.offset_left
	var bot_y := shovel.offset_bottom
	var cur_y := bot_y - px

	if hud.top_tools_bar != null:
		hud.top_tools_bar.vertical = true
		hud.top_tools_bar.add_theme_constant_override("separation", int(gap))
		var top_cnt := ToolTrayStyleHelper._tool_count(hud.top_tools_bar)
		var top_h := float(top_cnt) * px + float(maxi(0, top_cnt - 1)) * gap
		hud.top_tools_bar.offset_left = col1_x
		hud.top_tools_bar.offset_right = col1_x + px
		hud.top_tools_bar.offset_top = cur_y - gap - top_h
		hud.top_tools_bar.offset_bottom = cur_y - gap
		cur_y = hud.top_tools_bar.offset_top

	if hud.tactical_bar != null:
		hud.tactical_bar.vertical = true
		hud.tactical_bar.add_theme_constant_override("separation", int(gap))
		var tac_cnt := ToolTrayStyleHelper._tool_count(hud.tactical_bar)
		if tac_cnt > 0:
			var tac_h := float(tac_cnt) * px + float(maxi(0, tac_cnt - 1)) * gap
			hud.tactical_bar.position = Vector2(col1_x, cur_y - gap - tac_h)
			hud.tactical_bar.size = Vector2(px, tac_h)
			cur_y = hud.tactical_bar.position.y

	cur_y = _layout_zen_slot(hud, col1_x, cur_y, px, gap, st)

	var left_dock := hud.get_node_or_null("MobileToolDockLeft") as Control
	if left_dock != null: left_dock.visible = false
	ToolTrayStyleHelper._sync_dock_bg(hud, "MobileToolDockRight", Rect2(col1_x - 4.0, cur_y - 4.0, px + 8.0, bot_y - cur_y + 8.0), true)
	_sync_vignette(hud, Rect2(col1_x - 28.0, maxf(0.0, cur_y - 24.0), vw - (col1_x - 28.0), vh - maxf(0.0, cur_y - 24.0)))
	sync_all_cancel_badges(hud)


static func _layout_zen_slot(hud: HUD, col1_x: float, cur_y: float, px: float, gap: float, st: float) -> float:
	var owned_zen := MobileZenPouchHelper.get_owned_zen_keys(hud)
	var zcnt := owned_zen.size()
	var pouch_btn := hud.get_node_or_null(MobileZenPouchHelper.POUCH_BTN_NAME) as Button
	var popup_bg := hud.get_node_or_null(MobileZenPouchHelper.POPUP_BG_NAME) as Panel
	var dismiss := hud.get_node_or_null(MobileZenPouchHelper.DISMISS_NAME) as Control
	var zctrl := hud.zen_bar.zen_ctrl if hud.zen_bar != null else null
	var active_zen := str(zctrl.get("active_tool")) if (zctrl != null and is_instance_valid(zctrl)) else ""

	if zcnt <= 1:
		MobileZenPouchHelper.restore_zen_buttons_to_bar(hud)
		hud.set_meta("_zen_pouch_open", false)
		if pouch_btn != null: pouch_btn.visible = false
		if popup_bg != null: popup_bg.visible = false
		if dismiss != null: dismiss.visible = false
		if hud.zen_bar != null:
			hud.zen_bar.visible = (zcnt == 1)
			if zcnt == 1:
				hud.zen_bar.position = Vector2(col1_x, cur_y - gap - px)
				hud.zen_bar.size = Vector2(px, px)
				return hud.zen_bar.position.y
		return cur_y

	if hud.zen_bar != null: hud.zen_bar.visible = false
	pouch_btn = MobileZenPouchHelper.ensure_pouch_btn(hud)
	pouch_btn.position = Vector2(col1_x, cur_y - gap - px)
	pouch_btn.size = Vector2(px, px)
	pouch_btn.visible = true
	if active_zen != "":
		hud.set_meta("_zen_pouch_open", false)
	popup_bg = MobileZenPouchHelper.ensure_popup_bg(hud)
	dismiss = MobileZenPouchHelper.ensure_dismiss_catcher(hud)
	if MobileZenPouchHelper.is_pouch_open(hud):
		_layout_zen_popup(hud, popup_bg, dismiss, pouch_btn, owned_zen, col1_x, px, gap, st)
	else:
		MobileZenPouchHelper.restore_zen_buttons_to_bar(hud)
		popup_bg.visible = false
		dismiss.visible = false
	MobileZenPouchHelper.sync_pouch_runtime(hud)
	return pouch_btn.position.y


static func _layout_zen_popup(hud: HUD, popup_bg: Panel, dismiss: Control, pouch_btn: Button, owned_zen: Array[String], col1_x: float, px: float, gap: float, st: float) -> void:
	var grid := popup_bg.get_node("ZenGrid") as GridContainer
	grid.add_theme_constant_override("h_separation", int(gap))
	grid.add_theme_constant_override("v_separation", int(gap))
	var slots_d: Dictionary = hud.zen_bar._slots
	for k: String in MobileZenPouchHelper.ZEN_ORDER:
		if not slots_d.has(k): continue
		var btn := (slots_d[k] as Dictionary)["btn"] as Button
		if k in owned_zen:
			if btn.get_parent() != grid: btn.reparent(grid, false)
			btn.visible = true
		else:
			if btn.get_parent() != hud.zen_bar: btn.reparent(hud.zen_bar, false)
			btn.visible = false
	var rows := 1 if owned_zen.size() <= 2 else 2
	var pad := 6.0
	var gw := px * 2.0 + gap
	var gh := px * float(rows) + gap * float(rows - 1)
	var pop_x := col1_x - (px + gap) - pad
	var pop_y := maxf(st + 64.0, (pouch_btn.position.y + px + pad) - (gh + pad * 2.0))
	popup_bg.position = Vector2(pop_x, pop_y)
	popup_bg.size = Vector2(gw + pad * 2.0, gh + pad * 2.0)
	grid.position = Vector2(pad, pad)
	grid.size = Vector2(gw, gh)
	hud.move_child(dismiss, hud.get_child_count() - 1)
	hud.move_child(popup_bg, hud.get_child_count() - 1)
	dismiss.visible = true
	popup_bg.visible = true


static func _sync_vignette(hud: HUD, rect: Rect2) -> void:
	var vig := hud.get_node_or_null(VIGNETTE_NAME) as TextureRect
	if vig == null:
		vig = TextureRect.new()
		vig.name = VIGNETTE_NAME
		vig.texture = _make_vignette_tex()
		vig.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		vig.stretch_mode = TextureRect.STRETCH_SCALE
		vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vig.z_index = -1
		hud.add_child(vig)
	if hud.shovel_button != null and vig.get_index() > hud.shovel_button.get_index():
		hud.move_child(vig, hud.shovel_button.get_index())
	vig.position = rect.position
	vig.size = rect.size
	vig.visible = true


static func sync_all_cancel_badges(hud: HUD) -> void:
	if hud == null or not is_instance_valid(hud):
		return
	var mob := PlatformProfile.is_mobile()
	if hud.shovel_button != null:
		MobileToolBadgeHelper.set_cancel_badge(hud.shovel_button, mob and hud.shovel_border != null and hud.shovel_border.visible)
	var tac := hud.game_manager.tactical_controller if (hud.game_manager != null and is_instance_valid(hud.game_manager)) else null
	if hud.tactical_bar != null:
		var tslots: Dictionary = hud.tactical_bar._slots
		if tslots.has("glove"):
			MobileToolBadgeHelper.set_cancel_badge((tslots["glove"] as Dictionary)["btn"] as Control, mob and tac != null and bool(tac.get("glove_mode")))
		if tslots.has("focus"):
			MobileToolBadgeHelper.set_cancel_badge((tslots["focus"] as Dictionary)["btn"] as Control, mob and tac != null and (bool(tac.get("focus_mode")) or bool(tac.get("focus_active"))))
	var zctrl := hud.zen_bar.zen_ctrl if hud.zen_bar != null else null
	var act_z := str(zctrl.get("active_tool")) if (zctrl != null and is_instance_valid(zctrl)) else ""
	if hud.zen_bar != null:
		var zslots: Dictionary = hud.zen_bar._slots
		for k in zslots:
			MobileToolBadgeHelper.set_cancel_badge((zslots[k] as Dictionary)["btn"] as Control, mob and act_z == str(k) and hud.zen_bar.visible)
	var pouch := hud.get_node_or_null(MobileZenPouchHelper.POUCH_BTN_NAME) as Control
	if pouch != null and pouch.visible:
		MobileToolBadgeHelper.set_cancel_badge(pouch, mob and act_z != "")
	for i in range(hud.plant_cards.size()):
		var c := hud.plant_cards[i]
		if c != null and is_instance_valid(c):
			MobileToolBadgeHelper.set_cancel_badge(c, mob and i == hud.selected_slot)


static func get_occupied_rect(hud: Node) -> Rect2:
	if hud == null or not is_instance_valid(hud):
		return Rect2()
	var rect := Rect2()
	var first := true
	var cands: Array[Control] = []
	for prop: String in ["shovel_button", "top_tools_bar", "tactical_bar", "zen_bar"]:
		var n := hud.get(prop) as Control
		if n != null: cands.append(n)
	for nm: String in [MobileZenPouchHelper.POUCH_BTN_NAME, MobileZenPouchHelper.POPUP_BG_NAME]:
		var n2 := hud.get_node_or_null(nm) as Control
		if n2 != null: cands.append(n2)
	for c: Control in cands:
		if not is_instance_valid(c) or not c.visible or c.size.x < 1.0 or c.size.y < 1.0:
			continue
		var r := c.get_global_rect()
		rect = r if first else rect.merge(r)
		first = false
	return rect


static func hide_mobile_rail(hud: HUD) -> void:
	if hud == null or not is_instance_valid(hud):
		return
	hud.remove_meta("_mobile_tool_layout_ready")
	hud.set_meta("_zen_pouch_open", false)
	MobileZenPouchHelper.restore_zen_buttons_to_bar(hud)
	for nm: String in ["MobileToolDockRight", "MobileToolDockLeft", VIGNETTE_NAME, MobileZenPouchHelper.POUCH_BTN_NAME, MobileZenPouchHelper.POPUP_BG_NAME, MobileZenPouchHelper.DISMISS_NAME]:
		var n := hud.get_node_or_null(nm) as CanvasItem
		if n != null: n.visible = false
	sync_all_cancel_badges(hud)
