extends PanelContainer
class_name CellPlantDetailCard

## 单格统一植物详情卡（全场单实例复用、100% 点击穿透、零 Autoload 静态引用）
## 护壳 -> 主植物 -> 载体 全存活层（含满血）+ 护盾/状态/催化倒计时/叠种/铭文/家族共鸣/地形摘要

const LAYER_NAME := "CellInspectLayer"
const NODE_NAME := "CellPlantDetailCard"
const REFRESH_INTERVAL := 0.15
const LOW_HP_TEXT_COLOR := Color("#FF8B6A")
const SHIELD_TEXT_COLOR := Color("#7EE8FA")
const CATALYST_TEXT_COLOR := Color("#FFD166")
const TEXT_PRIMARY := Color(0.99, 0.97, 0.91, 1.0)
const TEXT_SECONDARY := Color(0.86, 0.82, 0.74, 1.0)
const OUTLINE_DARK := Color(0.08, 0.04, 0.02, 1.0)

var _gm: Node = null
var _cell: Node = null
var _rows_box: VBoxContainer = null
var _footer_box: VBoxContainer = null
var _press_screen_pos: Vector2 = Vector2(-1.0, -1.0)
var _refresh_acc: float = 0.0
var _release_timer: float = -1.0
var _hold_open: bool = false
var _fade_tween: Tween = null
var _last_layout_sig: String = ""


static func get_or_create(hud: Node, gm: Node) -> CellPlantDetailCard:
	var host: Node = hud if (hud != null and is_instance_valid(hud)) else gm
	if host == null or not is_instance_valid(host): return null
	var layer := host.get_node_or_null(LAYER_NAME) as CanvasLayer
	if layer == null:
		layer = CanvasLayer.new(); layer.name = LAYER_NAME; layer.layer = 55; host.add_child(layer)
	var card := layer.get_node_or_null(NODE_NAME) as CellPlantDetailCard
	if card == null:
		card = CellPlantDetailCard.new(); card.name = NODE_NAME; layer.add_child(card)
	return card


static func find_in_hud(hud: Node) -> CellPlantDetailCard:
	if hud == null or not is_instance_valid(hud): return null
	var layer := hud.get_node_or_null(LAYER_NAME) as CanvasLayer
	return (layer.get_node_or_null(NODE_NAME) as CellPlantDetailCard) if layer != null else null


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE; visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.08, 0.05, 0.94); sb.border_color = Color(0.78, 0.62, 0.30, 0.96)
	sb.set_border_width_all(2); sb.set_corner_radius_all(8)
	sb.content_margin_left = 10.0; sb.content_margin_right = 10.0
	sb.content_margin_top = 8.0; sb.content_margin_bottom = 8.0
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.56); sb.shadow_size = 6; sb.shadow_offset = Vector2(0.0, 3.0)
	add_theme_stylebox_override("panel", sb)
	var root_v := VBoxContainer.new(); root_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_v.add_theme_constant_override("separation", 5); add_child(root_v)
	_rows_box = VBoxContainer.new(); _rows_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rows_box.add_theme_constant_override("separation", 5); root_v.add_child(_rows_box)
	_footer_box = VBoxContainer.new(); _footer_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_footer_box.add_theme_constant_override("separation", 2); root_v.add_child(_footer_box)


func get_target_cell() -> Node:
	return _cell if (visible and _cell != null and is_instance_valid(_cell)) else null


func show_for_cell(gm: Node, cell: Node, hold_open: bool, press_screen_pos: Vector2 = Vector2(-1.0, -1.0)) -> bool:
	if cell == null or not is_instance_valid(cell) or not CellStackLayoutHelper.has_any_active_plant(cell):
		hide_immediate(); return false
	if _cell != null and is_instance_valid(_cell) and _cell != cell:
		_cell.set_meta("_cell_inspected", false); CellStackPlate.sync_cell(_cell)
	_gm = gm; _cell = cell; _hold_open = hold_open; _release_timer = -1.0
	_press_screen_pos = press_screen_pos; _refresh_acc = 0.0
	cell.set_meta("_cell_inspected", true); CellStackPlate.sync_cell(cell)
	if _fade_tween != null and _fade_tween.is_valid(): _fade_tween.kill(); _fade_tween = null
	modulate.a = 1.0; visible = true
	_rebuild_content(); _reposition_if_needed(true)
	return true


