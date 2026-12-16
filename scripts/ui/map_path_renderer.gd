extends RefCounted
class_name MapPathRenderer

## 《杀戮尖塔》式地图路径画布（已走实线/可选金虚线/后续浅虚线/偏离暗线 + 迷雾节点卡片）

const NODE_SIZE := Vector2(76, 78)
const BOSS_SIZE := Vector2(88, 90)
const STS_ICON_DIR := "res://assets/ui/map_nodes/sts/"


class _StsPathCanvas extends Control:
	var edges: Array[Dictionary] = []
	var visited_rings: Array[Vector2] = []

	func _draw() -> void:
		for c in visited_rings:
			draw_arc(c, 45.0, 0.16, TAU - 0.10, 28, Color(0.06, 0.14, 0.06, 0.85), 6.2, true)
			draw_arc(c, 45.0, 0.16, TAU - 0.10, 28, Color(0.48, 0.96, 0.56, 0.92), 3.0, true)
		for bucket in ["unreachable", "future_normal", "future_preview", "immediate_next", "traversed"]:
			for ed in edges:
				if str(ed.get("kind", "")) == bucket:
					_draw_edge(ed["pts"] as PackedVector2Array, bucket)

	func _draw_edge(pts: PackedVector2Array, kind: String) -> void:
		if pts.size() < 2:
			return
		match kind:
			"traversed":
				draw_polyline(pts, Color(0.32, 0.96, 0.48, 0.28), 10.0, true)
				draw_polyline(pts, Color(0.54, 1.0, 0.62, 0.98), 4.6, true)
				_draw_arrow(pts, Color(0.65, 1.0, 0.72, 0.98), 7.5, 0.68)
			"immediate_next":
				draw_polyline(pts, Color(1.0, 0.86, 0.22, 0.28), 9.0, true)
				_draw_dashed(pts, Color(1.0, 0.90, 0.26, 1.0), 4.2, 11.0, 6.0)
				_draw_arrow(pts, Color(1.0, 0.92, 0.30, 1.0), 8.5, 0.82)
			"future_preview":
				draw_polyline(pts, Color(0.36, 0.90, 1.0, 0.20), 6.5, true)
				_draw_dashed(pts, Color(0.56, 0.95, 1.0, 0.92), 3.2, 9.0, 5.5)
			"future_normal":
				_draw_dashed(pts, Color(0.92, 0.84, 0.64, 0.62), 2.5, 8.0, 6.5)
			_:
				_draw_dashed(pts, Color(0.46, 0.43, 0.39, 0.18), 1.6, 5.0, 8.0)

	func _draw_dashed(pts: PackedVector2Array, col: Color, width: float, dash_len: float, gap_len: float) -> void:
		var period := dash_len + gap_len
		var acc := 0.0
		for i in range(pts.size() - 1):
			var a := pts[i]; var b := pts[i + 1]
			var seg := a.distance_to(b)
			if seg <= 0.01:
				continue
			var dir := (b - a) / seg
			var t := 0.0
			while t < seg:
				var phase := fmod(acc + t, period)
				if phase < dash_len:
					var take := minf(seg - t, dash_len - phase)
					draw_line(a + dir * t, a + dir * (t + take), col, width, true)
					t += take
				else:
					t += minf(seg - t, period - phase)
			acc += seg

	func _draw_arrow(pts: PackedVector2Array, col: Color, sz: float, frac: float) -> void:
		var idx := clampi(int(round(float(pts.size() - 1) * frac)), 1, pts.size() - 1)
		var tip := pts[idx]
		var dir := (pts[idx] - pts[idx - 1]).normalized()
		if dir.length_squared() < 0.01:
			return
		var nrm := Vector2(-dir.y, dir.x)
		draw_colored_polygon(PackedVector2Array([tip + dir * (sz * 0.6), tip - dir * sz + nrm * (sz * 0.65), tip - dir * sz - nrm * (sz * 0.65)]), col)


static func compute_node_centers(map_data: Array, canvas_size: Vector2) -> Dictionary:
	var centers: Dictionary = {}
	if map_data.is_empty():
		return centers
	var total_layers := map_data.size()
	var cw := maxf(canvas_size.x, 760.0)
	var ch := maxf(canvas_size.y, 440.0)
	var min_row := 99; var max_row := -99
	for layer in range(1, total_layers - 1):
		for node_v in map_data[layer]:
			var n := node_v as MapNode
			if n != null:
				min_row = mini(min_row, n.row); max_row = maxi(max_row, n.row)
	if min_row > max_row:
		min_row = 0; max_row = maxi(1, MapGenerator.NUM_LANES - 1)
	var row_span := maxf(1.0, float(max_row - min_row))
	var pad_x_l := 52.0; var pad_x_r := 58.0; var pad_y := 52.0
	var step_x := (cw - pad_x_l - pad_x_r) / float(maxi(1, total_layers - 1))
	var usable_h := ch - pad_y * 2.0
	for layer in range(total_layers):
		for node_v in map_data[layer]:
			var n := node_v as MapNode
			var bx := pad_x_l + float(layer) * step_x
			var by := ch * 0.5 if (layer == 0 or layer == total_layers - 1) else (pad_y + ((float(n.row) - float(min_row)) / row_span) * usable_h)
			if layer > 0 and layer < total_layers - 1:
				var h := absi(n.node_id.hash())
				bx += float((h % 13) - 6)
				by = clampf(by + float(((h / 17) % 17) - 8), pad_y - 4.0, ch - pad_y + 4.0)
			centers[n] = Vector2(bx, by)
	return centers


