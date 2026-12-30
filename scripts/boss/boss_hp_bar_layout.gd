extends RefCounted
class_name BossHpBarLayout

## 首领细血槽双端白栅栏几何布局与右路边缘竖向石柱回退（零 Autoload 静态引用）
## - 移动端：顶部白栅栏居中单轨细槽（y=4, h=40, w=32%~36%屏宽）
## - PC 端：顶部卡盘与红心牌之间白栅栏空档（y=10, h=40）；空档过窄（如12卡）自动退至右路外缘竖向石柱

const SLIM_PANEL_H: float = 40.0
const MOBILE_SLIM_PANEL_H: float = 54.0
const V_PILLAR_W: float = 34.0
const V_PILLAR_H: float = 240.0
const V_TRACK_W: float = 16.0
const V_TRACK_H: float = 152.0

static var _next_order: int = 1


static func assign_spawn_order(bar: Node) -> int:
	if bar == null:
		return 0
	if bar.has_meta("_boss_bar_order"):
		return int(bar.get_meta("_boss_bar_order"))
	var ord_id: int = _next_order
	_next_order += 1
	bar.set_meta("_boss_bar_order", ord_id)
	return ord_id


static func _bar_order(bar: Node) -> int:
	return int(bar.get_meta("_boss_bar_order", 0)) if bar != null else 0


static func _sort_bars(bars: Array[Node]) -> void:
	bars.sort_custom(func(a: Node, b: Node) -> bool:
		var oa: int = _bar_order(a)
		var ob: int = _bar_order(b)
		if oa != ob:
			return oa < ob
		return a.get_instance_id() < b.get_instance_id()
	)


static func _is_bar_live(bar: Node, require_visible: bool) -> bool:
	if bar == null or not is_instance_valid(bar) or bar.is_queued_for_deletion():
		return false
	if bool(bar.get("_exiting")):
		return false
	var zb: Node = bar.get("boss") as Node
	if zb == null or not is_instance_valid(zb) or not bool(zb.get("is_active")):
		return false
	if require_visible:
		var panel: CanvasItem = bar.get("_panel") as CanvasItem
		if panel == null or not panel.visible:
			return false
	return true


static func get_active_bars(tree: SceneTree) -> Array[Node]:
	var out: Array[Node] = []
	if tree == null:
		return out
	for bv: Variant in tree.get_nodes_in_group(BossHpBarStyle.BAR_GROUP):
		var bar: Node = bv as Node
		if _is_bar_live(bar, true):
			out.append(bar)
	_sort_bars(out)
	return out


static func _resolve_slot(bar: Node, tree: SceneTree) -> Vector2i:
	var active: Array[Node] = get_active_bars(tree)
	if bar != null and is_instance_valid(bar):
		var idx: int = active.find(bar)
		if idx >= 0:
			return Vector2i(idx, active.size())
		if _is_bar_live(bar, false):
			active.append(bar)
			_sort_bars(active)
			return Vector2i(active.find(bar), active.size())
	if active.is_empty():
		return Vector2i(0, 1)
	return Vector2i(0, active.size())


static func is_roof_map(tree: SceneTree) -> bool:
	if tree == null:
		return false
	var grid: Node = tree.get_first_node_in_group("grid_manager")
	return RoofLayoutHelper.is_roof_active(grid) or WaterUnitVisualHelper.is_waterpark_roof(grid)


static func compute_bar_layout(bar: Node, mob: bool, vp: Viewport, tree: SceneTree, warn_mode: bool = false, has_timer: bool = true) -> Dictionary:
	var slot: Vector2i = _resolve_slot(bar, tree)
	if mob:
		return _compute_mobile_layout(slot.x, slot.y, vp, tree, warn_mode, has_timer)
	return _compute_desktop_layout(slot.x, slot.y, vp, tree, warn_mode, has_timer)


