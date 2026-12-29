extends RefCounted
class_name MapPathRenderer

## 《杀戮尖塔》式复古羊皮纸地图画布（圆形分级节点、贝塞尔连线、按需悬停预览）

const SMALL_SIZE := Vector2(48, 48)
const ELITE_SIZE := Vector2(56, 56)
const MAJOR_SIZE := Vector2(66, 66)
const MIN_COL_STEP := 112.0
const STS_ICON_DIR := "res://assets/ui/map_nodes/sts/"
const GOLD_SEL := Color(1.0, 0.86, 0.28, 1.0)


static func compute_canvas_size(map_data: Array, viewport_size: Vector2) -> Vector2:
	var cols := maxi(1, map_data.size() - 1)
	var min_w := (168.0 if PlatformProfile.is_mobile() else 148.0) + float(cols) * (136.0 if PlatformProfile.is_mobile() else MIN_COL_STEP)
	return Vector2(maxf(viewport_size.x, min_w), maxf(viewport_size.y, 440.0))


class _StsPathCanvas extends Control:
	var edges: Array[Dictionary] = []
	var visited_rings: Array[Dictionary] = []
	var available_halos: Array[Dictionary] = []
	var hard_rings: Array[Dictionary] = []
	var elite_rings: Array[Dictionary] = []
	var act_tint: Color = Color(0.55, 0.72, 0.38)

	func _draw() -> void:
		_draw_parchment_bg()
		for bucket in ["unreachable", "future_normal", "future_preview", "immediate_next", "traversed"]:
			for ed in edges:
				if str(ed.get("kind", "")) == bucket:
					_draw_edge(ed["pts"] as PackedVector2Array, bucket)
		for hr in hard_rings:
			draw_arc(hr["pos"] as Vector2, float(hr["rad"]) + 3.0, 0.0, TAU, 28, Color(0.84, 0.62, 0.24, float(hr["alpha"]) * 0.78), 1.8, true)
		for er in elite_rings:
			_draw_spiky_ring(er["pos"] as Vector2, float(er["rad"]), float(er["alpha"]))
		for ah in available_halos:
			var c: Vector2 = ah["pos"] as Vector2; var r: float = float(ah["rad"])
			draw_arc(c, r + 4.0, 0.0, TAU, 32, Color(1.0, 0.86, 0.28, 0.24), 7.0, true)
			draw_arc(c, r + 3.0, 0.0, TAU, 32, Color(1.0, 0.90, 0.36, 0.84), 2.2, true)
		for vr in visited_rings:
			draw_arc(vr["pos"] as Vector2, float(vr["rad"]) + 3.0, 0.14, TAU - 0.14, 28, Color(0.46, 0.90, 0.54, 0.76), 2.5, true)

	func _draw_parchment_bg() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0.11, 0.09, 0.06, 0.88), true)
		draw_rect(Rect2(0, 0, size.x, 18), Color(0.03, 0.02, 0.01, 0.34), true)
		draw_rect(Rect2(0, size.y - 20, size.x, 20), Color(0.03, 0.02, 0.01, 0.38), true)
		for row_i in range(3):
			var y0 := size.y * (0.24 + float(row_i) * 0.26)
			var pts := PackedVector2Array()
			for s in range(17):
				var fx := float(s) / 16.0
				pts.append(Vector2(fx * size.x, y0 + sin(fx * TAU * 1.5 + float(row_i) * 1.3) * 16.0))
			draw_polyline(pts, Color(act_tint.r, act_tint.g, act_tint.b, 0.06), 1.4, true)
		var inset := 14.0
		var box := PackedVector2Array([Vector2(inset, inset), Vector2(size.x - inset, inset), Vector2(size.x - inset, size.y - inset), Vector2(inset, size.y - inset), Vector2(inset, inset)])
		_draw_dashed(box, Color(0.68, 0.56, 0.34, 0.16), 1.2, 6.0, 8.0)

	func _draw_spiky_ring(c: Vector2, rad: float, alpha: float) -> void:
		var col := Color(0.95, 0.56, 0.18, alpha * 0.82)
		for i in range(10):
			var ang := float(i) * (TAU / 10.0)
			var p0 := c + Vector2(cos(ang), sin(ang)) * (rad + 2.0)
			var p1 := c + Vector2(cos(ang), sin(ang)) * (rad + 7.0)
			draw_line(p0, p1, col, 2.0, true)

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
				draw_polyline(pts, Color(0.42, 0.90, 1.0, 0.18), 6.0, true)
				_draw_dashed(pts, Color(0.56, 0.94, 1.0, 0.90), 2.8, 8.0, 5.0)
			"future_normal":
				_draw_dashed(pts, Color(0.78, 0.72, 0.60, 0.30), 1.8, 3.5, 6.5)
			_:
				_draw_dashed(pts, Color(0.46, 0.42, 0.36, 0.12), 1.2, 2.5, 8.0)

	func _draw_dashed(pts: PackedVector2Array, col: Color, width: float, dash_len: float, gap_len: float) -> void:
		var period := dash_len + gap_len; var acc := 0.0
		for i in range(pts.size() - 1):
			var a := pts[i]; var b := pts[i + 1]; var seg := a.distance_to(b)
			if seg <= 0.01: continue
			var dir := (b - a) / seg; var t := 0.0
			while t < seg:
				var phase := fmod(acc + t, period)
				if phase < dash_len:
					var take := minf(seg - t, dash_len - phase)
					draw_line(a + dir * t, a + dir * (t + take), col, width, true); t += take
				else:
					t += minf(seg - t, period - phase)
			acc += seg

	func _draw_arrow(pts: PackedVector2Array, col: Color, sz: float, frac: float) -> void:
		var idx := clampi(int(round(float(pts.size() - 1) * frac)), 1, pts.size() - 1)
		var tip := pts[idx]; var dir := (pts[idx] - pts[idx - 1]).normalized()
		if dir.length_squared() < 0.01: return
		var nrm := Vector2(-dir.y, dir.x)
		draw_colored_polygon(PackedVector2Array([tip + dir * (sz * 0.6), tip - dir * sz + nrm * (sz * 0.65), tip - dir * sz - nrm * (sz * 0.65)]), col)


