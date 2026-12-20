extends RefCounted
class_name FamilySynergyFx

## 纯色偏执大脑「同族分队」五层可视化助手（地面族脉连线、脚环、预览、闪脉与胶囊摘要，零 Autoload 静态引用）

const FOOT_OFFSET := Vector2(0.0, 22.0)
const FLASH_DURATION := 0.45

class _GroundCanvas extends Node2D:
	var owner_fx: FamilySynergyFx = null
	func _draw() -> void:
		if owner_fx != null:
			owner_fx._draw_ground_into(self)

var _ground: _GroundCanvas = null
var _graph: Dictionary = {}
var _prev_edges: Dictionary = {}
var _edge_flash: Dictionary = {}
var _prev_fam_count: int = 0
var _prev_cluster_crit: bool = false
var _dirty: bool = false
var _pulse: float = 0.0
var _spec_timer: float = 0.0
var _last_spec_sig: String = ""
var _allow_diag: bool = false
var _free_lim: int = 2
var _has_crit_trait: bool = false


func attach(rt: Node2D) -> void:
	if rt == null or _ground != null:
		return
	_ground = _GroundCanvas.new()
	_ground.name = "FamilyGroundFx"
	_ground.z_as_relative = false
	_ground.z_index = -3
	_ground.owner_fx = self
	rt.add_child(_ground)


func dispose() -> void:
	if _ground != null:
		_ground.owner_fx = null
		if is_instance_valid(_ground): _ground.queue_free()
		_ground = null
	_graph.clear(); _prev_edges.clear(); _edge_flash.clear()


func reset_for_battle(rt: Node) -> void:
	_graph.clear(); _prev_edges.clear(); _edge_flash.clear()
	_prev_fam_count = 0; _prev_cluster_crit = false
	_dirty = false; _pulse = 0.0; _spec_timer = 0.0; _last_spec_sig = ""
	if str(rt.get("brain_id")) == "monochrome":
		rebuild(rt, false)
	elif _ground != null and is_instance_valid(_ground):
		_ground.queue_redraw()


func mark_dirty() -> void:
	_dirty = true


func tick(rt: Node, real_dt: float) -> void:
	if rt == null or str(rt.get("brain_id")) != "monochrome":
		return
	_pulse += real_dt * 2.8
	for k in _edge_flash.keys():
		var rem := float(_edge_flash[k]) - real_dt
		if rem <= 0.0: _edge_flash.erase(k)
		else: _edge_flash[k] = rem
	_spec_timer += real_dt
	if _spec_timer >= 0.5:
		_spec_timer = 0.0
		if _compute_spec_sig() != _last_spec_sig: _dirty = true
	if _dirty:
		_dirty = false
		rebuild(rt, false)
	if _ground != null and is_instance_valid(_ground) and not (_graph.get("nodes", []) as Array).is_empty():
		_ground.queue_redraw()


func _compute_spec_sig() -> String:
	return "%d%d%d" % [
		1 if BrainLevelTraitService.has_special(null, "mono_kind_cap") else 0,
		1 if BrainLevelTraitService.has_special(null, "mono_diag") else 0,
		1 if BrainLevelTraitService.has_special(null, "mono_cluster_crit") else 0,
	]


func rebuild(rt: Node, emit_fx: bool, focus_plant: Node = null, focus_gp: Vector2i = Vector2i(-1, -1)) -> void:
	if rt == null or str(rt.get("brain_id")) != "monochrome":
		_graph.clear()
		if _ground != null and is_instance_valid(_ground): _ground.queue_redraw()
		return
	var gm := rt.get("game_manager") as Node
	var grid := gm.get("grid_manager") as Node if gm != null else null
	_allow_diag = BrainLevelTraitService.has_special(null, "mono_diag")
	_free_lim = 3 if BrainLevelTraitService.has_special(null, "mono_kind_cap") else 2
	_has_crit_trait = BrainLevelTraitService.has_special(null, "mono_cluster_crit")
	_last_spec_sig = _compute_spec_sig()
	_graph = PlantFamilyService.build_family_graph(grid, _allow_diag)

	var new_edges: Dictionary = {}
	var focus_links: Array[Dictionary] = []
	for lk_v in (_graph.get("links", []) as Array):
		var lk := lk_v as Dictionary
		var ekey := str(lk.get("key", ""))
		new_edges[ekey] = true
		if emit_fx and not _prev_edges.has(ekey):
			_edge_flash[ekey] = FLASH_DURATION
			if (lk["a"] as Vector2i) == focus_gp or (lk["b"] as Vector2i) == focus_gp:
				focus_links.append(lk)
	var fam_counts: Dictionary = _graph.get("family_counts", {}) as Dictionary
	var fam_n := fam_counts.size()
	var crit_now := _has_cluster_crit_active(fam_counts, _has_crit_trait)
	if emit_fx:
		_emit_placement_feedback(rt, gm, focus_plant, focus_links, fam_n, crit_now)
	_prev_edges = new_edges; _prev_fam_count = fam_n; _prev_cluster_crit = crit_now
	if _ground != null and is_instance_valid(_ground): _ground.queue_redraw()