static func render_paths(path_layer: Control, map_data: Array, centers: Dictionary, ctx: Dictionary) -> void:
	for c in path_layer.get_children():
		c.queue_free()
	var canvas := _StsPathCanvas.new()
	canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cur: MapNode = ctx.get("current_node", null) as MapNode
	var reach: Dictionary = ctx.get("reachable", {}) as Dictionary
	var down: Dictionary = ctx.get("downstream", {}) as Dictionary
	var history: Array = ctx.get("path_history", []) as Array
	for layer in range(map_data.size()):
		for nv in map_data[layer]:
			var n := nv as MapNode
			if n != null and n.is_visited and n != cur and centers.has(n):
				canvas.visited_rings.append(centers[n] as Vector2)
	for layer in range(map_data.size() - 1):
		for nv in map_data[layer]:
			var src := nv as MapNode
			if src == null or not centers.has(src):
				continue
			for nxt in src.connected_nodes:
				var dst := nxt as MapNode
				if dst == null or not centers.has(dst):
					continue
				var pts := _sample_bezier(centers[src] as Vector2, centers[dst] as Vector2, get_node_size(src).x * 0.44, get_node_size(dst).x * 0.44)
				var kind := "unreachable"
				if _is_traversed(src, dst, history): kind = "traversed"
				elif src == cur and dst.is_available: kind = "immediate_next"
				elif down.has(src) and down.has(dst) and reach.has(src) and reach.has(dst): kind = "future_preview"
				elif reach.has(src) and reach.has(dst): kind = "future_normal"
				canvas.edges.append({"pts": pts, "kind": kind})
	path_layer.add_child(canvas)


static func get_node_size(node: MapNode) -> Vector2:
	return BOSS_SIZE if (node != null and node.node_type == MapNode.NodeType.BOSS) else NODE_SIZE


static func build_node_card(node: MapNode, center: Vector2, ctx: Dictionary) -> Button:
	var sz := get_node_size(node)
	var btn := Button.new()
	btn.size = sz; btn.custom_minimum_size = sz; btn.position = center - sz * 0.5; btn.flat = false
	var is_cur: bool = (node == (ctx.get("current_node", null) as MapNode))
	var is_future := (ctx.get("reachable", {}) as Dictionary).has(node)
	var inspected: MapNode = ctx.get("inspected_node", null) as MapNode
	var ftype := int(ctx.get("filter_type", -1))
	var filter_hit := (ftype == -1 or int(node.node_type) == ftype)
	var can_view: bool = is_cur or node.is_visited or node.is_available

	var bg := Color(0.18, 0.30, 0.14, 0.98) if is_cur else (Color(0.26, 0.19, 0.08, 0.98) if node.is_available else (Color(0.14, 0.18, 0.14, 0.92) if node.is_visited else (Color(0.16, 0.13, 0.08, 0.92) if is_future else Color(0.10, 0.09, 0.08, 0.65))))
	var border := Color(1.0, 0.96, 0.40, 1.0) if (ftype != -1 and filter_hit) else (Color(0.55, 1.0, 0.62, 1.0) if is_cur else (Color(1.0, 0.88, 0.24, 1.0) if (node.is_available or node == inspected) else (Color(0.45, 0.86, 0.52, 0.95) if node.is_visited else (node.get_type_color() if is_future else Color(0.36, 0.33, 0.28, 0.50)))))
	var sb := VisualAssets.make_wood_panel_style(bg, border)
	sb.set_border_width_all(4 if (ftype != -1 and filter_hit) else (5 if is_cur else (3 if (node.is_available or node == inspected or node.is_visited) else 2)))
	for st in ["normal", "pressed", "focus"]:
		btn.add_theme_stylebox_override(st, sb)
	btn.add_theme_stylebox_override("hover", VisualAssets.make_wood_panel_style(bg.lightened(0.10), Color(1.0, 0.94, 0.38, 1.0)))

	var is_boss_n := (node.node_type == MapNode.NodeType.BOSS)
	var ico_sz := 58.0 if is_boss_n else 48.0
	var icon := TextureRect.new()
	icon.position = Vector2((sz.x - ico_sz) * 0.5, 6.0); icon.size = Vector2(ico_sz, ico_sz); icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture = get_node_icon(node, can_view)
	icon.modulate = Color.WHITE if can_view else Color(0.84, 0.82, 0.78, 0.88)
	btn.add_child(icon)
	if can_view and node.is_combat_node():
		btn.add_child(_make_lbl(node.get_short_env_tag(), Vector2(4, 2), Vector2(42, 15), 10, HORIZONTAL_ALIGNMENT_LEFT, Color(0.75, 0.92, 1.0) if node.time_of_day == "night" else Color(1.0, 0.90, 0.55)))

	var badge := Panel.new(); badge.position = Vector2(5, sz.y - 22.0); badge.size = Vector2(sz.x - 10.0, 18.0); badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var b_sb := StyleBoxFlat.new(); b_sb.bg_color = node.get_type_color().darkened(0.24); b_sb.set_corner_radius_all(4)
	badge.add_theme_stylebox_override("panel", b_sb)
	badge.add_child(_make_lbl(node.get_type_name(), Vector2.ZERO, badge.size, 11, HORIZONTAL_ALIGNMENT_CENTER, Color(1.0, 0.98, 0.92)))
	btn.add_child(badge)

	if is_cur or node.is_visited or node.is_available:
		var tag_t := "当前" if is_cur else ("✓" if node.is_visited else "★")
		var tag_c := Color(0.45, 1.0, 0.45) if (is_cur or node.is_visited) else Color(1.0, 0.90, 0.25)
		btn.add_child(_make_lbl(tag_t, Vector2(sz.x - 36.0, 2), Vector2(32, 15), 11 if is_cur else 13, HORIZONTAL_ALIGNMENT_RIGHT, tag_c))
	if not filter_hit:
		btn.modulate = Color(0.40, 0.40, 0.40, 0.34)
	elif not is_future and not node.is_visited and not is_cur:
		btn.modulate = Color(0.48, 0.46, 0.44, 0.42)
	return btn


