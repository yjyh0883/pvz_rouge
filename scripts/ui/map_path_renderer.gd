extends RefCounted
class_name MapPathRenderer

## 《杀戮尖塔》式复古羊皮纸地图画布（原地复用画布与节点、分级圆节点、贝塞尔连线与分支走廊高亮）

const SMALL_SIZE: Vector2 = Vector2(48, 48)
const ELITE_SIZE: Vector2 = Vector2(56, 56)
const MAJOR_SIZE: Vector2 = Vector2(66, 66)
const MIN_COL_STEP: float = 112.0
const STS_ICON_DIR: String = "res://assets/ui/map_nodes/sts/"
const GOLD_SEL: Color = Color(1.0, 0.86, 0.28, 1.0)
const SCOUT_CYAN: Color = Color(0.68, 0.96, 1.0, 1.0)


static func compute_canvas_size(map_data: Array, viewport_size: Vector2) -> Vector2:
	var cols: int = maxi(1, map_data.size() - 1)
	var min_w: float = (168.0 if PlatformProfile.is_mobile() else 148.0) + float(cols) * (136.0 if PlatformProfile.is_mobile() else MIN_COL_STEP)
	return Vector2(maxf(viewport_size.x, min_w), maxf(viewport_size.y, 440.0))


class _StsPathCanvas extends Control:
	var edges: Array[Dictionary] = []
	var visited_rings: Array[Dictionary] = []
	var available_halos: Array[Dictionary] = []
	var hard_rings: Array[Dictionary] = []
	var elite_rings: Array[Dictionary] = []
	var pinned_ring: Dictionary = {}
	var scout_ring: Dictionary = {}
	var act_tint: Color = Color(0.55, 0.72, 0.38)

	func _draw() -> void:
		_draw_parchment_bg()
		for bucket: String in ["unreachable", "future_normal", "future_preview", "immediate_next", "traversed"]:
			for ed: Dictionary in edges:
				if str(ed.get("kind", "")) == bucket:
					_draw_edge(ed["pts"] as PackedVector2Array, bucket)
		for hr: Dictionary in hard_rings:
			draw_arc(hr["pos"] as Vector2, float(hr["rad"]) + 3.0, 0.0, TAU, 28, Color(0.84, 0.62, 0.24, float(hr["alpha"]) * 0.78), 1.8, true)
		for er: Dictionary in elite_rings:
			_draw_spiky_ring(er["pos"] as Vector2, float(er["rad"]), float(er["alpha"]))
		for ah: Dictionary in available_halos:
			var c: Vector2 = ah["pos"] as Vector2
			var r: float = float(ah["rad"])
			draw_arc(c, r + 4.0, 0.0, TAU, 32, Color(1.0, 0.86, 0.28, 0.22), 6.0, true)
			draw_arc(c, r + 3.0, 0.0, TAU, 32, Color(1.0, 0.90, 0.36, 0.82), 2.2, true)
		for vr: Dictionary in visited_rings:
			draw_arc(vr["pos"] as Vector2, float(vr["rad"]) + 3.0, 0.14, TAU - 0.14, 28, Color(0.46, 0.90, 0.54, 0.76), 2.5, true)
		if not pinned_ring.is_empty():
			var pc: Vector2 = pinned_ring["pos"] as Vector2
			var pr: float = float(pinned_ring["rad"])
			draw_arc(pc, pr + 6.5, 0.0, TAU, 36, Color(1.0, 0.88, 0.32, 0.32), 6.0, true)
			draw_arc(pc, pr + 5.5, 0.0, TAU, 36, GOLD_SEL, 3.0, true)
		if not scout_ring.is_empty():
			var sc_p: Vector2 = scout_ring["pos"] as Vector2
			var sr: float = float(scout_ring["rad"])
			draw_arc(sc_p, sr + 6.5, 0.0, TAU, 36, Color(0.56, 0.94, 1.0, 0.28), 6.5, true)
			draw_arc(sc_p, sr + 5.5, 0.0, TAU, 36, SCOUT_CYAN, 2.8, true)

	func _draw_parchment_bg() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.11, 0.09, 0.06, 0.88), true)
		draw_rect(Rect2(0, 0, size.x, 18), Color(0.03, 0.02, 0.01, 0.34), true)
		draw_rect(Rect2(0, size.y - 20, size.x, 20), Color(0.03, 0.02, 0.01, 0.38), true)
		for row_i: int in range(3):
			var y0: float = size.y * (0.24 + float(row_i) * 0.26)
			var pts: PackedVector2Array = PackedVector2Array()
			for s: int in range(17):
				var fx: float = float(s) / 16.0
				pts.append(Vector2(fx * size.x, y0 + sin(fx * TAU * 1.5 + float(row_i) * 1.3) * 16.0))
			draw_polyline(pts, Color(act_tint.r, act_tint.g, act_tint.b, 0.06), 1.4, true)
		var inset: float = 14.0
		var box: PackedVector2Array = PackedVector2Array([Vector2(inset, inset), Vector2(size.x - inset, inset), Vector2(size.x - inset, size.y - inset), Vector2(inset, size.y - inset), Vector2(inset, inset)])
		_draw_dashed(box, Color(0.68, 0.56, 0.34, 0.16), 1.2, 6.0, 8.0)

	func _draw_spiky_ring(c: Vector2, rad: float, alpha: float) -> void:
		var col: Color = Color(0.95, 0.56, 0.18, alpha * 0.82)
		for i: int in range(10):
			var ang: float = float(i) * (TAU / 10.0)
			draw_line(c + Vector2(cos(ang), sin(ang)) * (rad + 2.0), c + Vector2(cos(ang), sin(ang)) * (rad + 7.0), col, 2.0, true)

	func _draw_edge(pts: PackedVector2Array, kind: String) -> void:
		if pts.size() < 2: return
		match kind:
			"traversed":
				draw_polyline(pts, Color(0.32, 0.86, 0.44, 0.22), 7.5, true)
				draw_polyline(pts, Color(0.46, 0.90, 0.54, 0.92), 3.6, true)
				_draw_arrow(pts, Color(0.58, 0.96, 0.64, 0.94), 6.5, 0.70)
			"immediate_next":
				draw_polyline(pts, Color(1.0, 0.86, 0.24, 0.24), 8.5, true)
				_draw_dashed(pts, Color(1.0, 0.88, 0.28, 1.0), 3.8, 9.0, 5.0)
				_draw_arrow(pts, Color(1.0, 0.92, 0.32, 1.0), 7.5, 0.80)
			"future_preview":
				draw_polyline(pts, Color(0.42, 0.90, 1.0, 0.20), 6.2, true)
				_draw_dashed(pts, Color(0.56, 0.94, 1.0, 0.92), 2.9, 8.0, 5.0)
			"future_normal":
				_draw_dashed(pts, Color(0.78, 0.72, 0.60, 0.30), 1.8, 3.5, 6.5)
			_:
				_draw_dashed(pts, Color(0.46, 0.42, 0.36, 0.12), 1.2, 2.5, 8.0)

	func _draw_dashed(pts: PackedVector2Array, col: Color, width: float, dash_len: float, gap_len: float) -> void:
		var period: float = dash_len + gap_len
		var acc: float = 0.0
		for i: int in range(pts.size() - 1):
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var seg: float = a.distance_to(b)
			if seg <= 0.01: continue
			var dir: Vector2 = (b - a) / seg
			var t: float = 0.0
			while t < seg:
				var phase: float = fmod(acc + t, period)
				if phase < dash_len:
					var take: float = minf(seg - t, dash_len - phase)
					draw_line(a + dir * t, a + dir * (t + take), col, width, true)
					t += take
				else:
					t += minf(seg - t, period - phase)
			acc += seg

	func _draw_arrow(pts: PackedVector2Array, col: Color, sz: float, frac: float) -> void:
		var idx: int = clampi(int(round(float(pts.size() - 1) * frac)), 1, pts.size() - 1)
		var tip: Vector2 = pts[idx]
		var dir: Vector2 = (pts[idx] - pts[idx - 1]).normalized()
		if dir.length_squared() < 0.01: return
		var nrm: Vector2 = Vector2(-dir.y, dir.x)
		draw_colored_polygon(PackedVector2Array([tip + dir * (sz * 0.6), tip - dir * sz + nrm * (sz * 0.65), tip - dir * sz - nrm * (sz * 0.65)]), col)


