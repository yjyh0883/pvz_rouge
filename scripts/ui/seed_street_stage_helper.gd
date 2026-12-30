extends RefCounted
class_name SeedStreetStageHelper

## PvZ1-style right-panned battle lawn backdrop & interactive street zombie mob for SeedChooserOverlay.

const BACKDROP_NAME: String = "AmbientSkyFx"
const LAWN_BG_NAME: String = "StreetLawnBg"
const DRIVER_NAME: String = "StreetIdleDriver"
const SHADOW_PATH: String = "res://assets/ui/plant_shadow.png"


class _StreetIdleDriver extends Node:
	var sprites: Array[Dictionary] = []
	var elapsed: float = 0.0

	func _ready() -> void:
		set_process(DisplayServer.get_name() != "headless")

	func _process(delta: float) -> void:
		elapsed += delta
		for entry: Dictionary in sprites:
			var sp: TextureRect = entry.get("node") as TextureRect
			if sp == null or not is_instance_valid(sp):
				continue
			if bool(sp.get_meta("_hovered", false)):
				continue
			var phase: float = float(entry["phase"])
			var sway: float = sin(elapsed * 1.45 + phase) * 0.018
			var breath: float = 1.0 + sin(elapsed * 2.2 + phase * 1.3) * 0.014
			sp.rotation = sway
			sp.scale = Vector2(1.0 / sqrt(breath), breath)


static func resolve_node_backdrop(node: MapNode) -> Dictionary:
	var dr: Node = Engine.get_main_loop().root.get_node_or_null("DataRegistry") if Engine.get_main_loop() is SceneTree else null
	var rd: Node = Engine.get_main_loop().root.get_node_or_null("RunData") if Engine.get_main_loop() is SceneTree else null
	var theme_id: String = str(rd.get("selected_theme_id")) if rd != null else "day_frontyard"
	var theme: ThemeData = dr.call("get_theme", theme_id) as ThemeData if (dr != null and dr.has_method("get_theme")) else null
	var fallback_bg: String = theme.background_path if (theme != null and theme.background_path != "") else "res://assets/backgrounds/lawn_day.jpg"
	var fallback_tint: Color = theme.ambient_tint if theme != null else Color.WHITE
	var resolved_path: String = fallback_bg
	var resolved_tint: Color = fallback_tint
	if node != null:
		var act_cfg: Dictionary = TowerActConfig.get_act(node.act_index)
		var travel_bg: String = str(node.wave_mod.get("travel_bg_path", ""))
		var bg_path: String = travel_bg if travel_bg != "" else str(act_cfg.get("bg_path", fallback_bg))
		var base_tint: Color = act_cfg.get("ambient_tint", fallback_tint) as Color
		if node.wave_mod.has("travel_tint"):
			base_tint = SceneBackgroundCatalog.parse_tint(node.wave_mod.get("travel_tint"), base_tint)
		var visual_tod: String = "night" if bool(node.get_meta("clock_night_visual", false)) else node.time_of_day
		var res: Dictionary = SceneBackgroundCatalog.resolve_background(bg_path, visual_tod, node.terrain_preset, base_tint)
		resolved_path = str(res.get("path", fallback_bg))
		resolved_tint = res.get("tint", fallback_tint) as Color
	elif rd != null:
		var act_cfg2: Dictionary = TowerActConfig.get_act(int(rd.get("current_act")))
		var bg2: String = str(act_cfg2.get("bg_path", fallback_bg))
		var t2: Color = act_cfg2.get("ambient_tint", fallback_tint) as Color
		if ResourceLoader.exists(bg2):
			resolved_path = bg2
			resolved_tint = t2
	var tex: Texture2D = VisualAssets.get_texture(resolved_path)
	if tex == null:
		tex = VisualAssets.get_texture("res://assets/backgrounds/lawn_day.jpg")
	return {"texture": tex, "tint": resolved_tint, "path": resolved_path}