static func _compute_mobile_layout(slot_idx: int, slot_cnt: int, vp: Viewport, tree: SceneTree, warn_mode: bool, has_timer: bool) -> Dictionary:
	var vsz: Vector2 = vp.get_visible_rect().size if vp != null else Vector2(1280.0, 720.0)
	var vw: float = maxf(1280.0, vsz.x)
	var sm: Dictionary = PlatformProfile.get_safe_margins_viewport(vp)
	var sl: float = float(sm["left"])
	var st: float = float(sm["top"])
	var sr: float = float(sm["right"])
	var hud: Node = BossHpBarStyle.find_hud(tree) if tree != null else null
	var le: float = sl + 126.0
	var re: float = vw - sr - 420.0
	if hud != null:
		var dock: Control = hud.get_node_or_null("MobileSeedDock") as Control
		var wp: Control = hud.get("weather_pill") as Control
		var lives: Control = hud.get("lives_panel") as Control
		le = (dock.position.x + dock.size.x + 10.0) if (dock != null and dock.visible) else (sl + 126.0)
		if wp != null and wp.visible and wp.position.x > le + 240.0:
			re = wp.position.x - 10.0
		elif lives != null and lives.visible and lives.offset_left > le + 240.0:
			re = lives.offset_left - 10.0
	var aw: float = maxf(320.0, re - le)
	var xl: float = 0.0
	var panel_w: float = 420.0
	if slot_cnt <= 1:
		panel_w = clampf(vw * 0.36, 380.0, 480.0)
		if panel_w > aw - 8.0:
			panel_w = maxf(240.0, aw - 8.0)
		xl = le + (aw - panel_w) * 0.5
	else:
		var gap: float = 10.0
		var span: float = maxf(360.0, aw - 8.0)
		panel_w = maxf(175.0, (span - gap * float(slot_cnt - 1)) / float(slot_cnt))
		xl = le + 4.0 + float(slot_idx) * (panel_w + gap)
	var cl: int = 0 if panel_w >= 380.0 else (1 if panel_w >= 280.0 else 2)
	var out: Dictionary = _build_slim_rects(panel_w, MOBILE_SLIM_PANEL_H, cl, warn_mode, has_timer, true)
	out["vertical"] = false; out["single_row"] = true; out["compact_level"] = cl; out["warn_mode"] = warn_mode
	out["slot_index"] = slot_idx; out["slot_count"] = slot_cnt; out["is_roof"] = false
	out["panel_w"] = panel_w; out["panel_h"] = MOBILE_SLIM_PANEL_H; out["top_h"] = 24.0
	out["a_l"] = 0.0; out["a_r"] = 0.0; out["a_t"] = 0.0; out["a_b"] = 0.0
	out["o_l"] = xl; out["o_r"] = xl + panel_w; out["o_t"] = st + 4.0; out["o_b"] = st + 4.0 + MOBILE_SLIM_PANEL_H
	return out