static func get_node_size(node: MapNode) -> Vector2:
	var mobile: bool = PlatformProfile.is_mobile()
	if node == null: return Vector2(64, 64) if mobile else SMALL_SIZE
	if node.node_type == MapNode.NodeType.BOSS or node.node_type == MapNode.NodeType.START:
		return Vector2(86, 86) if mobile else MAJOR_SIZE
	if node.node_type == MapNode.NodeType.ELITE:
		return Vector2(76, 76) if mobile else ELITE_SIZE
	return Vector2(64, 64) if mobile else SMALL_SIZE


static func compute_node_centers(map_data: Array, canvas_size: Vector2) -> Dictionary:
	var centers: Dictionary = {}
	if map_data.is_empty(): return centers
	var total_layers: int = map_data.size()
	var cw: float = maxf(canvas_size.x, 760.0)
	var ch: float = maxf(canvas_size.y, 440.0)
	var min_row: int = 99
	var max_row: int = -99
	for layer: int in range(1, total_layers - 1):
		for node_v in (map_data[layer] as Array):
			var n: MapNode = node_v as MapNode
			if n != null:
				min_row = mini(min_row, n.row)
				max_row = maxi(max_row, n.row)
	if min_row > max_row:
		min_row = 0
		max_row = maxi(1, MapGenerator.NUM_LANES - 1)
	var row_span: float = maxf(1.0, float(max_row - min_row))
	var mobile: bool = PlatformProfile.is_mobile()
	var pad_x_l: float = 84.0 if mobile else 66.0
	var pad_x_r: float = 84.0 if mobile else 74.0
	# 顶部预留 46px 干净区以避让条件导航与筛选按钮（含最大节点半径 38px + 抖动余量）。
	var pad_y: float = 84.0 if mobile else 62.0
	var step_x: float = (cw - pad_x_l - pad_x_r) / float(maxi(1, total_layers - 1))
	var usable_h: float = ch - pad_y * 2.0
	var jitter_y: int = 12 if mobile else 15
	for layer: int in range(total_layers):
		for node_v in (map_data[layer] as Array):
			var n: MapNode = node_v as MapNode
			var bx: float = pad_x_l + float(layer) * step_x
			var by: float = ch * 0.5 if (layer == 0 or layer == total_layers - 1) else (pad_y + ((float(n.row) - float(min_row)) / row_span) * usable_h)
			if layer > 0 and layer < total_layers - 1:
				var h: int = absi(n.node_id.hash())
				bx += float((h % 17) - 8)
				var jy: float = float(((h / 19) % (jitter_y * 2 + 1)) - jitter_y)
				by = clampf(by + jy, pad_y - 4.0, ch - pad_y + 4.0)
			centers[n] = Vector2(bx, by)
	return centers


