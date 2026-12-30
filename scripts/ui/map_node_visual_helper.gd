extends RefCounted
class_name MapNodeVisualHelper

## 远征路线图节点卡片构建、原地刷新与轻量按压/回弹动效助手

const GOLD_SEL: Color = Color(1.0, 0.86, 0.28, 1.0)
const SCOUT_CYAN: Color = Color(0.68, 0.96, 1.0, 1.0)


static func build_node_card(node: MapNode, center: Vector2, ctx: Dictionary) -> Button:
	var sz: Vector2 = MapPathRenderer.get_node_size(node)
	var btn: Button = Button.new()
	btn.size = sz
	btn.custom_minimum_size = sz
	btn.position = center - sz * 0.5
	btn.flat = false
	btn.focus_mode = Control.FOCUS_NONE
	btn.pivot_offset = sz * 0.5
	if not PlatformProfile.is_touch_ui():
		VisualAssets.add_hover_pop(btn, 1.07)

	var cur: MapNode = ctx.get("current_node", null) as MapNode
	var can_view: bool = (node == cur) or node.is_visited or node.is_available
	var ico_sz: float = sz.x * (0.84 if PlatformProfile.is_mobile() else 0.74)
	var icon: TextureRect = TextureRect.new()
	icon.name = "NodeIcon"
	icon.position = (sz - Vector2(ico_sz, ico_sz)) * 0.5
	icon.size = Vector2(ico_sz, ico_sz)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture = MapPathRenderer.get_node_icon(node, can_view)
	icon.modulate = Color.WHITE if can_view else Color(0.90, 0.88, 0.82, 0.94)
	btn.add_child(icon)

	var mobile: bool = PlatformProfile.is_mobile()
	var badge_sz: float = 28.0 if mobile else 18.0
	var badge_fsz: int = 18 if mobile else 10
	if (can_view or node.terrain_preset in ["flooded_yard", "roof_waterpark", "frozen_lake"]) and node.is_combat_node():
		var sym: String = MapPathRenderer.get_env_symbol(node)
		if sym != "":
			var mb: Panel = Panel.new()
			mb.position = sz - Vector2.ONE * (badge_sz - 1.0)
			mb.size = Vector2.ONE * badge_sz
			mb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			mb.add_theme_stylebox_override("panel", _circle_sb(Color(0.12, 0.10, 0.06, 0.96), GOLD_SEL * Color(0.95, 0.95, 0.95, 0.9), int(badge_sz * 0.5), 1))
			var ml: Label = _make_lbl(sym, Vector2.ZERO, Vector2.ONE * badge_sz, badge_fsz, HORIZONTAL_ALIGNMENT_CENTER, Color(1.0, 0.95, 0.68))
			if mobile:
				var bf: Font = FontStyles.get_body_font()
				if bf != null: ml.add_theme_font_override("font", bf)
				ml.add_theme_color_override("font_outline_color", Color(0.06, 0.04, 0.02, 0.96))
				ml.add_theme_constant_override("outline_size", 2)
			mb.add_child(ml)
			btn.add_child(mb)
	if node.is_visited and node != cur:
		var ck: Panel = Panel.new()
		ck.position = Vector2(sz.x - badge_sz + 1.0, -1.0)
		ck.size = Vector2.ONE * badge_sz
		ck.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ck.add_theme_stylebox_override("panel", _circle_sb(Color(0.16, 0.52, 0.18, 0.96), Color(0.58, 0.98, 0.56), int(badge_sz * 0.5), 1))
		var cl: Label = _make_lbl("✓", Vector2.ZERO, Vector2.ONE * badge_sz, 18 if mobile else 11, HORIZONTAL_ALIGNMENT_CENTER, Color(1.0, 0.98, 0.90))
		if mobile:
			var bf2: Font = FontStyles.get_body_font()
			if bf2 != null: cl.add_theme_font_override("font", bf2)
			cl.add_theme_color_override("font_outline_color", Color(0.04, 0.16, 0.06, 0.96))
			cl.add_theme_constant_override("outline_size", 2)
		ck.add_child(cl)
		btn.add_child(ck)

	btn.tooltip_text = ""
	update_node_card(btn, node, ctx)
	return btn


