extends RefCounted
class_name AndroidUiAuditor

## Android 设备画板 UI 体检器（零 Autoload 静态依赖，严守 <=300 行）
## 检测：小字(<18px)、同级重叠、越界、侵入左侧安全区、单行文本截断

const SKIP_NAMES: Array[String] = ["Background", "WideBackdrop", "DimOverlay", "Vignette", "Dim", "SafeGuideDraw", "StageBackground", "AmbientSkyFx", "AmbientFgFx", "StartBannerOverlay", "LawnBg"]
const MICRO_GLYPHS: Array[String] = ["×", "+", "−", "-", "?", "★", "✓", "水", "胜", "败", "终", "☀", "♥", "ⓘ", "✕"]
const MAX_ISSUES_PER_SCREEN: int = 80


static func audit_viewport(root: Node, logical_size: Vector2, safe_margins: Dictionary, skip_world_controls: bool = false) -> Dictionary:
	var issues: Array[Dictionary] = []
	var stats: Dictionary = {"total_text_nodes": 0, "min_font_size": 999, "font_small_count": 0, "overlap_count": 0, "out_of_bounds_count": 0, "safe_area_count": 0, "text_clip_count": 0}
	var safe_left: float = float(safe_margins.get("left", 0.0))
	var screen_rect: Rect2 = Rect2(Vector2.ZERO, logical_size)
	if root != null:
		if skip_world_controls:
			var layers: Array[CanvasLayer] = []
			_collect_canvas_layers(root, layers)
			for cl: CanvasLayer in layers:
				if cl.visible and not (String(cl.name) in SKIP_NAMES):
					_walk_node(cl, cl, logical_size, screen_rect, safe_left, issues, stats)
		else:
			_walk_node(root, root, logical_size, screen_rect, safe_left, issues, stats)
	if int(stats["min_font_size"]) == 999:
		stats["min_font_size"] = 0
	issues.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa: int = 0 if str(a.get("severity", "")) == "error" else 1
		var sb: int = 0 if str(b.get("severity", "")) == "error" else 1
		return sa < sb if sa != sb else str(a.get("type", "")) < str(b.get("type", ""))
	)
	var trimmed: Array[Dictionary] = []
	for i: int in range(mini(issues.size(), MAX_ISSUES_PER_SCREEN)):
		trimmed.append(issues[i])
	stats["issue_count"] = issues.size()
	return {"summary": stats, "issues": trimmed}


static func _collect_canvas_layers(node: Node, out: Array[CanvasLayer]) -> void:
	for ch: Node in node.get_children():
		if ch == null or not is_instance_valid(ch) or ch.is_queued_for_deletion():
			continue
		if ch is CanvasLayer:
			out.append(ch as CanvasLayer)
		else:
			_collect_canvas_layers(ch, out)


static func _walk_node(cur: Node, scope_root: Node, logical_size: Vector2, screen_rect: Rect2, safe_left: float, issues: Array[Dictionary], stats: Dictionary) -> void:
	if cur == null or not is_instance_valid(cur) or cur.is_queued_for_deletion():
		return
	var cname: String = String(cur.name)
	if cname in SKIP_NAMES:
		return
	if cur is CanvasLayer and cur != scope_root:
		var cl: CanvasLayer = cur as CanvasLayer
		if not cl.visible:
			return
		scope_root = cl

	if cur is Control:
		var ctrl: Control = cur as Control
		if not ctrl.is_visible_in_tree():
			return
		var unclipped: Rect2 = _global_rect_of(ctrl)
		if unclipped.size.x > 1.0 and unclipped.size.y > 1.0:
			var clipped_info: Dictionary = _apply_clip_ancestors(ctrl, unclipped, scope_root)
			var is_clipped_out: bool = bool(clipped_info["clipped_out"])
			var is_inside_scroll: bool = bool(clipped_info["in_scroll"])
			var vis_rect: Rect2 = clipped_info["rect"] as Rect2
			if not is_clipped_out:
				_audit_single_control(ctrl, scope_root, logical_size, screen_rect, safe_left, unclipped, vis_rect, is_inside_scroll, issues, stats)
				_audit_children_overlaps(ctrl, scope_root, issues, stats)

	for ch: Node in cur.get_children():
		_walk_node(ch, scope_root, logical_size, screen_rect, safe_left, issues, stats)


