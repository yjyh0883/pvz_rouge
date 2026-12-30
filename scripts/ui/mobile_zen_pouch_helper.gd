extends RefCounted
class_name MobileZenPouchHelper

## 移动端园艺袋（2x1 / 2x2 展开）、栽培篮次数角标、双相「冰/焰」角标与通用红 × 取消角标（零 Autoload 静态引用）

const POUCH_BTN_NAME := "MobileZenPouchBtn"
const POPUP_BG_NAME := "MobileZenPopupBg"
const DISMISS_NAME := "MobileZenDismissCatcher"
const ZEN_ORDER: Array[String] = ["water", "fertilizer", "spray", "planter"]


static func is_pouch_open(hud: Node) -> bool:
	return hud != null and is_instance_valid(hud) and bool(hud.get_meta("_zen_pouch_open", false))


static func close_pouch_if_open(hud: Node) -> bool:
	if not is_pouch_open(hud):
		return false
	hud.set_meta("_zen_pouch_open", false)
	MobileToolRailHelper.sync_rail(hud as HUD)
	return true


static func get_owned_zen_keys(hud: Node) -> Array[String]:
	var out: Array[String] = []
	if hud == null or not is_instance_valid(hud):
		return out
	var zbar := hud.get("zen_bar") as Node
	if zbar == null or not is_instance_valid(zbar):
		return out
	var zctrl := zbar.get("zen_ctrl") as Node
	var slots_v: Variant = zbar.get("_slots")
	if not (slots_v is Dictionary):
		return out
	var slots := slots_v as Dictionary
	for k: String in ZEN_ORDER:
		if slots.has(k) and zctrl != null and is_instance_valid(zctrl) and bool(zctrl.call("has_tool", k)):
			out.append(k)
	return out


static func restore_zen_buttons_to_bar(hud: Node) -> void:
	if hud == null or not is_instance_valid(hud):
		return
	var zbar := hud.get("zen_bar") as BoxContainer
	if zbar == null or not is_instance_valid(zbar):
		return
	var slots_v: Variant = zbar.get("_slots")
	if not (slots_v is Dictionary):
		return
	var slots := slots_v as Dictionary
	for k: String in ZEN_ORDER:
		if not slots.has(k): continue
		var btn := (slots[k] as Dictionary).get("btn") as Button
		if btn != null and is_instance_valid(btn) and btn.get_parent() != zbar:
			btn.reparent(zbar, false)
	for i in range(ZEN_ORDER.size()):
		var k: String = ZEN_ORDER[i]
		if slots.has(k):
			var b := (slots[k] as Dictionary).get("btn") as Button
			if b != null and is_instance_valid(b) and b.get_parent() == zbar:
				zbar.move_child(b, mini(i, zbar.get_child_count() - 1))


static func ensure_pouch_btn(hud: HUD) -> Button:
	var btn := hud.get_node_or_null(POUCH_BTN_NAME) as Button
	if btn != null: return btn
	btn = Button.new()
	btn.name = POUCH_BTN_NAME
	btn.focus_mode = Control.FOCUS_NONE
	ToolTrayStyleHelper.apply_slot_style(btn, false, true, Color(0.58, 0.92, 0.52))
	var mini := GridContainer.new()
	mini.name = "MiniGrid"
	mini.columns = 2
	mini.add_theme_constant_override("h_separation", 2)
	mini.add_theme_constant_override("v_separation", 2)
	mini.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(mini)
	var act_ico := TextureRect.new()
	act_ico.name = "ActiveIcon"
	act_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	act_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	act_ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	act_ico.visible = false
	btn.add_child(act_ico)
	var status_p := Panel.new()
	status_p.name = "PouchStatusBadge"
	status_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_p.z_index = 4
	MobileToolBadgeHelper.make_badge_lbl(status_p, "", FontStyles.sz(14, 18, 20))
	btn.add_child(status_p)
	btn.pressed.connect(func() -> void:
		var zc := hud.zen_bar.zen_ctrl if hud.zen_bar != null else null
		if zc != null and is_instance_valid(zc) and str(zc.get("active_tool")) != "":
			zc.call("cancel_tool")
			MobileToolRailHelper.sync_rail(hud)
			return
		hud.set_meta("_zen_pouch_open", not is_pouch_open(hud))
		Sfx.play("ui_click", 0.05, -5.0)
		MobileToolRailHelper.sync_rail(hud)
	)
	hud.add_child(btn)
	return btn


static func ensure_popup_bg(hud: HUD) -> Panel:
	var panel := hud.get_node_or_null(POPUP_BG_NAME) as Panel
	if panel != null: return panel
	panel = Panel.new()
	panel.name = POPUP_BG_NAME
	panel.visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.16, 0.10, 0.05, 0.90)
	sb.border_color = Color(0.68, 0.48, 0.24, 0.94)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	sb.shadow_size = 6
	panel.add_theme_stylebox_override("panel", sb)
	var grid := GridContainer.new()
	grid.name = "ZenGrid"
	grid.columns = 2
	panel.add_child(grid)
	hud.add_child(panel)
	return panel


static func ensure_dismiss_catcher(hud: HUD) -> Control:
	var catcher := hud.get_node_or_null(DISMISS_NAME) as Control
	if catcher != null: return catcher
	catcher = Control.new()
	catcher.name = DISMISS_NAME
	catcher.set_anchors_preset(Control.PRESET_FULL_RECT)
	catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	catcher.visible = false
	catcher.gui_input.connect(func(ev: InputEvent) -> void:
		var hit := (ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed) or (ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed)
		if hit:
			catcher.accept_event()
			close_pouch_if_open(hud)
	)
	hud.add_child(catcher)
	return catcher