func extend_hold(hold_open: bool) -> void:
	if not visible: return
	_hold_open = hold_open; _release_timer = -1.0
	if _fade_tween != null and _fade_tween.is_valid(): _fade_tween.kill(); _fade_tween = null
	modulate.a = 1.0


func release_after(delay_sec: float) -> void:
	if not visible: return
	_hold_open = false; _release_timer = maxf(0.05, delay_sec)


func fade_out(duration: float = 0.12) -> void:
	if not visible: return
	_hold_open = false; _release_timer = -1.0
	if _fade_tween != null and _fade_tween.is_valid(): _fade_tween.kill()
	if duration <= 0.01 or not is_inside_tree(): hide_immediate(); return
	_fade_tween = create_tween(); _fade_tween.set_ignore_time_scale(true)
	_fade_tween.tween_property(self, "modulate:a", 0.0, duration)
	_fade_tween.tween_callback(func() -> void:
		if is_instance_valid(self): hide_immediate()
	)


func hide_immediate() -> void:
	if _fade_tween != null and _fade_tween.is_valid(): _fade_tween.kill(); _fade_tween = null
	var prev := _cell; _cell = null; _hold_open = false; _release_timer = -1.0; _last_layout_sig = ""; visible = false
	if prev != null and is_instance_valid(prev):
		prev.set_meta("_cell_inspected", false); CellStackPlate.sync_cell(prev)


func tick(real_dt: float) -> void:
	if not visible: return
	if _cell == null or not is_instance_valid(_cell) or not CellStackLayoutHelper.has_any_active_plant(_cell):
		hide_immediate(); return
	if not _hold_open and _release_timer > 0.0:
		_release_timer -= real_dt
		if _release_timer <= 0.0: fade_out(0.14); return
	_refresh_acc += real_dt
	if _refresh_acc >= REFRESH_INTERVAL:
		_refresh_acc = 0.0; _rebuild_content(); _reposition_if_needed(false)


func _rebuild_content() -> void:
	for ch: Node in _rows_box.get_children(): _rows_box.remove_child(ch); ch.queue_free()
	for ch: Node in _footer_box.get_children(): _footer_box.remove_child(ch); ch.queue_free()
	if _cell == null or not is_instance_valid(_cell): return
	var is_mob := PlatformProfile.is_mobile()
	var main_fs := FontStyles.sz(15, 19, 26)
	var sub_fs := FontStyles.sz(14, 18, 24)
	var seen_ids: Dictionary = {}
	for layer: Dictionary in CellStackLayoutHelper.collect_cell_layers(_cell, true):
		var p := layer["plant"] as Node
		var key := p.get_instance_id()
		if seen_ids.has(key): continue
		seen_ids[key] = true
		_rows_box.add_child(_build_plant_row(str(layer["slot"]), p, is_mob, main_fs, sub_fs))

	var footer_lines: Array[Dictionary] = []
	var gp: Vector2i = _cell.get("grid_pos") as Vector2i
	if _gm != null and BrainTraitService.get_active_brain_id() == "monochrome":
		var fam_info: Dictionary = FamilySynergyFx.get_hover_plant_summary(_gm, gp)
		if str(fam_info.get("text", "")) != "":
			footer_lines.append({"text": "家族 · " + str(fam_info["text"]), "color": fam_info.get("color", TEXT_SECONDARY) as Color})
	var p_entry := LawnPotionService.get_entry(gp)
	if not p_entry.is_empty():
		var off := IZombiePotionCatalog.get_offer(str(p_entry.get("id", "")))
		footer_lines.append({"text": "药水 · " + str(off.get("name", p_entry.get("id", ""))) + ("·残渍" if bool(p_entry.get("is_puddle", false)) else ""), "color": Color(0.95, 0.78, 1.0)})
	var terr := int(_cell.get("terrain_type"))
	if terr != TerrainRule.TerrainType.GRASS:
		var tmeta := TerrainRule.get_terrain_meta(terr)
		if not tmeta.is_empty():
			footer_lines.append({"text": "地形 · %s" % str(tmeta.get("name", "")), "color": Color(0.96, 0.88, 0.62)})
	if not footer_lines.is_empty():
		var sep := ColorRect.new(); sep.custom_minimum_size = Vector2(0.0, 1.0)
		sep.color = Color(0.78, 0.62, 0.30, 0.45); sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_footer_box.add_child(sep)
		for fl: Dictionary in footer_lines:
			_footer_box.add_child(_make_label(str(fl["text"]), sub_fs, fl["color"] as Color))
	reset_size()


