extends RefCounted
class_name MobileViewportHelper



const FULL_RECT_NAMES: = ["Background", "DimOverlay", "Vignette", "Dim"]
const SKIP_SHIFT_NAMES: = ["AmbientSkyFx", "AmbientFgFx", "MobileToastLabel"]
const SKIP_CLOSE_NAMES: = ["HUD", "CheatPanel", "IZombieHud"]
const BACK_EXIT_WINDOW_MS: = 2000

static var _last_menu_back_ms: int = 0
static var _back_consumed_frame: int = -1


static func reset_back_state() -> void :
	_last_menu_back_ms = 0
	_back_consumed_frame = -1


static func mark_back_consumed() -> void :
	_back_consumed_frame = Engine.get_process_frames()


static func is_back_consumed_this_frame() -> bool:
	return _back_consumed_frame == Engine.get_process_frames()


static func ensure_android_back_policy(tree: SceneTree) -> void :
	if tree != null:
		tree.quit_on_go_back = false


static func compute_centered_stage_offset(vp: Viewport, design_w: float = 1280.0, design_h: float = 720.0, vp_size_override: Vector2 = Vector2.ZERO) -> Vector2:
	var vsz: = vp_size_override if (vp_size_override.x > 1.0 and vp_size_override.y > 1.0) else (vp.get_visible_rect().size if vp != null else Vector2(design_w, design_h))
	var sm: = PlatformProfile.get_safe_margins_viewport(vp)
	var sl: = float(sm["left"])
	var st: = float(sm["top"])
	var sr: = float(sm["right"])
	var sb: = float(sm["bottom"])
	var ox: = 0.0
	if vsz.x > design_w + 1.0:
		var safe_w: = maxf(design_w, vsz.x - sl - sr)
		ox = clampf(sl + maxf(0.0, (safe_w - design_w) * 0.5), 0.0, maxf(0.0, vsz.x - design_w))
	var oy: = 0.0
	if vsz.y > design_h + 1.0:
		var safe_h: = maxf(design_h, vsz.y - st - sb)
		oy = clampf(st + maxf(0.0, (safe_h - design_h) * 0.5), 0.0, maxf(0.0, vsz.y - design_h))
	return Vector2(roundf(ox), roundf(oy))


static func _ensure_vp_bound(vp: Viewport) -> void :
	if vp == null or bool(vp.get_meta("_mvh_vp_bound", false)):
		return
	vp.set_meta("_mvh_vp_bound", true)
	var wvp: WeakRef = weakref(vp)
	vp.size_changed.connect( func() -> void :
		var v: = wvp.get_ref() as Viewport
		if v != null and v.is_inside_tree():
			refresh_active_layouts(v.get_tree())
	)


static func attach_centered_layout(root: Node, design_w: float = 1280.0, design_h: float = 720.0) -> void :
	if root == null or not is_instance_valid(root):
		return
	if not root.is_in_group("mvh_centered"):
		root.add_to_group("mvh_centered")
	apply_centered_layout(root, design_w, design_h)
	_ensure_vp_bound(root.get_viewport())


static func apply_centered_layout(root: Node, design_w: float = 1280.0, design_h: float = 720.0) -> void :
	if root == null or not is_instance_valid(root):
		return
	var off: = compute_centered_stage_offset(root.get_viewport(), design_w, design_h)
	for child in root.get_children():
		if not (child is Control):
			continue
		var c: = child as Control
		var cname: = String(c.name)
		var is_bg_rect: = (cname in FULL_RECT_NAMES) or (c is ColorRect and c.size.x >= 1270.0 and c.size.y >= 710.0 and c.position.length_squared() <= 4.0)
		if is_bg_rect:
			c.set_anchors_preset(Control.PRESET_FULL_RECT)
			c.offset_left = 0.0
			c.offset_top = 0.0
			c.offset_right = 0.0
			c.offset_bottom = 0.0
			continue
		if cname in SKIP_SHIFT_NAMES:
			continue
		if c.anchor_right < 0.99 or c.anchor_bottom < 0.99:
			if not c.has_meta("_mvh_base_pos"):
				c.set_meta("_mvh_base_pos", c.position)
			var base_pos: = c.get_meta("_mvh_base_pos") as Vector2
			c.position = base_pos + off