func _emit_placement_feedback(rt: Node, gm: Node, focus_plant: Node, new_links: Array[Dictionary], fam_n: int, crit_now: bool) -> void:
	if focus_plant != null and is_instance_valid(focus_plant) and not new_links.is_empty():
		var fid := PlantFamilyService.get_family_id(focus_plant.get("plant_data") as PlantData)
		var fcol := PlantFamilyService.get_family_color(fid)
		var adj := int((_graph.get("adj_by_id", {}) as Dictionary).get(focus_plant.get_instance_id(), new_links.size()))
		var btxt := PlantFamilyService.format_bonus_short(PlantFamilyService.get_adj_bonus(fid, adj))
		if gm != null and focus_plant is Node2D:
			FeedbackFX.spawn_floating_text(gm, (focus_plant as Node2D).position + Vector2(0.0, -46.0), "族脉 ×%d · %s" % [adj, btxt], fcol, 14)
		_flash_plant_tint(focus_plant, fcol)
		var touched: Dictionary = {}
		var grid := gm.get("grid_manager") as Node if gm != null else null
		var f_gp: Vector2i = focus_plant.get("grid_pos") as Vector2i
		for lk: Dictionary in new_links:
			var other_gp: Vector2i = lk["b"] if (lk["a"] as Vector2i) == f_gp else lk["a"]
			if touched.has(other_gp): continue
			touched[other_gp] = true
			var other := grid.call("get_plant_at", other_gp.y, other_gp.x) as Node if (grid != null and grid.has_method("get_plant_at")) else null
			if other != null and other != focus_plant: _flash_plant_tint(other, fcol)
		Sfx.play("card_ready", 0.06, -11.0)
	if crit_now and not _prev_cluster_crit:
		if gm != null and focus_plant is Node2D:
			FeedbackFX.spawn_floating_text(gm, (focus_plant as Node2D).position + Vector2(0.0, -68.0), "纯粹族长！全队暴击 +12%", Color(1.0, 0.90, 0.32), 15)
		rt.call("_toast", "纯粹族长激活：场上同族满4株，全队暴击 +12%！", Color(1.0, 0.90, 0.32))
	if fam_n > _free_lim and _prev_fam_count <= _free_lim:
		rt.call("_toast", "杂族惩罚！当前 %d/%d 族，全队伤害 -%d%%" % [fam_n, _free_lim, (fam_n - _free_lim) * 12], Color(1.0, 0.56, 0.32))
	elif fam_n <= _free_lim and _prev_fam_count > _free_lim:
		rt.call("_toast", "已恢复纯色阵型（%d/%d 族），伤害惩罚解除" % [fam_n, _free_lim], Color(0.52, 0.98, 0.56))


static func _flash_plant_tint(plant: Node, col: Color) -> void:
	var tc := plant.get("tint_comp") as TintCompositor
	var tgt := plant.get("anim_sprite") as CanvasItem
	if tgt == null: tgt = plant.get("sprite_rect") as CanvasItem
	if tc != null and tgt != null:
		tc.play_hit_flash(plant, tgt, Color(1.0 + col.r * 0.35, 1.0 + col.g * 0.35, 1.0 + col.b * 0.35, 1.0), 0.22)


static func _has_cluster_crit_active(fam_counts: Dictionary, has_trait: bool) -> bool:
	if not has_trait: return false
	for fid_v in fam_counts:
		if int(fam_counts[fid_v]) >= 4: return true
	return false