static func _compute_desktop_layout(slot_idx: int, slot_cnt: int, vp: Viewport, tree: SceneTree, warn_mode: bool, has_timer: bool) -> Dictionary:
	var vsz: Vector2 = vp.get_visible_rect().size if vp != null else Vector2(1280.0, 720.0)
	var vw: float = maxf(1280.0, vsz.x)
	var sm: Dictionary = PlatformProfile.get_safe_margins_viewport(vp)
	var sl: float = float(sm["left"])
	var st: float = float(sm["top"])
	var sr: float = float(sm["right"])
	var gap_l: float = sl + 501.0
	var gap_r: float = vw - sr - 348.0
	var hud: Node = BossHpBarStyle.find_hud(tree) if tree != null else null
	if hud != null:
		var conv_act: bool = hud.has_method("is_conveyor_active") and bool(hud.call("is_conveyor_active"))
		var conv: Control = hud.get("conveyor_bar") as Control
		var bank: Control = hud.get("seed_bank_panel") as Control
		if conv_act and conv != null and conv.visible:
			gap_l = conv.position.x + conv.size.x + 10.0
		elif bank != null and bank.visible:
			gap_l = bank.offset_right + 10.0
		var lives: Control = hud.get("lives_panel") as Control
		if lives != null and lives.visible:
			gap_r = lives.offset_left - 10.0
		var wp: Control = hud.get("weather_pill") as Control
		if wp != null and wp.visible:
			gap_r = minf(gap_r, wp.position.x - 10.0)
		var mini: Control = hud.get("_minimalist_pill") as Control
		if mini != null and mini.visible and mini.position.y < 100.0:
			gap_r = minf(gap_r, mini.position.x - 10.0)
	var avail_w: float = maxf(0.0, gap_r - gap_l)
	var need_vertical: bool = (slot_cnt <= 1 and avail_w < 240.0) or (slot_cnt >= 2 and avail_w < 430.0)
	if need_vertical:
		return _compute_vertical_pillar_layout(slot_idx, slot_cnt, vw, st, sr, is_roof_map(tree), warn_mode)
	var panel_w: float = 0.0
	var xl: float = gap_l
	if slot_cnt <= 1:
		panel_w = minf(420.0, avail_w - 8.0)
		xl = gap_l + (avail_w - panel_w) * 0.5
	else:
		var gap: float = 8.0
		var span: float = avail_w - 8.0
		panel_w = maxf(180.0, (span - gap * float(slot_cnt - 1)) / float(slot_cnt))
		xl = gap_l + 4.0 + float(slot_idx) * (panel_w + gap)
	var cl: int = 0 if panel_w >= 340.0 else (1 if panel_w >= 245.0 else 2)
	var out: Dictionary = _build_slim_rects(panel_w, SLIM_PANEL_H, cl, warn_mode, has_timer)
	out["vertical"] = false; out["single_row"] = true; out["compact_level"] = cl; out["warn_mode"] = warn_mode
	out["slot_index"] = slot_idx; out["slot_count"] = slot_cnt; out["is_roof"] = is_roof_map(tree)
	out["panel_w"] = panel_w; out["panel_h"] = SLIM_PANEL_H; out["top_h"] = 18.0
	out["a_l"] = 0.0; out["a_r"] = 0.0; out["a_t"] = 0.0; out["a_b"] = 0.0
	out["o_l"] = xl; out["o_r"] = xl + panel_w; out["o_t"] = st + 10.0; out["o_b"] = st + 10.0 + SLIM_PANEL_H
	return out


static func _compute_vertical_pillar_layout(slot_idx: int, slot_cnt: int, vw: float, st: float, sr: float, is_roof: bool, warn_mode: bool) -> Dictionary:
	var x0: float = vw - sr - 40.0 - float(slot_idx) * 38.0
	var y0: float = st + 116.0
	var track_x: float = (V_PILLAR_W - V_TRACK_W) * 0.5
	var track_y: float = 46.0
	return {
		"vertical": true, "single_row": true, "compact_level": 2, "warn_mode": warn_mode,
		"slot_index": slot_idx, "slot_count": slot_cnt, "is_roof": is_roof,
		"panel_w": V_PILLAR_W, "panel_h": V_PILLAR_H, "top_h": 0.0,
		"med_sz": 32.0, "track_left": track_x, "track_y": track_y, "track_h": V_TRACK_W, "pill_w": 20.0,
		"bar_w": V_TRACK_H - 4.0,
		"a_l": 0.0, "a_r": 0.0, "a_t": 0.0, "a_b": 0.0,
		"o_l": x0, "o_r": x0 + V_PILLAR_W, "o_t": y0, "o_b": y0 + V_PILLAR_H,
		"med_rect": Rect2(1.0, 0.0, 32.0, 32.0),
		"pill_rect": Rect2(10.0, 18.0, 24.0, 16.0),
		"pip_pos": Vector2(6.0, 36.0),
		"name_rect": Rect2(0.0, 0.0, 0.0, 0.0),
		"timer_rect": Rect2(0.0, 0.0, 0.0, 0.0),
		"track_rect": Rect2(track_x, track_y, V_TRACK_W, V_TRACK_H),
		"shield_rect": Rect2(track_x - 4.0, track_y, 3.0, V_TRACK_H),
		"hp_rect": Rect2(-4.0, 200.0, V_PILLAR_W + 8.0, 18.0),
		"name_fs": 12, "hp_fs": 12, "pill_fs": 12, "timer_fs": 11,
	}