static func sync_pouch_runtime(hud: HUD) -> void:
	if hud == null or not PlatformProfile.is_mobile() or hud.zen_bar == null:
		return
	var pouch_btn := hud.get_node_or_null(POUCH_BTN_NAME) as Button
	if pouch_btn == null or not pouch_btn.visible:
		return
	var owned := get_owned_zen_keys(hud)
	if owned.size() <= 1:
		return
	var zctrl := hud.zen_bar.zen_ctrl
	var active_tool := str(zctrl.get("active_tool")) if (zctrl != null and is_instance_valid(zctrl)) else ""
	if active_tool != "" and is_pouch_open(hud):
		close_pouch_if_open(hud)
		return
	var px := pouch_btn.size.x
	var mini := pouch_btn.get_node_or_null("MiniGrid") as GridContainer
	var act_ico := pouch_btn.get_node_or_null("ActiveIcon") as TextureRect
	var status_p := pouch_btn.get_node_or_null("PouchStatusBadge") as Panel
	var slots_d: Dictionary = hud.zen_bar._slots
	ToolTrayStyleHelper.apply_slot_style(pouch_btn, active_tool != "" or is_pouch_open(hud), true, Color(0.58, 0.92, 0.52))
	if active_tool != "" and slots_d.has(active_tool):
		if mini != null: mini.visible = false
		if status_p != null: status_p.visible = false
		if act_ico != null:
			var src_ico := (slots_d[active_tool] as Dictionary).get("icon") as TextureRect
			act_ico.texture = src_ico.texture if src_ico != null else null
			var d := roundf(px * 0.72)
			act_ico.position = Vector2((px - d) * 0.5, (px - d) * 0.5)
			act_ico.size = Vector2(d, d)
			act_ico.visible = true
		MobileToolBadgeHelper.set_cancel_badge(pouch_btn, true)
		return
	MobileToolBadgeHelper.set_cancel_badge(pouch_btn, false)
	if act_ico != null: act_ico.visible = false
	var res := _sync_mini_grid(mini, px, owned, slots_d, zctrl)
	_apply_pouch_status(status_p, px, int(res["ready"]), float(res["min_cd"]))


static func _sync_mini_grid(mini: GridContainer, px: float, owned: Array[String], slots_d: Dictionary, zctrl: Node) -> Dictionary:
	var ready_cnt := 0
	var min_cd := INF
	if mini == null: return {"ready": 0, "min_cd": INF}
	mini.visible = true
	var cell_d := maxf(16.0, floorf((px - 18.0) * 0.5))
	var gsz := cell_d * 2.0 + 2.0
	mini.position = Vector2((px - gsz) * 0.5, (px - gsz) * 0.5)
	mini.size = Vector2(gsz, gsz)
	while mini.get_child_count() > owned.size():
		var rm := mini.get_child(mini.get_child_count() - 1)
		mini.remove_child(rm); rm.queue_free()
	while mini.get_child_count() < owned.size():
		var ic := TextureRect.new()
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mini.add_child(ic)
	for i in range(owned.size()):
		var k: String = owned[i]
		var ic_n := mini.get_child(i) as TextureRect
		ic_n.custom_minimum_size = Vector2(cell_d, cell_d)
		var src := (slots_d[k] as Dictionary).get("icon") as TextureRect
		ic_n.texture = src.texture if src != null else null
		var is_ready := false
		if zctrl != null and is_instance_valid(zctrl):
			if k == "planter":
				var gm_n := zctrl.get("game_manager") as Node
				is_ready = EnvAdaptItemEffects.get_planter_remaining() > 0 and gm_n != null and int(gm_n.get("current_sun")) >= EnvAdaptItemEffects.PLANTER_SUN_COST
			else:
				var cd := float((zctrl.get("cds") as Dictionary).get(k, 0.0))
				is_ready = cd <= 0.05
				if cd > 0.05: min_cd = minf(min_cd, cd)
		if is_ready: ready_cnt += 1
		ic_n.modulate = Color.WHITE if is_ready else Color(0.55, 0.55, 0.62, 0.50)
	return {"ready": ready_cnt, "min_cd": min_cd}


static func _apply_pouch_status(status_p: Panel, px: float, ready_cnt: int, min_cd: float) -> void:
	if status_p == null: return
	var slbl := status_p.get_node_or_null("Lbl") as Label
	var sb := StyleBoxFlat.new()
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	if ready_cnt > 0:
		sb.bg_color = Color(0.16, 0.52, 0.22, 0.96)
		sb.border_color = Color(0.76, 0.96, 0.68, 0.96)
		status_p.size = Vector2(24.0, 22.0)
		status_p.position = Vector2(px - 24.0, px - 22.0)
		if slbl != null:
			slbl.text = str(ready_cnt)
			slbl.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 20))
	elif min_cd < INF:
		sb.bg_color = Color(0.12, 0.08, 0.04, 0.90)
		sb.border_color = Color(0.78, 0.64, 0.36, 0.90)
		status_p.size = Vector2(maxf(44.0, px - 12.0), 24.0)
		status_p.position = Vector2((px - status_p.size.x) * 0.5, (px - 24.0) * 0.5)
		if slbl != null:
			slbl.text = "%.0fs" % ceilf(min_cd)
			slbl.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 19))
	else:
		sb.bg_color = Color(0.62, 0.14, 0.12, 0.94)
		sb.border_color = Color(1.0, 0.72, 0.66, 0.92)
		status_p.size = Vector2(maxf(48.0, px - 8.0), 24.0)
		status_p.position = Vector2((px - status_p.size.x) * 0.5, (px - 24.0) * 0.5)
		if slbl != null:
			slbl.text = "耗尽"
			slbl.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 18))
	status_p.add_theme_stylebox_override("panel", sb)
	status_p.visible = true