static func mount_lawn_backdrop(overlay: CanvasLayer, node: MapNode) -> Control:
	var root := Control.new()
	root.name = BACKDROP_NAME
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.clip_contents = true
	overlay.add_child(root)
	overlay.move_child(root, 0)

	var base_fill := ColorRect.new()
	base_fill.name = "LawnFallbackFill"
	base_fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	base_fill.color = Color(0.08, 0.14, 0.06, 1.0)
	base_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(base_fill)

	var data: Dictionary = resolve_node_backdrop(node)
	var bg := TextureRect.new()
	bg.name = LAWN_BG_NAME
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.texture = data.get("texture") as Texture2D
	bg.modulate = data.get("tint", Color.WHITE) as Color
	root.add_child(bg)
	root.set_meta("bg_path", str(data.get("path", "res://assets/backgrounds/lawn_day.jpg")))
	root.set_meta("_preview_node", node)

	return root


static func apply_responsive_layout(backdrop_root: Control, bank: Control, board_bg: Control, right_panel: Control, vp: Viewport) -> void:
	var vsz: Vector2 = vp.get_visible_rect().size if (vp != null and vp.get_visible_rect().size.x > 1.0) else Vector2(1280.0, 720.0)
	var sm: Dictionary = PlatformProfile.get_safe_margins_viewport(vp)
	var left_x: float = roundf(maxf(8.0, float(sm["left"]) + 8.0))
	if bank != null: bank.position = Vector2(left_x, 8.0)
	if board_bg != null: board_bg.position = Vector2(left_x, 114.0)
	var chooser_right: float = left_x + (board_bg.size.x if board_bg != null else 662.0)
	var aspect: float = 1400.0 / 600.0
	var bg_w: float = maxf(vsz.y * aspect, vsz.x)
	var bg_h: float = bg_w / aspect
	var bg_x: float = vsz.x - bg_w
	var bg_rect := Rect2(bg_x, (vsz.y - bg_h) * 0.5, bg_w, bg_h)
	var bg_path: String = "res://assets/backgrounds/lawn_day.jpg"
	if backdrop_root != null and is_instance_valid(backdrop_root):
		backdrop_root.position = Vector2.ZERO; backdrop_root.size = vsz
		bg_path = str(backdrop_root.get_meta("bg_path", bg_path))
		var bg: TextureRect = backdrop_root.get_node_or_null(LAWN_BG_NAME) as TextureRect
		if bg != null: bg.position = bg_rect.position; bg.size = bg_rect.size
		MapFallbackHelper.sync_seed_preview(backdrop_root, backdrop_root.get_meta("_preview_node", null) as MapNode, bg_rect)
	if right_panel != null:
		var grass_right: float = bg_x + bg_w * 0.71
		var street_left: float = roundf(maxf(chooser_right + 10.0, minf(grass_right - 12.0, vsz.x - 454.0 - float(sm["right"]))))
		right_panel.position = Vector2(street_left, 0.0)
		right_panel.size = Vector2(maxf(446.0, vsz.x - street_left), vsz.y)
		var hover_pill: Panel = right_panel.get_node_or_null("StreetHoverPill") as Panel
		if hover_pill != null:
			var pw: float = minf(340.0, right_panel.size.x - 24.0)
			hover_pill.size = Vector2(pw, 34.0)
			hover_pill.position = Vector2(roundf((right_panel.size.x - pw) * 0.5), vsz.y - 46.0)
		var stage: Control = right_panel.get_node_or_null("StreetZombieStage") as Control
		if stage != null:
			stage.position = Vector2.ZERO
			stage.size = right_panel.size
			var min_sx: float = maxf(chooser_right + 36.0, bg_x + bg_w * 0.745)
			var max_sx: float = vsz.x - float(sm["right"]) - 28.0
			layout_street_zombies(stage, bg_rect, bg_path, min_sx, max_sx)


static func sync_lawn_backdrop(backdrop_root: Control, vp: Viewport) -> void:
	apply_responsive_layout(backdrop_root, null, null, null, vp)