static func get_type_icon(node_type: int) -> Texture2D:
	match node_type:
		MapNode.NodeType.START: return VisualAssets.get_texture(STS_ICON_DIR + "node_start.png")
		MapNode.NodeType.BATTLE: return VisualAssets.get_texture(STS_ICON_DIR + "node_battle.png")
		MapNode.NodeType.ELITE: return VisualAssets.get_texture(STS_ICON_DIR + "node_elite.png")
		MapNode.NodeType.EVENT: return VisualAssets.get_texture(STS_ICON_DIR + "node_event.png")
		MapNode.NodeType.SHOP: return VisualAssets.get_texture(STS_ICON_DIR + "node_shop.png")
		MapNode.NodeType.TREASURE: return VisualAssets.get_texture(STS_ICON_DIR + "node_treasure.png")
		MapNode.NodeType.REST: return VisualAssets.get_texture(STS_ICON_DIR + "node_rest.png")
		MapNode.NodeType.BOSS: return VisualAssets.get_texture(STS_ICON_DIR + "node_boss.png")
		_: return VisualAssets.get_texture(STS_ICON_DIR + "node_battle.png")


static func get_node_icon(node: MapNode, can_view: bool = true) -> Texture2D:
	if node == null:
		return get_type_icon(MapNode.NodeType.BATTLE)
	if node.node_type == MapNode.NodeType.EVENT and can_view:
		if node.event_id == "dave_slot_machine": return VisualAssets.get_texture("res://assets/ui/events/slot_machine_overlay.png")
		if node.event_id == "vase_breaker": return VisualAssets.get_texture("res://assets/ui/events/vase_mystery.png")
	return get_type_icon(int(node.node_type))


static func _make_lbl(txt: String, pos: Vector2, sz: Vector2, fsz: int, align: int, col: Color) -> Label:
	var l := Label.new(); l.position = pos; l.size = sz; l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = align; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; l.text = txt
	l.add_theme_font_size_override("font_size", fsz); l.add_theme_color_override("font_color", col)
	return l


static func _sample_bezier(p0: Vector2, p1: Vector2, hw0: float, hw1: float) -> PackedVector2Array:
	var s := p0 + Vector2(hw0, 0.0); var e := p1 - Vector2(hw1, 0.0)
	var mid_x := (s.x + e.x) * 0.5; var c1 := Vector2(mid_x, s.y); var c2 := Vector2(mid_x, e.y)
	var pts := PackedVector2Array()
	for i in range(19):
		var t := float(i) / 18.0; var u := 1.0 - t
		pts.append((u * u * u) * s + 3.0 * (u * u * t) * c1 + 3.0 * (u * t * t) * c2 + (t * t * t) * e)
	return pts


static func _is_traversed(a: MapNode, b: MapNode, history: Array) -> bool:
	for i in range(history.size() - 1):
		if history[i] == a and history[i + 1] == b:
			return true
	return false