func _draw_ground_into(canvas: CanvasItem) -> void:
	if _graph.is_empty(): return
	var fam_counts: Dictionary = _graph.get("family_counts", {}) as Dictionary
	for lk_v in (_graph.get("links", []) as Array):
		var lk := lk_v as Dictionary
		var fcol := PlantFamilyService.get_family_color(str(lk.get("family_id", "")))
		var pa: Vector2 = (lk["pos_a"] as Vector2) + FOOT_OFFSET
		var pb: Vector2 = (lk["pos_b"] as Vector2) + FOOT_OFFSET
		var ekey := str(lk.get("key", ""))
		var fl := clampf(float(_edge_flash.get(ekey, 0.0)) / FLASH_DURATION, 0.0, 1.0)
		var h := float(absi(ekey.hash()) % 29)
		var glow_a := minf(0.85, 0.16 + 0.07 * sin(_pulse + h) + fl * 0.52)
		var core_a := minf(1.0, 0.48 + 0.12 * sin(_pulse * 1.1) + fl * 0.45)
		canvas.draw_line(pa, pb, Color(fcol.r, fcol.g, fcol.b, glow_a), 5.0 + fl * 4.5, true)
		if bool(lk.get("is_diag", false)):
			_draw_dashed_line(canvas, pa, pb, Color(fcol.lightened(0.25), core_a), 1.9 + fl * 1.5, 7.0, 5.0)
		else:
			canvas.draw_line(pa, pb, Color(fcol.lightened(0.25), core_a), 1.8 + fl * 1.6, true)
		var bead := pa.lerp(pb, 0.5 + 0.42 * sin(_pulse * 0.72 + h * 0.41))
		canvas.draw_circle(bead, 2.7 + fl * 1.6, Color(1.0, 1.0, 0.96, minf(1.0, 0.75 + fl * 0.25)))
	for nd_v in (_graph.get("nodes", []) as Array):
		var nd := nd_v as Dictionary
		var fid := str(nd.get("family_id", ""))
		var adj := int(nd.get("adj", 0))
		var pos := (nd["pos"] as Vector2) + FOOT_OFFSET
		var fcol := PlantFamilyService.get_family_color(fid)
		_draw_foot_ring(canvas, pos, fcol, adj, _has_crit_trait and int(fam_counts.get(fid, 0)) >= 4, _pulse)
		if adj >= 2: _draw_adj_badge(canvas, pos + Vector2(28.0, 8.0), fcol, adj)


static func _draw_foot_ring(canvas: CanvasItem, center: Vector2, col: Color, adj: int, gold_crit: bool, pulse: float) -> void:
	canvas.draw_set_transform(center, 0.0, Vector2(1.0, 0.44))
	if adj <= 0:
		for seg: int in range(8):
			var a0 := TAU * float(seg) / 8.0
			canvas.draw_arc(Vector2.ZERO, 28.0, a0, a0 + 0.42, 6, Color(col.r, col.g, col.b, 0.20), 1.4, true)
	else:
		var w := 1.8 + minf(1.2, float(adj - 1) * 0.35)
		var alpha := minf(0.76, 0.34 + float(adj) * 0.09 + 0.07 * sin(pulse))
		canvas.draw_circle(Vector2.ZERO, 33.0, Color(col.r, col.g, col.b, 0.09 + minf(0.08, float(adj) * 0.02)))
		canvas.draw_arc(Vector2.ZERO, 33.0, 0.0, TAU, 28, Color(col.r, col.g, col.b, alpha), w, true)
	if gold_crit:
		canvas.draw_arc(Vector2.ZERO, 38.5, 0.0, TAU, 32, Color(1.0, 0.88, 0.28, 0.50 + 0.20 * sin(pulse * 1.4)), 2.2, true)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _draw_adj_badge(canvas: CanvasItem, pos: Vector2, col: Color, adj: int) -> void:
	canvas.draw_circle(pos, 8.5, Color(0.08, 0.08, 0.06, 0.86))
	canvas.draw_arc(pos, 8.5, 0.0, TAU, 16, col, 1.5, true)
	var f := FontStyles.get_title_font()
	if f != null:
		canvas.draw_string(f, pos + Vector2(-8.0, 4.0), str(adj), HORIZONTAL_ALIGNMENT_CENTER, 16.0, 11, Color(1.0, 0.98, 0.90))


static func _draw_dashed_line(canvas: CanvasItem, a: Vector2, b: Vector2, col: Color, w: float, dash: float, gap: float) -> void:
	var dist := a.distance_to(b)
	if dist < 1.0: return
	var dir := (b - a) / dist
	var pos := 0.0
	while pos < dist:
		canvas.draw_line(a + dir * pos, a + dir * minf(dist, pos + dash), col, w, true)
		pos += dash + gap