static func _global_rect_of(ctrl: Control) -> Rect2:
	var xf: Transform2D = ctrl.get_global_transform_with_canvas()
	var sz: Vector2 = ctrl.size
	var p0: Vector2 = xf * Vector2.ZERO
	var p1: Vector2 = xf * Vector2(sz.x, 0.0)
	var p2: Vector2 = xf * Vector2(0.0, sz.y)
	var p3: Vector2 = xf * sz
	var min_x: float = minf(minf(p0.x, p1.x), minf(p2.x, p3.x))
	var max_x: float = maxf(maxf(p0.x, p1.x), maxf(p2.x, p3.x))
	var min_y: float = minf(minf(p0.y, p1.y), minf(p2.y, p3.y))
	var max_y: float = maxf(maxf(p0.y, p1.y), maxf(p2.y, p3.y))
	return Rect2(min_x, min_y, max_x - min_x, max_y - min_y)


static func _apply_clip_ancestors(ctrl: Control, rect: Rect2, scope_root: Node) -> Dictionary:
	var cur_rect: Rect2 = rect
	var in_scroll: bool = false
	var p: Node = ctrl.get_parent()
	while p != null and p != scope_root:
		if p is ScrollContainer:
			in_scroll = true
		if p is Control:
			var pc: Control = p as Control
			if pc.clip_contents:
				var p_rect: Rect2 = _global_rect_of(pc)
				cur_rect = cur_rect.intersection(p_rect)
				if cur_rect.size.x < 4.0 or cur_rect.size.y < 4.0:
					return {"clipped_out": true, "in_scroll": in_scroll, "rect": Rect2()}
		p = p.get_parent()
	return {"clipped_out": false, "in_scroll": in_scroll, "rect": cur_rect}


static func _audit_single_control(ctrl: Control, scope_root: Node, logical_size: Vector2, screen_rect: Rect2, safe_left: float, unclipped: Rect2, vis_rect: Rect2, in_scroll: bool, issues: Array[Dictionary], stats: Dictionary) -> void:
	var text: String = _get_control_text(ctrl)
	var has_text: bool = text != ""
	var is_interactive: bool = (ctrl is Button) or (ctrl is HSlider) or (ctrl is CheckBox) or (ctrl is LineEdit)
	var is_text_node: bool = (ctrl is Label) or (ctrl is RichTextLabel) or (ctrl is Button)
	var path_str: String = _short_path(scope_root, ctrl)

	# 1. Font size check
	if is_text_node and has_text:
		var fsz: int = _get_font_size(ctrl)
		var is_micro: bool = (text.length() <= 2 and (text in MICRO_GLYPHS))
		if not is_micro and fsz > 0:
			stats["total_text_nodes"] = int(stats["total_text_nodes"]) + 1
			if fsz < int(stats["min_font_size"]):
				stats["min_font_size"] = fsz
			if fsz < 18:
				stats["font_small_count"] = int(stats["font_small_count"]) + 1
				var sev: String = "error" if fsz < 15 else "warn"
				issues.append({
					"type": "font_small",
					"severity": sev,
					"message": "字号偏小 (%dpx < 18px)" % fsz,
					"node_path": path_str,
					"text": text.left(28),
					"font_size": fsz,
					"rect": _pack_rect(vis_rect),
				})

	# 2. Out of bounds check (skip legitimately scrolled children)
	if not in_scroll and (is_interactive or (is_text_node and has_text)):
		var pad: float = 2.5
		if unclipped.position.x < screen_rect.position.x - pad \
		or unclipped.position.y < screen_rect.position.y - pad \
		or unclipped.end.x > screen_rect.end.x + pad \
		or unclipped.end.y > screen_rect.end.y + pad:
			stats["out_of_bounds_count"] = int(stats["out_of_bounds_count"]) + 1
			issues.append({
				"type": "out_of_bounds",
				"severity": "error",
				"message": "控件越界 [%.0f,%.0f ~ %.0f,%.0f]" % [unclipped.position.x, unclipped.position.y, unclipped.end.x, unclipped.end.y],
				"node_path": path_str,
				"text": text.left(28),
				"rect": _pack_rect(vis_rect),
			})

	# 3. Left punch-hole safe area check
	if safe_left > 0.0 and (is_interactive or (is_text_node and has_text)):
		if vis_rect.size.x <= logical_size.x * 0.9 and vis_rect.position.x < safe_left - 2.0:
			stats["safe_area_count"] = int(stats["safe_area_count"]) + 1
			issues.append({
				"type": "safe_area",
				"severity": "warn",
				"message": "侵入左侧挖孔安全区 (x=%.0f < %.0f)" % [vis_rect.position.x, safe_left],
				"node_path": path_str,
				"text": text.left(28),
				"rect": _pack_rect(vis_rect),
			})

	# 4. Single-line text clip check
	if has_text and text.length() >= 2 and ctrl.size.x > 10.0 and not (ctrl is RichTextLabel):
		var is_single_line: bool = false
		if ctrl is Label:
			is_single_line = ((ctrl as Label).autowrap_mode == TextServer.AUTOWRAP_OFF) and (not ("\n" in text))
		elif ctrl is Button:
			is_single_line = (not ("\n" in text))
		if is_single_line:
			var min_w: float = ctrl.get_combined_minimum_size().x
			if min_w > ctrl.size.x + 6.0:
				stats["text_clip_count"] = int(stats["text_clip_count"]) + 1
				issues.append({
					"type": "text_clip",
					"severity": "warn",
					"message": "文本可能截断 (需宽 %.0f > 实宽 %.0f)" % [min_w, ctrl.size.x],
					"node_path": path_str,
					"text": text.left(28),
					"rect": _pack_rect(vis_rect),
				})