static func attach_hud_resize(hud: Node) -> void :
	if hud == null or not is_instance_valid(hud):
		return
	_ensure_vp_bound(hud.get_viewport())


static func ensure_battle_backdrop(gm: Node) -> void :
	if gm == null or not is_instance_valid(gm):
		return
	if gm.get_node_or_null("WideBackdrop") != null:
		return
	var bg: = ColorRect.new()
	bg.name = "WideBackdrop"
	bg.z_index = -11
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.position = Vector2(-520.0, -360.0)
	bg.size = Vector2(2400.0, 1440.0)
	bg.color = Color(0.08, 0.14, 0.06, 1.0)
	gm.add_child(bg)


static func refresh_active_layouts(tree: SceneTree) -> void :
	if tree == null:
		return
	for n in tree.get_nodes_in_group("mvh_centered"):
		if n != null and is_instance_valid(n):
			apply_centered_layout(n)
	var gm: = tree.get_first_node_in_group("game_manager")
	if gm != null and is_instance_valid(gm):
		var hud: = gm.get("hud") as Node
		if hud != null and is_instance_valid(hud):
			HudLayoutHelper.apply_top_bar_layout(hud)
	for ov in tree.get_nodes_in_group("display_adapt_overlay"):
		if ov != null and is_instance_valid(ov) and ov.has_method("sync_guide_and_info"):
			ov.call("sync_guide_and_info")
	for fn in tree.get_nodes_in_group("mvh_font_refresh"):
		if fn != null and is_instance_valid(fn) and fn.has_method("on_display_adapt_changed"):
			fn.call("on_display_adapt_changed")


static func handle_battle_app_pause(gm: Node) -> void :
	if gm != null and is_instance_valid(gm):
		SaveLifecycleHelper.on_app_background(gm.get_tree(), "battle")
	if not PlatformProfile.is_mobile() or gm == null or not is_instance_valid(gm):
		return
	if int(gm.get("game_state")) != 1:
		return
	var hud: = gm.get("hud") as Node
	if hud == null or not is_instance_valid(hud):
		return
	var pm: = hud.get("pause_menu") as CanvasLayer
	var sm: = hud.get("settings_menu") as CanvasLayer
	if (pm != null and is_instance_valid(pm) and pm.visible) or (sm != null and is_instance_valid(sm) and sm.visible):
		return
	if hud.has_method("_toggle_pause"):
		hud.call("_toggle_pause")


static func _find_top_layer(host: Node, skip_node: Node) -> CanvasLayer:
	var best: CanvasLayer = null
	if host == null or not is_instance_valid(host):
		return null
	var kids: = host.get_children()
	for i in range(kids.size()):
		var n: = kids[i]
		if n == null or not is_instance_valid(n) or n == skip_node or n.is_queued_for_deletion():
			continue
		if not (n is CanvasLayer):
			continue
		var cl: = n as CanvasLayer
		if String(cl.name) in SKIP_CLOSE_NAMES or not cl.visible:
			continue
		if best == null or cl.layer >= best.layer:
			best = cl
	return best