static func draw_placement_preview(canvas: CanvasItem, gm: Node, pd: PlantData, hover_gp: Vector2i, hover_world: Vector2, pulse: float) -> Dictionary:
	if gm == null or pd == null or BrainTraitService.get_active_brain_id() != "monochrome":
		return {}
	var free_lim := 3 if BrainLevelTraitService.has_special(null, "mono_kind_cap") else 2
	var pred := PlantFamilyService.predict_placement_delta(gm.get("grid_manager") as Node, pd, hover_gp, BrainLevelTraitService.has_special(null, "mono_diag"), free_lim)
	if pred.is_empty(): return {}
	var fcol := PlantFamilyService.get_family_color(str(pred["family_id"]))
	var a_pulse := 0.65 + 0.30 * sin(pulse)
	for nb_v in (pred["neighbors"] as Array):
		var np: Vector2 = ((nb_v as Dictionary)["pos"] as Vector2) + FOOT_OFFSET
		_draw_dashed_line(canvas, hover_world + FOOT_OFFSET, np, Color(fcol.lightened(0.25), a_pulse), 3.0, 8.0, 5.0)
		canvas.draw_arc(np, 26.0, 0.0, TAU, 24, Color(fcol.r, fcol.g, fcol.b, a_pulse * 0.90), 2.5, true)
	var fname := str(pred["family_name"])
	if bool(pred["triggers_penalty"]):
		canvas.draw_rect(Rect2(hover_world - Vector2(48.0, 55.0), Vector2(96.0, 110.0)), Color(1.0, 0.56, 0.16, a_pulse), false, 3.5)
		return {"text": "⚠ 新家族【%s】全队伤-%d%%" % [fname.trim_suffix("家族"), int(pred["penalty_pct"])], "color": Color(1.0, 0.58, 0.24)}
	if not bool(pred["countable"]):
		return {"text": "%s · 免计杂族" % fname, "color": fcol.lightened(0.2)}
	var new_n := int(pred["new_links"])
	if new_n > 0:
		return {"text": "%s +%d共鸣 (%s)" % [fname, new_n, PlantFamilyService.format_bonus_short(pred["bonus"] as Dictionary)], "color": fcol.lightened(0.15)}
	return {"text": "%s · 靠近同族可共振" % fname, "color": fcol}


static func get_hover_plant_summary(gm: Node, gp: Vector2i) -> Dictionary:
	if gm == null or BrainTraitService.get_active_brain_id() != "monochrome": return {}
	var grid := gm.get("grid_manager") as Node
	if grid == null or not grid.has_method("get_plant_at"): return {}
	var p := grid.call("get_plant_at", gp.y, gp.x) as Node
	if p == null or not is_instance_valid(p) or not bool(p.get("is_active")): return {}
	var fid := PlantFamilyService.get_family_id(p.get("plant_data") as PlantData)
	if fid == "" or fid == "special": return {}
	var adj := PlantFamilyService.get_adjacent_family_count(p, grid, BrainLevelTraitService.has_special(null, "mono_diag"))
	var fname := PlantFamilyService.get_family_name(fid)
	var btxt := PlantFamilyService.format_bonus_short(PlantFamilyService.get_adj_bonus(fid, adj))
	return {"text": ("%s · 共鸣 %d (%s)" % [fname, adj, btxt]) if adj > 0 else ("%s · 孤立（旁放同族共振）" % fname), "color": PlantFamilyService.get_family_color(fid)}


static func format_capsule_state(gm: Node, rd: Node = null) -> Dictionary:
	var fams := PlantFamilyService.count_active_families(gm.get("grid_manager") as Node if gm != null else null)
	var free_lim := 3 if BrainLevelTraitService.has_special(rd, "mono_kind_cap") else 2
	var has_crit := _has_cluster_crit_active(fams, BrainLevelTraitService.has_special(rd, "mono_cluster_crit"))
	var n := fams.size(); var over := n > free_lim
	var parts: Array[String] = []
	for fid_v in fams:
		parts.append("%s%d" % [PlantFamilyService.get_family_name(str(fid_v)).trim_suffix("家族"), int(fams[fid_v])])
	var summary := " · ".join(parts) if not parts.is_empty() else "尚未布阵"
	var text := ("族 %d/%d · 全队伤-%d%%" % [n, free_lim, (n - free_lim) * 12]) if over else (("族 %d/%d · 暴击+12%%" % [n, free_lim]) if has_crit else ("族 %d/%d · %s" % [n, free_lim, summary]))
	var col := Color(1.0, 0.50, 0.36) if over else (Color(1.0, 0.90, 0.34) if has_crit else Color(0.72, 1.0, 0.62))
	var border := Color(1.0, 0.42, 0.28) if over else (Color(1.0, 0.84, 0.26) if has_crit else Color(0.50, 0.92, 0.48))
	return {"text": text, "status": text, "color": col, "border": border, "tooltip": "纯色偏执家族分布（%d/%d 免罚）\n%s%s" % [n, free_lim, summary, "\n✦ 纯粹族长：全队暴击 +12%" if has_crit else ""], "over_limit": over, "cluster_crit": has_crit}