static func _audit_children_overlaps(parent: Control, scope_root: Node, issues: Array[Dictionary], stats: Dictionary) -> void:
	var is_layout: bool = (parent is HBoxContainer) or (parent is VBoxContainer) or (parent is GridContainer)
	var kids: Array[Control] = []
	for ch: Node in parent.get_children():
		if ch is Control and (ch as Control).is_visible_in_tree():
			var kc: Control = ch as Control
			if kc.size.x > 1.0 and kc.size.y > 1.0:
				kids.append(kc)
	if kids.size() < 2:
		return

	if is_layout:
		for i: int in range(kids.size()):
			var ri: Rect2 = _global_rect_of(kids[i])
			for j: int in range(i + 1, kids.size()):
				var rj: Rect2 = _global_rect_of(kids[j])
				var inter: Rect2 = ri.intersection(rj)
				if inter.size.x > 3.0 and inter.size.y > 3.0:
					stats["overlap_count"] = int(stats["overlap_count"]) + 1
					issues.append({
						"type": "overlap",
						"severity": "error",
						"message": "容器子项重叠 (%s vs %s)" % [String(kids[i].name), String(kids[j].name)],
						"node_path": _short_path(scope_root, parent),
						"text": _get_control_text(kids[i]).left(16),
						"rect": _pack_rect(inter),
					})
	else:
		var txt_kids: Array[Control] = []
		for kc: Control in kids:
			if (kc is Label or kc is Button) and _get_control_text(kc) != "":
				txt_kids.append(kc)
		for i: int in range(txt_kids.size()):
			var ri: Rect2 = _global_rect_of(txt_kids[i])
			for j: int in range(i + 1, txt_kids.size()):
				if not ((txt_kids[i] is Label) or (txt_kids[j] is Label)):
					continue
				var rj: Rect2 = _global_rect_of(txt_kids[j])
				var inter: Rect2 = ri.intersection(rj)
				if inter.size.x > 3.0 and inter.size.y > 3.0:
					stats["overlap_count"] = int(stats["overlap_count"]) + 1
					issues.append({
						"type": "overlap",
						"severity": "error",
						"message": "同级文字重叠 (%s vs %s)" % [String(txt_kids[i].name), String(txt_kids[j].name)],
						"node_path": _short_path(scope_root, parent),
						"text": (_get_control_text(txt_kids[i]) + " / " + _get_control_text(txt_kids[j])).left(28),
						"rect": _pack_rect(inter),
					})


static func _get_control_text(ctrl: Control) -> String:
	if ctrl is Label:
		return (ctrl as Label).text.strip_edges()
	if ctrl is Button:
		return (ctrl as Button).text.strip_edges()
	if ctrl is RichTextLabel:
		return (ctrl as RichTextLabel).get_parsed_text().strip_edges()
	return ""


static func _get_font_size(ctrl: Control) -> int:
	if ctrl is RichTextLabel:
		return (ctrl as RichTextLabel).get_theme_font_size("normal_font_size")
	return ctrl.get_theme_font_size("font_size")


static func _short_path(scope_root: Node, ctrl: Control) -> String:
	if ctrl == scope_root:
		return String(ctrl.name)
	var rel: String = String(scope_root.get_path_to(ctrl))
	if rel.length() > 64:
		return "..." + rel.right(61)
	return rel


static func _pack_rect(r: Rect2) -> Array:
	return [snappedf(r.position.x, 0.5), snappedf(r.position.y, 0.5), snappedf(r.size.x, 0.5), snappedf(r.size.y, 0.5)]