static func render_paths(path_layer: Control, map_data: Array, centers: Dictionary, ctx: Dictionary) -> void:
	if path_layer == null:
		return
	var canvas: _StsPathCanvas = path_layer.get_node_or_null("StsPathCanvas") as _StsPathCanvas
	if canvas == null:
		for c: Node in path_layer.get_children():
			path_layer.remove_child(c); c.queue_free()
		canvas = _StsPathCanvas.new()
		canvas.name = "StsPathCanvas"
		canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
		canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
		path_layer.add_child(canvas)
	canvas.edges.clear()
	canvas.visited_rings.clear()
	canvas.available_halos.clear()
	canvas.hard_rings.clear()
	canvas.elite_rings.clear()
	canvas.pinned_ring = {}
	canvas.scout_ring = {}
	canvas.act_tint = ctx.get("act_tint", Color(0.55, 0.72, 0.38)) as Color

	var cur: MapNode = ctx.get("current_node", null) as MapNode
	var pinned: MapNode = ctx.get("pinned_node", null) as MapNode
	var preview: MapNode = ctx.get("preview_node", null) as MapNode
	var has_corridor: bool = bool(ctx.get("has_corridor", false))
	var use_scout_edges: bool = bool(ctx.get("use_scout_corridor", false))
	var reach: Dictionary = ctx.get("reachable", {}) as Dictionary
	var prefix: Dictionary = ctx.get("prefix", {}) as Dictionary
	var down: Dictionary = ctx.get("downstream", {}) as Dictionary
	var history: Array = ctx.get("path_history", []) as Array

	for layer: int in range(map_data.size()):
		for nv in (map_data[layer] as Array):
			var n: MapNode = nv as MapNode
			if n == null or not centers.has(n): continue
			var pos: Vector2 = centers[n] as Vector2
			var rad: float = get_node_size(n).x * 0.5
			if n.node_type == MapNode.NodeType.ELITE:
				canvas.elite_rings.append({"pos": pos, "rad": rad, "alpha": 1.0 if (reach.has(n) or n.is_visited) else 0.35})
			elif n.is_hard_battle():
				canvas.hard_rings.append({"pos": pos, "rad": rad, "alpha": 1.0 if (reach.has(n) or n.is_visited) else 0.35})
			if n.is_available: canvas.available_halos.append({"pos": pos, "rad": rad})
			elif n.is_visited and n != cur: canvas.visited_rings.append({"pos": pos, "rad": rad})
			if n == pinned: canvas.pinned_ring = {"pos": pos, "rad": rad}
			if n == preview: canvas.scout_ring = {"pos": pos, "rad": rad}

	for layer: int in range(map_data.size() - 1):
		for nv in (map_data[layer] as Array):
			var src: MapNode = nv as MapNode
			if src == null or not centers.has(src): continue
			for nxt in src.connected_nodes:
				var dst: MapNode = nxt as MapNode
				if dst == null or not centers.has(dst): continue
				var pts: PackedVector2Array = _sample_bezier(centers[src] as Vector2, centers[dst] as Vector2, get_node_size(src).x * 0.52, get_node_size(dst).x * 0.52)
				var kind: String = "unreachable"
				if _is_traversed(src, dst, history):
					kind = "traversed"
				elif use_scout_edges and reach.has(src) and reach.has(dst) and ((prefix.has(src) and prefix.has(dst)) or (down.has(src) and down.has(dst))):
					kind = "future_preview"
				elif src == cur and dst.is_available:
					kind = "immediate_next"
				elif has_corridor and down.has(src) and down.has(dst) and reach.has(src) and reach.has(dst):
					kind = "future_preview"
				elif reach.has(src) and reach.has(dst):
					kind = "future_normal"
				canvas.edges.append({"pts": pts, "kind": kind})
	canvas.queue_redraw()