func _build_plant_row(slot: String, p: Node, is_mob: bool, main_fs: int, sub_fs: int) -> Control:
	var row_v := VBoxContainer.new(); row_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row_v.add_theme_constant_override("separation", 1)
	var h := HBoxContainer.new(); h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 6); row_v.add_child(h)

	var bar := ColorRect.new(); bar.custom_minimum_size = Vector2(3.0, 26.0 if is_mob else 20.0)
	bar.color = CellStackLayoutHelper.get_layer_color(slot); bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(bar)

	var pd := p.get("plant_data") as PlantData
	var pid := pd.plant_id if pd != null else ""
	var isz := 32.0 if is_mob else 24.0
	var ico := TextureRect.new(); ico.custom_minimum_size = Vector2(isz, isz)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE; ico.texture = VisualAssets.get_plant_portrait(pid)
	h.add_child(ico)

	var pname := ("模仿·" if p.get("is_imitater_copy") == true else "") + (pd.plant_name if pd != null else pid)
	var title_lbl := _make_label(pname, main_fs, TEXT_PRIMARY)
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(title_lbl)
	h.add_child(_make_label("%d阶" % int(p.get("star_level")), sub_fs, TEXT_SECONDARY))
	var stacks := PlantStackService.get_stack_level(p)
	if stacks > 0: h.add_child(_make_label("叠种×%d" % stacks, sub_fs, Color(1.0, 0.84, 0.42)))

	var max_hp := maxf(1.0, float(p.get("max_effective_health")))
	var cur_hp := clampf(float(p.get("current_health")), 0.0, max_hp)
	var tier := CellStackLayoutHelper.compute_hp_tier(cur_hp, max_hp, slot, CellStackLayoutHelper.is_necessary_carrier(_cell, _cell.get_parent()))
	var hp_txt := "%s%d/%d" % ["⚠ " if tier == "critical" else "", maxi(0, int(round(cur_hp))), maxi(1, int(round(max_hp)))]
	h.add_child(_make_label(hp_txt, main_fs, LOW_HP_TEXT_COLOR if (tier == "low" or tier == "critical") else TEXT_PRIMARY))

	var tags := _collect_sub_tags(slot, p, pid)
	if not tags.is_empty():
		var sub_h := HBoxContainer.new(); sub_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sub_h.add_theme_constant_override("separation", 8)
		var pad := Control.new(); pad.custom_minimum_size = Vector2(isz + 9.0, 1.0)
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE; sub_h.add_child(pad)
		for t: Dictionary in tags: sub_h.add_child(_make_label(str(t["text"]), sub_fs, t["color"] as Color))
		row_v.add_child(sub_h)
	return row_v


func _collect_sub_tags(slot: String, p: Node, pid: String) -> Array[Dictionary]:
	var tags: Array[Dictionary] = []
	var eco := str(p.get("eco_status"))
	if eco != "":
		var meta := UnitBadgeVisuals.ECO_META.get(eco, {}) as Dictionary
		tags.append({"text": str(meta.get("tip", eco)).split("：")[0], "color": Color(0.96, 0.82, 0.54)})
	var pot_txt := LawnPotionPlantFx.get_plant_potion_status_text(p)
	if pot_txt != "":
		var pcol := CATALYST_TEXT_COLOR if ("催化" in pot_txt or "自爆" in pot_txt) else (SHIELD_TEXT_COLOR if "骨胶盾" in pot_txt else Color(0.95, 0.78, 1.0))
		tags.append({"text": pot_txt, "color": pcol})
	if slot == "carrier" and pid == "lily_pad":
		var smax := float(p.get("max_carrier_shield_hp"))
		if smax > 0.0:
			var scur := clampf(float(p.get("carrier_shield_hp")), 0.0, smax)
			tags.append({"text": "水膜盾 %d/%d" % [int(ceilf(scur)), int(round(smax))], "color": SHIELD_TEXT_COLOR})
	var rsh := float(p.get_meta("_root_brace_shield", 0.0))
	if rsh > 0.0: tags.append({"text": "根盾 %d" % int(ceilf(rsh)), "color": SHIELD_TEXT_COLOR})
	var ins := str(p.get("inscription"))
	if ins != "":
		var idef := CardInscriptionService.get_def(ins)
		if not idef.is_empty(): tags.append({"text": str(idef.get("name", ins)), "color": TEXT_SECONDARY})
	return tags