static func update_node_card(btn: Button, node: MapNode, ctx: Dictionary) -> void:
	if btn == null or not is_instance_valid(btn) or node == null:
		return
	var sz: Vector2 = MapPathRenderer.get_node_size(node)
	var cur: MapNode = ctx.get("current_node", null) as MapNode
	var pinned: MapNode = ctx.get("pinned_node", null) as MapNode
	var preview: MapNode = ctx.get("preview_node", null) as MapNode
	var hov: MapNode = ctx.get("hovered_node", null) as MapNode
	var reach: Dictionary = ctx.get("reachable", {}) as Dictionary
	var corridor: Dictionary = ctx.get("corridor", {}) as Dictionary
	var has_corridor: bool = bool(ctx.get("has_corridor", false))
	var ftype: int = int(ctx.get("filter_type", -1))
	var is_cur: bool = (node == cur)
	var is_future: bool = reach.has(node)
	var scout_priority: bool = (preview != null)
	var filter_hit: bool = (not scout_priority) and ftype != -1 and is_future and int(node.node_type) == ftype
	var can_view: bool = is_cur or node.is_visited or node.is_available
	var tc: Color = node.get_type_color()

	var bg: Color = Color(0.16, 0.28, 0.12, 0.96) if is_cur else (
		Color(0.24, 0.18, 0.08, 0.96) if node.is_available else (
			Color(0.14, 0.17, 0.14, 0.90) if node.is_visited else (
				Color(0.15, 0.12, 0.08, 0.88) if is_future else Color(0.10, 0.09, 0.07, 0.65)
			)
		)
	)
	var border: Color
	var bw: int
	if node == preview:
		border = SCOUT_CYAN
		bw = 4
	elif node == pinned:
		border = GOLD_SEL
		bw = 4
	elif filter_hit:
		border = GOLD_SEL
		bw = 3
	elif node.is_available:
		border = GOLD_SEL
		bw = 3
	elif is_cur:
		border = Color(0.55, 1.0, 0.62)
		bw = 3
	elif node.is_visited:
		border = Color(0.46, 0.86, 0.52, 0.85)
		bw = 2
	elif is_future:
		border = tc * Color(0.88, 0.88, 0.88, 0.85)
		bw = 2
	else:
		border = Color(0.36, 0.32, 0.26, 0.45)
		bw = 2

	var sb: StyleBoxFlat = _circle_sb(bg, border, int(sz.x * 0.5), bw)
	for st: String in ["normal", "pressed", "focus"]:
		btn.add_theme_stylebox_override(st, sb)
	btn.add_theme_stylebox_override("hover", _circle_sb(bg.lightened(0.12), SCOUT_CYAN if node == preview else GOLD_SEL, int(sz.x * 0.5), maxi(bw, 3)))

	if btn.get_child_count() > 0 and btn.get_child(0) is TextureRect:
		(btn.get_child(0) as TextureRect).modulate = Color.WHITE if (can_view or filter_hit or node == preview) else Color(0.90, 0.88, 0.82, 0.94)

	if scout_priority:
		btn.modulate = Color.WHITE if (is_cur or node.is_visited or node == pinned or node == preview or corridor.has(node)) else Color(0.58, 0.55, 0.50, 0.40)
	elif ftype != -1:
		btn.modulate = Color.WHITE if (is_cur or node == pinned or filter_hit) else (Color(0.76, 0.78, 0.74, 0.65) if node.is_visited else Color(0.54, 0.52, 0.48, 0.38))
	elif has_corridor:
		btn.modulate = Color.WHITE if (is_cur or node.is_visited or node == pinned or node == hov or corridor.has(node)) else Color(0.60, 0.57, 0.52, 0.42)
	else:
		btn.modulate = Color.WHITE if (is_future or is_cur) else (Color(0.92, 0.94, 0.90, 0.88) if node.is_visited else Color(0.58, 0.55, 0.50, 0.48))


static func reposition_nodes(nodes_layer: Control, node_buttons: Dictionary, centers: Dictionary, current_node: MapNode, marker_script: GDScript) -> void:
	for nv in node_buttons:
		var n: MapNode = nv as MapNode
		var b: Button = node_buttons[nv] as Button
		if n != null and is_instance_valid(b) and centers.has(n):
			var sz: Vector2 = MapPathRenderer.get_node_size(n)
			b.position = (centers[n] as Vector2) - sz * 0.5
			b.pivot_offset = sz * 0.5
	if current_node != null and centers.has(current_node) and marker_script != null:
		marker_script.call("reposition", nodes_layer, centers[current_node] as Vector2, MapPathRenderer.get_node_size(current_node))