static func build_node_card(node: MapNode, center: Vector2, ctx: Dictionary) -> Button:
	return MapNodeVisualHelper.build_node_card(node, center, ctx)


static func apply_hover_dimming(node_buttons: Dictionary, ctx: Dictionary) -> void:
	for nv in node_buttons:
		var n: MapNode = nv as MapNode
		var b: Button = node_buttons[nv] as Button
		if n != null and is_instance_valid(b):
			MapNodeVisualHelper.update_node_card(b, n, ctx)


static func get_env_symbol(node: MapNode) -> String:
	return MapNodeVisualHelper.get_env_symbol(node)


static func get_type_icon(node_type: int) -> Texture2D:
	return MapNodeVisualHelper.get_type_icon(node_type)


static func get_node_icon(node: MapNode, can_view: bool = true) -> Texture2D:
	return MapNodeVisualHelper.get_node_icon(node, can_view)


static func _sample_bezier(p0: Vector2, p1: Vector2, hw0: float, hw1: float) -> PackedVector2Array:
	var s: Vector2 = p0 + Vector2(hw0, 0.0)
	var e: Vector2 = p1 - Vector2(hw1, 0.0)
	var mid_x: float = (s.x + e.x) * 0.5
	var c1: Vector2 = Vector2(mid_x, s.y)
	var c2: Vector2 = Vector2(mid_x, e.y)
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(19):
		var t: float = float(i) / 18.0
		var u: float = 1.0 - t
		pts.append((u * u * u) * s + 3.0 * (u * u * t) * c1 + 3.0 * (u * t * t) * c2 + (t * t * t) * e)
	return pts


static func _is_traversed(a: MapNode, b: MapNode, history: Array) -> bool:
	for i: int in range(history.size() - 1):
		if history[i] == a and history[i + 1] == b: return true
	return false