static func get_node_size(node: MapNode) -> Vector2:
	var mobile := PlatformProfile.is_mobile()
	if node == null: return Vector2(64, 64) if mobile else SMALL_SIZE
	if node.node_type == MapNode.NodeType.BOSS or node.node_type == MapNode.NodeType.START: return Vector2(86, 86) if mobile else MAJOR_SIZE
	if node.node_type == MapNode.NodeType.ELITE: return Vector2(76, 76) if mobile else ELITE_SIZE
	return Vector2(64, 64) if mobile else SMALL_SIZE


static func compute_node_centers(map_data: Array, canvas_size: Vector2) -> Dictionary:
	var centers: Dictionary = {}
	if map_data.is_empty(): return centers
	var total_layers := map_data.size()
	var cw := maxf(canvas_size.x, 760.0); var ch := maxf(canvas_size.y, 440.0)
	var min_row := 99; var max_row := -99
	for layer in range(1, total_layers - 1):
		for node_v in map_data[layer]:
			var n := node_v as MapNode
			if n != null: min_row = mini(min_row, n.row); max_row = maxi(max_row, n.row)
	if min_row > max_row: min_row = 0; max_row = maxi(1, MapGenerator.NUM_LANES - 1)
	var row_span := maxf(1.0, float(max_row - min_row))
	var pad_x_l := 84.0 if PlatformProfile.is_mobile() else 66.0; var pad_x_r := 84.0 if PlatformProfile.is_mobile() else 74.0; var pad_y := 68.0 if PlatformProfile.is_mobile() else 62.0
	var step_x := (cw - pad_x_l - pad_x_r) / float(maxi(1, total_layers - 1))
	var usable_h := ch - pad_y * 2.0
	for layer in range(total_layers):
		for node_v in map_data[layer]:
			var n := node_v as MapNode
			var bx := pad_x_l + float(layer) * step_x
			var by := ch * 0.5 if (layer == 0 or layer == total_layers - 1) else (pad_y + ((float(n.row) - float(min_row)) / row_span) * usable_h)
			if layer > 0 and layer < total_layers - 1:
				var h := absi(n.node_id.hash())
				bx += float((h % 17) - 8)
				by = clampf(by + float(((h / 19) % 31) - 15), pad_y - 4.0, ch - pad_y + 4.0)
			centers[n] = Vector2(bx, by)
	return centers