static func apply_press_scale(ctrl: Control, down: bool) -> void:
	if ctrl == null or not is_instance_valid(ctrl) or not ctrl.is_inside_tree():
		return
	_kill_meta_tween(ctrl, "_press_tw")
	ctrl.pivot_offset = ctrl.size * 0.5
	var tw: Tween = ctrl.create_tween()
	tw.tween_property(ctrl, "scale", Vector2(0.95, 0.95) if down else Vector2.ONE, 0.06 if down else 0.08).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	ctrl.set_meta("_press_tw", tw)


static func play_tap_bounce(btn: Control, is_scout: bool = false) -> void:
	if btn == null or not is_instance_valid(btn) or not btn.is_inside_tree():
		return
	_kill_meta_tween(btn, "_press_tw")
	_kill_meta_tween(btn, "_anim_tw")
	btn.pivot_offset = btn.size * 0.5
	var peak: float = 1.05 if is_scout else 1.03
	var tw: Tween = btn.create_tween()
	tw.tween_property(btn, "scale", Vector2(peak, peak), 0.07).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(btn, "scale", Vector2.ONE, 0.09).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	btn.set_meta("_anim_tw", tw)


static func _kill_meta_tween(ctrl: Control, key: String) -> void:
	if ctrl.has_meta(key):
		var old: Variant = ctrl.get_meta(key)
		if old is Tween and (old as Tween).is_valid():
			(old as Tween).kill()
		ctrl.remove_meta(key)


static func _circle_sb(bg: Color, bd: Color, rad: int, bw: int) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = bd
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(rad)
	return sb


static func _make_lbl(txt: String, pos: Vector2, sz: Vector2, fsz: int, align: int, col: Color) -> Label:
	var l: Label = Label.new()
	l.position = pos
	l.size = sz
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.text = txt
	l.add_theme_font_size_override("font_size", fsz)
	l.add_theme_color_override("font_color", col)
	return l


static func get_env_symbol(node: MapNode) -> String:
	if node.terrain_preset == "flooded_yard": return "水"
	if node.terrain_preset == "roof_waterpark": return "滑"
	if node.terrain_preset == "frozen_lake": return "冰"
	if FloodWeatherService.is_flood_hazard(node.env_hazard): return "涝"
	var hid: String = str(node.env_hazard.get("id", "clear"))
	if hid in ["lightning_blackout", "fog_lightning"]: return "雷"
	if hid in ["blizzard", "snow", "hail"] or node.terrain_preset == "ice_lanes": return "雪"
	if hid in ["fog", "light_fog"]: return "雾"
	if hid == "rainstorm": return "雨"
	if hid == "heatwave" or node.terrain_preset in ["lava_rift", "frost_basin"]: return "暑"
	if node.terrain_preset == "power_tiles": return "电"
	if node.terrain_preset == "sun_ruins": return "阳"
	if node.terrain_preset in ["graves", "cursed_crypt", "baiguling_ridge"]: return "墓"
	if node.terrain_preset == "chinese_garden": return "园"
	return "夜" if node.time_of_day == "night" else ("昏" if node.time_of_day == "dusk" else "")


static func get_type_icon(node_type: int) -> Texture2D:
	var files: Dictionary = {MapNode.NodeType.START: "node_start.png", MapNode.NodeType.BATTLE: "node_battle.png", MapNode.NodeType.ELITE: "node_elite.png", MapNode.NodeType.EVENT: "node_event.png", MapNode.NodeType.SHOP: "node_shop.png", MapNode.NodeType.TREASURE: "node_treasure.png", MapNode.NodeType.REST: "node_rest.png", MapNode.NodeType.BOSS: "node_boss.png"}
	return VisualAssets.get_texture(MapPathRenderer.STS_ICON_DIR + str(files.get(node_type, "node_battle.png")))


static func get_node_icon(node: MapNode, can_view: bool = true) -> Texture2D:
	if node == null: return get_type_icon(MapNode.NodeType.BATTLE)
	var water_icon: Texture2D = WaterMapIntelHelper.get_node_icon(node)
	if water_icon != null: return water_icon
	if node.node_type == MapNode.NodeType.EVENT and can_view:
		if node.event_id == "dave_slot_machine": return VisualAssets.get_texture("res://assets/ui/events/slot_machine_overlay.png")
		if node.event_id == "vase_breaker": return VisualAssets.get_texture("res://assets/ui/events/vase_mystery.png")
	return get_type_icon(int(node.node_type))