static func _build_slim_rects(panel_w: float, panel_h: float, cl: int, _warn_mode: bool, _has_timer: bool, mob: bool = false) -> Dictionary:
	if mob:
		var m_med_sz: float = 46.0
		var m_track_x: float = 52.0
		var m_track_w: float = maxf(120.0, panel_w - m_track_x - 2.0)
		var m_track_y: float = 26.0
		var m_track_h: float = 26.0
		return {
			"med_sz": m_med_sz, "track_left": m_track_x, "track_y": m_track_y, "track_h": m_track_h,
			"pill_w": 40.0, "bar_w": maxf(80.0, m_track_w - 4.0),
			"med_rect": Rect2(-2.0, 4.0, m_med_sz, m_med_sz),
			"pill_rect": Rect2(10.0, 29.0, 40.0, 24.0),
			"pip_pos": Vector2(m_track_x + 2.0, panel_h - 1.0),
			"name_rect": Rect2(m_track_x + 4.0, 0.0, maxf(64.0, m_track_w - 4.0), 24.0),
			"timer_rect": Rect2(0.0, 0.0, 0.0, 0.0),
			"track_rect": Rect2(m_track_x, m_track_y, m_track_w, m_track_h),
			"shield_rect": Rect2(m_track_x, m_track_y - 2.0, m_track_w, 2.0),
			"hp_rect": Rect2(0.0, 0.0, m_track_w, m_track_h),
			"name_fs": FontStyles.sz(15, 18, 20), "hp_fs": FontStyles.sz(14, 19, 20),
			"pill_fs": FontStyles.sz(14, 18, 19), "timer_fs": FontStyles.sz(12, 14, 16),
		}
	var med_sz: float = 38.0
	var track_x: float = 32.0
	var track_w: float = maxf(96.0, panel_w - track_x - 2.0)
	var track_y: float = 20.0
	var track_h: float = 18.0
	var name_w: float = maxf(46.0, track_w - 6.0)
	var name_fs: int = 13 if cl == 0 else (12 if cl == 1 else 11)
	var timer_fs: int = 12 if cl == 0 else (11 if cl == 1 else 10)
	var hp_fs: int = 13 if cl <= 1 else 12
	return {
		"med_sz": med_sz,
		"track_left": track_x,
		"track_y": track_y,
		"track_h": track_h,
		"pill_w": 22.0,
		"bar_w": maxf(80.0, track_w - 4.0),
		"med_rect": Rect2(-2.0, (panel_h - med_sz) * 0.5, med_sz, med_sz),
		"pill_rect": Rect2(14.0, 24.0, 26.0, 17.0),
		"pip_pos": Vector2(track_x + 2.0, panel_h - 1.0),
		"name_rect": Rect2(track_x + 6.0, 0.0, name_w, 19.0),
		"timer_rect": Rect2(0.0, 0.0, 0.0, 0.0),
		"track_rect": Rect2(track_x, track_y, track_w, track_h),
		"shield_rect": Rect2(track_x, track_y - 2.0, track_w, 2.0),
		"hp_rect": Rect2(0.0, 0.0, track_w, track_h),
		"name_fs": name_fs, "hp_fs": hp_fs, "pill_fs": 13, "timer_fs": timer_fs,
	}