static func render_paths(path_layer: Control, map_data: Array, centers: Dictionary, ctx: Dictionary) -> void:
	for c in path_layer.get_children():
		path_layer.remove_child(c); c.queue_free()
	var canvas := _StsPathCanvas.new()
	canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.act_tint = ctx.get("act_tint", Color(0.55, 0.72, 0.38)) as Color
	var cur: MapNode = ctx.get("current_node", null) as MapNode
	var hov: MapNode = ctx.get("hovered_node", null) as MapNode
	var has_hover := hov != null and ((ctx.get("reachable", {}) as Dictionary).has(hov) or hov == cur)
	var reach: Dictionary = ctx.get("reachable", {}) as Dictionary
	var down: Dictionary = ctx.get("downstream", {}) as Dictionary
	var history: Array = ctx.get("path_history", []) as Array
	for layer in range(map_data.size()):
		for nv in map_data[layer]:
			var n := nv as MapNode
			if n == null or not centers.has(n): continue
			var pos: Vector2 = centers[n] as Vector2; var rad := get_node_size(n).x * 0.5
			if n.node_type == MapNode.NodeType.ELITE:
				canvas.elite_rings.append({"pos": pos, "rad": rad, "alpha": 1.0 if (reach.has(n) or n.is_visited) else 0.35})
			elif n.is_hard_battle():
				canvas.hard_rings.append({"pos": pos, "rad": rad, "alpha": 1.0 if (reach.has(n) or n.is_visited) else 0.35})
			if n.is_available: canvas.available_halos.append({"pos": pos, "rad": rad})
			elif n.is_visited and n != cur: canvas.visited_rings.append({"pos": pos, "rad": rad})
	for layer in range(map_data.size() - 1):
		for nv in map_data[layer]:
			var src := nv as MapNode
			if src == null or not centers.has(src): continue
			for nxt in src.connected_nodes:
				var dst := nxt as MapNode
				if dst == null or not centers.has(dst): continue
				var pts := _sample_bezier(centers[src] as Vector2, centers[dst] as Vector2, get_node_size(src).x * 0.52, get_node_size(dst).x * 0.52)
				var kind := "unreachable"
				if _is_traversed(src, dst, history): kind = "traversed"
				elif src == cur and dst.is_available: kind = "immediate_next"
				elif has_hover and down.has(src) and down.has(dst) and reach.has(src) and reach.has(dst): kind = "future_preview"
				elif reach.has(src) and reach.has(dst): kind = "future_normal"
				canvas.edges.append({"pts": pts, "kind": kind})
	path_layer.add_child(canvas)


static func build_node_card(node: MapNode, center: Vector2, ctx: Dictionary) -> Button:
	var sz := get_node_size(node)
	var btn := Button.new()
	btn.size = sz; btn.custom_minimum_size = sz; btn.position = center - sz * 0.5; btn.flat = false
	btn.pivot_offset = sz * 0.5; VisualAssets.add_hover_pop(btn, 1.09)
	var cur := ctx.get("current_node", null) as MapNode
	var is_cur := (node == cur); var is_future := (ctx.get("reachable", {}) as Dictionary).has(node)
	var inspected := ctx.get("inspected_node", null) as MapNode
	var ftype := int(ctx.get("filter_type", -1))
	var filter_hit := (ftype == -1 or int(node.node_type) == ftype)
	var can_view := is_cur or node.is_visited or node.is_available
	var tc := node.get_type_color()

	var bg := Color(0.16, 0.28, 0.12, 0.96) if is_cur else (Color(0.24, 0.18, 0.08, 0.96) if node.is_available else (Color(0.14, 0.17, 0.14, 0.90) if node.is_visited else (Color(0.15, 0.12, 0.08, 0.88) if is_future else Color(0.10, 0.09, 0.07, 0.65))))
	var border := GOLD_SEL if ((ftype != -1 and filter_hit) or node.is_available or node == inspected) else (Color(0.55, 1.0, 0.62) if is_cur else (Color(0.46, 0.86, 0.52, 0.85) if node.is_visited else (tc * Color(0.88, 0.88, 0.88, 0.85) if is_future else Color(0.36, 0.32, 0.26, 0.45))))
	var bw := 3 if (node.is_available or is_cur or node == inspected or (ftype != -1 and filter_hit)) else 2
	var sb := _circle_sb(bg, border, int(sz.x * 0.5), bw)
	for st in ["normal", "pressed", "focus"]: btn.add_theme_stylebox_override(st, sb)
	btn.add_theme_stylebox_override("hover", _circle_sb(bg.lightened(0.12), GOLD_SEL, int(sz.x * 0.5), 3))

	var ico_sz := sz.x * (0.84 if PlatformProfile.is_mobile() else 0.74)
	var icon := TextureRect.new()
	icon.position = (sz - Vector2(ico_sz, ico_sz)) * 0.5; icon.size = Vector2(ico_sz, ico_sz)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE; icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; icon.texture = get_node_icon(node, can_view)
	icon.modulate = Color.WHITE if can_view else Color(0.90, 0.88, 0.82, 0.94)
	btn.add_child(icon)
	var badge_sz := 24.0 if PlatformProfile.is_mobile() else 18.0

	if (can_view or node.terrain_preset in ["flooded_yard", "roof_waterpark", "frozen_lake"]) and node.is_combat_node():
		var sym := _get_env_symbol(node)
		if sym != "":
			var mb := Panel.new(); mb.position = sz - Vector2.ONE * (badge_sz - 2.0); mb.size = Vector2.ONE * badge_sz
			mb.mouse_filter = Control.MOUSE_FILTER_IGNORE; mb.add_theme_stylebox_override("panel", _circle_sb(Color(0.12, 0.10, 0.06, 0.94), GOLD_SEL * Color(0.9, 0.9, 0.9, 0.8), int(badge_sz * 0.5), 1))
			mb.add_child(_make_lbl(sym, Vector2.ZERO, Vector2.ONE * badge_sz, 14 if PlatformProfile.is_mobile() else 10, HORIZONTAL_ALIGNMENT_CENTER, Color(1.0, 0.94, 0.68))); btn.add_child(mb)
	if node.is_visited and not is_cur:
		var ck := Panel.new(); ck.position = Vector2(sz.x - badge_sz + 2.0, -2.0); ck.size = Vector2.ONE * badge_sz
		ck.mouse_filter = Control.MOUSE_FILTER_IGNORE; ck.add_theme_stylebox_override("panel", _circle_sb(Color(0.16, 0.52, 0.18, 0.95), Color(0.58, 0.98, 0.56), int(badge_sz * 0.5), 1))
		ck.add_child(_make_lbl("✓", Vector2.ZERO, Vector2.ONE * badge_sz, 14 if PlatformProfile.is_mobile() else 11, HORIZONTAL_ALIGNMENT_CENTER, Color(1.0, 0.98, 0.90))); btn.add_child(ck)

	btn.tooltip_text = ""
	_apply_node_modulate(btn, node, ctx)
	return btn