static func populate_street_zombies(
	stage: Control,
	node: MapNode,
	hover_pill: Panel,
	hover_lbl: Label,
	hint_pill: Panel,
	on_select: Callable
) -> void:
	for c: Node in stage.get_children():
		stage.remove_child(c)
		c.queue_free()
	var host: Node = stage.get_parent()
	if host != null:
		var old_drv: Node = host.get_node_or_null(DRIVER_NAME)
		if old_drv != null:
			host.remove_child(old_drv)
			old_drv.queue_free()
	if node == null or not node.is_combat_node() or node.zombie_preview.is_empty():
		return

	var seed_val: int = int(node.node_name.hash() ^ (node.col * 97) ^ (node.zombie_preview.size() * 31))
	var roster: Array[Dictionary] = SeedStreetLayoutHelper.build_crowd_roster(node.zombie_preview, seed_val)
	var slots: Array[Dictionary] = SeedStreetLayoutHelper.sample_random_slots(roster, seed_val)
	var crowd_scale: float = SeedStreetLayoutHelper.get_crowd_scale(roster.size())
	var empty_sb := StyleBoxEmpty.new()
	var shadow_tex: Texture2D = VisualAssets.get_texture(SHADOW_PATH)
	var is_touch: bool = PlatformProfile.is_touch_ui()
	var drv_entries: Array[Dictionary] = []

	for i: int in range(roster.size()):
		var z: Dictionary = roster[i]
		var zid: String = str(z.get("id", "basic"))
		var is_b: bool = bool(z.get("is_boss", false))
		var copy_idx: int = int(z.get("copy_idx", 0))
		var pose: Dictionary = SeedStreetLayoutHelper.get_pose_data(z, copy_idx)
		var slot: Dictionary = slots[i]

		var btn := Button.new()
		btn.name = "StreetZombie_%d" % i
		btn.focus_mode = Control.FOCUS_NONE
		btn.flat = true
		for st: String in ["normal", "hover", "pressed", "focus", "disabled"]:
			btn.add_theme_stylebox_override(st, empty_sb)
		btn.z_as_relative = true
		btn.tooltip_text = ""
		btn.set_meta("_street_slot", {
			"zid": zid, "is_boss": is_b,
			"base_size": pose["base_size"], "foot_cx_norm": pose["foot_cx_norm"],
			"u_t": float(slot["u_t"]), "v_t": float(slot["v_t"]),
			"crowd_scale": crowd_scale,
		})

		var sh := TextureRect.new()
		sh.name = "Shadow"
		sh.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sh.stretch_mode = TextureRect.STRETCH_SCALE
		sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sh.texture = shadow_tex
		sh.modulate = Color(1.0, 1.0, 1.0, 0.52)
		btn.add_child(sh)

		var sp := TextureRect.new()
		sp.name = "Sprite"
		sp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sp.stretch_mode = TextureRect.STRETCH_SCALE
		sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sp.texture = pose["tex"] as Texture2D
		var base_mod: Color = Color.WHITE if is_b else ZombieTraits.get_base_tint(zid, false, false)
		sp.modulate = base_mod
		btn.add_child(sp)

		if is_b:
			var bsz := Vector2(56.0, 24.0) if is_touch else Vector2(44.0, 20.0)
			var badge: Panel = BattleZombieIntelRenderer.make_corner_pill(btn, Vector2.ZERO, bsz, "首领", Color(0.78, 0.16, 0.14, 0.96), Color(1.0, 0.62, 0.48, 0.98), Color(1.0, 0.97, 0.90), FontStyles.sz(13, 18, 18))
			badge.name = "BossBadge"

		var z_name: String = str(z.get("name", zid))
		var z_trait: String = str(z.get("trait_tag", "常规"))
		var tip_txt: String = ("%s · %s" % [z_name, z_trait]) if z_trait != "" else z_name
		btn.mouse_entered.connect(func() -> void:
			sp.set_meta("_hovered", true)
			sp.modulate = Color(base_mod.r * 1.15, base_mod.g * 1.15, base_mod.b * 1.15, base_mod.a)
			sp.rotation = 0.0
			sp.scale = Vector2(1.07, 1.07)
			if hover_pill != null and hover_lbl != null:
				hover_lbl.text = tip_txt; hover_pill.visible = true
			if hint_pill != null: hint_pill.visible = false
		)
		btn.mouse_exited.connect(func() -> void:
			sp.set_meta("_hovered", false)
			sp.modulate = base_mod
			sp.scale = Vector2.ONE
			if hover_pill != null: hover_pill.visible = false
			if hint_pill != null: hint_pill.visible = true
		)
		if on_select.is_valid():
			btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); on_select.call(zid))
		stage.add_child(btn)
		drv_entries.append({"node": sp, "phase": float(i) * 1.63 + fmod(float(copy_idx) * 2.11, 6.28)})

	if host != null and not drv_entries.is_empty():
		var drv := _StreetIdleDriver.new()
		drv.name = DRIVER_NAME
		drv.sprites = drv_entries
		host.add_child(drv)
	layout_street_zombies(stage, Rect2(-400.0, 0.0, 1680.0, 720.0), "res://assets/backgrounds/lawn_day.jpg", 720.0, 1260.0)