static func close_top_overlay_in(parent: Node) -> bool:
	if parent == null or not is_instance_valid(parent):
		return false
	var tree: = parent.get_tree()
	var top_p: = _find_top_layer(parent, null)
	var top_r: = _find_top_layer(tree.root, parent) if (tree != null and tree.root != null) else null
	var target: CanvasLayer = top_p
	if top_r != null and (target == null or top_r.layer >= target.layer):
		target = top_r
	if target != null:
		mark_back_consumed()
		if target.has_method("hide_menu"):
			target.call("hide_menu")
			return true
		if target.has_method("_close"):
			target.call("_close")
			return true
		if target.layer >= 50:
			target.queue_free()
			return true
	var kids: = parent.get_children()
	for i in range(kids.size() - 1, -1, -1):
		var n: = kids[i]
		if n == null or not is_instance_valid(n) or n.is_queued_for_deletion():
			continue
		if n is Control and (n as Control).visible:
			var cls_name: = String(n.name)
			if cls_name in ["ShopOfferDetailOverlay", "ShopLabOverlay", "Tier4BranchOverlay", "PurifyCurseModal", "CardInheritOverlay", "CardInheritDialog"] or n.is_in_group("pvz_dismissible_modal") or bool(n.get_meta("pvz_dismissible_modal", false)):
				mark_back_consumed()
				n.queue_free()
				return true
			if n.get_script() != null:
				var sp: = String((n.get_script() as Script).resource_path)
				if sp.ends_with("battle_settlement_overlay.gd") or sp.ends_with("map_event_overlay.gd"):
					mark_back_consumed()
					return true
	if tree != null:
		var modals: Array[Node] = tree.get_nodes_in_group("pvz_dismissible_modal")
		for i in range(modals.size() - 1, -1, -1):
			var m: Node = modals[i]
			if m != null and is_instance_valid(m) and not m.is_queued_for_deletion() and m is Control and (m as Control).visible:
				mark_back_consumed()
				m.queue_free()
				return true
	return false


static func handle_main_menu_back(mm: Node, now_ms_override: int = -1) -> bool:
	if mm == null or not is_instance_valid(mm):
		return false
	if is_back_consumed_this_frame():
		return true
	if close_top_overlay_in(mm):
		return true
	mark_back_consumed()
	var now: = now_ms_override if now_ms_override >= 0 else Time.get_ticks_msec()
	if _last_menu_back_ms > 0 and (now - _last_menu_back_ms) <= BACK_EXIT_WINDOW_MS:
		_last_menu_back_ms = 0
		if mm.has_meta("_test_block_quit"):
			mm.set_meta("_test_quit_requested", true)
		elif mm.get_tree() != null:
			mm.get_tree().quit()
		return true
	_last_menu_back_ms = now
	_show_menu_toast(mm, "再按一次返回退出游戏")
	return true


static func _show_menu_toast(mm: Node, text: String) -> void :
	var old: = mm.get_node_or_null("MobileToastLabel")
	if old != null:
		old.queue_free()
	var box: = PanelContainer.new()
	box.name = "MobileToastLabel"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.z_index = 90
	var sb: = PvzSeedPacketHelper.make_frame_style(Color(0.08, 0.06, 0.03, 0.88), Color(0.88, 0.72, 0.30, 0.90), 2, 10)
	sb.content_margin_left = 18; sb.content_margin_right = 18
	sb.content_margin_top = 8; sb.content_margin_bottom = 8
	box.add_theme_stylebox_override("panel", sb)
	var lbl: = Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", FontStyles.sz(18, 20))
	lbl.add_theme_color_override("font_color", Color(1.0, 0.95, 0.72))
	lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.02))
	lbl.add_theme_constant_override("outline_size", 2)
	box.add_child(lbl)
	var vp: = mm.get_viewport()
	var vsz: = vp.get_visible_rect().size if vp != null else Vector2(1280.0, 720.0)
	var sm: = PlatformProfile.get_safe_margins_viewport(vp)
	box.custom_minimum_size = Vector2(320.0, 44.0)
	box.position = Vector2((vsz.x - 320.0) * 0.5, vsz.y - float(sm["bottom"]) - 74.0)
	mm.add_child(box)
	if box.is_inside_tree():
		var tw: = box.create_tween()
		tw.tween_interval(1.2)
		tw.tween_property(box, "modulate:a", 0.0, 0.6)
		tw.tween_callback(box.queue_free)