static func apply_hover_dimming(node_buttons: Dictionary, ctx: Dictionary) -> void:
	for nv in node_buttons:
		var n := nv as MapNode; var b := node_buttons[nv] as Control
		if n != null and is_instance_valid(b): _apply_node_modulate(b, n, ctx)

static func _apply_node_modulate(btn: Control, node: MapNode, ctx: Dictionary) -> void:
	var cur := ctx.get("current_node", null) as MapNode; var hov := ctx.get("hovered_node", null) as MapNode
	var reach := ctx.get("reachable", {}) as Dictionary; var down := ctx.get("downstream", {}) as Dictionary
	var ftype := int(ctx.get("filter_type", -1))
	if ftype != -1:
		btn.modulate = Color.WHITE if int(node.node_type) == ftype else Color(0.54, 0.52, 0.48, 0.38); return
	if hov != null and (reach.has(hov) or hov == cur):
		btn.modulate = Color.WHITE if (node == cur or node.is_visited or node == hov or down.has(node)) else Color(0.60, 0.57, 0.52, 0.42); return
	btn.modulate = Color.WHITE if (reach.has(node) or node == cur) else (Color(0.92, 0.94, 0.90, 0.88) if node.is_visited else Color(0.58, 0.55, 0.50, 0.48))

static func _get_env_symbol(node: MapNode) -> String:
	if node.terrain_preset == "flooded_yard": return "水"
	if node.terrain_preset == "roof_waterpark": return "滑"
	if node.terrain_preset == "frozen_lake": return "冰"
	if FloodWeatherService.is_flood_hazard(node.env_hazard): return "涝"
	var hid := str(node.env_hazard.get("id", "clear"))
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

static func _circle_sb(bg: Color, bd: Color, rad: int, bw: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new(); sb.bg_color = bg; sb.border_color = bd
	sb.set_border_width_all(bw); sb.set_corner_radius_all(rad); return sb

static func get_type_icon(node_type: int) -> Texture2D:
	var files := {MapNode.NodeType.START: "node_start.png", MapNode.NodeType.BATTLE: "node_battle.png", MapNode.NodeType.ELITE: "node_elite.png", MapNode.NodeType.EVENT: "node_event.png", MapNode.NodeType.SHOP: "node_shop.png", MapNode.NodeType.TREASURE: "node_treasure.png", MapNode.NodeType.REST: "node_rest.png", MapNode.NodeType.BOSS: "node_boss.png"}
	return VisualAssets.get_texture(STS_ICON_DIR + str(files.get(node_type, "node_battle.png")))

static func get_node_icon(node: MapNode, can_view: bool = true) -> Texture2D:
	if node == null: return get_type_icon(MapNode.NodeType.BATTLE)
	var water_icon := WaterMapIntelHelper.get_node_icon(node)
	if water_icon != null: return water_icon
	if node.node_type == MapNode.NodeType.EVENT and can_view:
		if node.event_id == "dave_slot_machine": return VisualAssets.get_texture("res://assets/ui/events/slot_machine_overlay.png")
		if node.event_id == "vase_breaker": return VisualAssets.get_texture("res://assets/ui/events/vase_mystery.png")
	return get_type_icon(int(node.node_type))

static func _make_lbl(txt: String, pos: Vector2, sz: Vector2, fsz: int, align: int, col: Color) -> Label:
	var l := Label.new(); l.position = pos; l.size = sz; l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = align; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; l.text = txt
	l.add_theme_font_size_override("font_size", fsz); l.add_theme_color_override("font_color", col); return l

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
		if history[i] == a and history[i + 1] == b: return true
	return false