static func layout_street_zombies(stage: Control, bg_rect: Rect2, bg_path: String, min_screen_x: float, max_screen_x: float) -> void:
	var trap: Dictionary = SeedStreetLayoutHelper.get_zone_trapezoid(bg_path)
	var parent_ctrl: Control = stage.get_parent() as Control
	var stage_origin: Vector2 = (parent_ctrl.position + stage.position) if parent_ctrl != null else stage.position
	for ch: Node in stage.get_children():
		var btn := ch as Button
		if btn == null or not btn.has_meta("_street_slot"):
			continue
		var slot: Dictionary = btn.get_meta("_street_slot") as Dictionary
		var u_t: float = float(slot["u_t"])
		var v_t: float = float(slot["v_t"])
		var foot_screen: Vector2 = SeedStreetLayoutHelper.project_point(bg_rect, trap, u_t, v_t, min_screen_x, max_screen_x)
		var persp: float = lerpf(0.90, 1.06, clampf(v_t, 0.0, 1.0))
		var vis: Vector2 = (slot["base_size"] as Vector2) * float(slot["crowd_scale"]) * persp
		vis = Vector2(roundf(vis.x), roundf(vis.y))
		var foot_cx_norm: float = float(slot["foot_cx_norm"])
		var pad_x: float = maxf(4.0, (56.0 - vis.x) * 0.5)
		var pad_top: float = maxf(4.0, 68.0 - vis.y - 6.0)
		var btn_w: float = roundf(vis.x + pad_x * 2.0)
		var btn_h: float = roundf(vis.y + pad_top + 6.0)
		var sp_x: float = roundf(pad_x)
		var sp_y: float = roundf(pad_top)
		var foot_local := Vector2(sp_x + vis.x * foot_cx_norm, sp_y + vis.y - 2.0)
		btn.position = Vector2(roundf(foot_screen.x - stage_origin.x - foot_local.x), roundf(foot_screen.y - stage_origin.y - foot_local.y))
		btn.size = Vector2(btn_w, btn_h)
		btn.z_index = clampi(int(round(foot_screen.y)), 1, 900)
		var sp: TextureRect = btn.get_node_or_null("Sprite") as TextureRect
		if sp != null:
			sp.position = Vector2(sp_x, sp_y)
			sp.size = vis
			sp.pivot_offset = Vector2(vis.x * foot_cx_norm, vis.y - 2.0)
		var sh: TextureRect = btn.get_node_or_null("Shadow") as TextureRect
		if sh != null:
			var sh_w: float = roundf(clampf(vis.x * 0.72, 34.0, 114.0))
			var sh_h: float = roundf(clampf(vis.x * 0.21, 11.0, 22.0))
			sh.size = Vector2(sh_w, sh_h)
			sh.position = Vector2(roundf(foot_local.x - sh_w * 0.5), roundf(foot_local.y - sh_h * 0.52))
		var badge: Panel = btn.get_node_or_null("BossBadge") as Panel
		if badge != null:
			badge.position = Vector2(roundf(sp_x + vis.x * 0.5 - badge.size.x * 0.5), roundf(sp_y - badge.size.y - 2.0))


static func make_street_pill(parent: Control, pill_name: String, txt: String, bg: Color, bd: Color, text_col: Color, fsz_d: int, is_visible: bool) -> Dictionary:
	var p := Panel.new(); p.name = pill_name
	p.position = Vector2(46.0, 658.0); p.size = Vector2(340.0, 34.0)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE; p.visible = is_visible
	p.add_theme_stylebox_override("panel", Pvz1UiStyle.make_wood_pill(bg, bd, 12, 0, 0))
	var l := SeedChooserRenderer.make_lbl(txt, fsz_d, text_col, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_font_size_override("font_size", FontStyles.sz(fsz_d, 18, 19))
	l.set_anchors_preset(Control.PRESET_FULL_RECT); p.add_child(l)
	parent.add_child(p)
	return {"panel": p, "label": l}