func _make_label(txt: String, fs: int, col: Color) -> Label:
	var lbl := Label.new(); lbl.text = txt; lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	FontStyles.apply_body(lbl)
	lbl.add_theme_font_size_override("font_size", fs)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", OUTLINE_DARK)
	lbl.add_theme_constant_override("outline_size", 2)
	return lbl


func _reposition_if_needed(force: bool) -> void:
	if _cell == null or not is_instance_valid(_cell) or not (_cell is Node2D): return
	var vp := get_viewport()
	var vsz := vp.get_visible_rect().size if vp != null else Vector2(1280.0, 720.0)
	var sm := PlatformProfile.get_safe_margins_viewport(vp) if vp != null else {"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0}
	var is_mob := PlatformProfile.is_mobile()
	var c_scr := (_cell as Node2D).get_global_transform_with_canvas().origin
	var sig := "%d|%.0f|%.0f|%.0f|%.0f|%.0f|%.0f" % [_cell.get_instance_id(), c_scr.x, c_scr.y, size.x, size.y, vsz.x, vsz.y]
	if not force and sig == _last_layout_sig: return
	_last_layout_sig = sig

	var sl := float(sm.get("left", 0.0)); var st := float(sm.get("top", 0.0))
	var sr := float(sm.get("right", 0.0)); var sb := float(sm.get("bottom", 0.0))
	var safe_rect := Rect2(
		sl + (108.0 if is_mob else 14.0),
		st + (82.0 if is_mob else 88.0),
		maxf(200.0, vsz.x - sl - sr - (122.0 if is_mob else 28.0)),
		maxf(140.0, vsz.y - st - sb - (158.0 if is_mob else 104.0))
	)
	var cell_sz := RoofLayoutHelper.get_cell_size(_cell.get_parent())
	var target_rect := Rect2(c_scr - cell_sz * 0.5, cell_sz)
	var finger_rect := Rect2(_press_screen_pos - Vector2(44.0, 44.0), Vector2(88.0, 88.0)) if _press_screen_pos.x >= 0.0 else Rect2()
	var gap := 12.0
	var cands: Array[Vector2] = [
		Vector2(target_rect.end.x + gap, clampf(target_rect.position.y, safe_rect.position.y, safe_rect.end.y - size.y)),
		Vector2(target_rect.position.x - size.x - gap, clampf(target_rect.position.y, safe_rect.position.y, safe_rect.end.y - size.y)),
		Vector2(clampf(target_rect.get_center().x - size.x * 0.5, safe_rect.position.x, safe_rect.end.x - size.x), target_rect.position.y - size.y - gap),
		Vector2(clampf(target_rect.get_center().x - size.x * 0.5, safe_rect.position.x, safe_rect.end.x - size.x), target_rect.end.y + gap),
	]
	for cand: Vector2 in cands:
		var r := Rect2(cand, size)
		if safe_rect.encloses(r) and not r.intersects(target_rect) and (finger_rect.size == Vector2.ZERO or not r.intersects(finger_rect)):
			position = cand; return
	var best := cands[0]
	best.x = clampf(best.x, safe_rect.position.x, maxf(safe_rect.position.x, safe_rect.end.x - size.x))
	best.y = clampf(best.y, safe_rect.position.y, maxf(safe_rect.position.y, safe_rect.end.y - size.y))
	position = best
