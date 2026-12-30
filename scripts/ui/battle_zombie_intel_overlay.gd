extends CanvasLayer
class_name BattleZombieIntelOverlay

## 本关独立敌情详情页（顶栏分级筛选 + 左 4 列大头像网格 + 右本关倍率实战档案与克制评估）

const OVERLAY_NAME := "BattleZombieIntelOverlay"
const FILTERS := [
	{"id": "all", "label": "全部"},
	{"id": "elite_boss", "label": "首领/精英"},
	{"id": "special", "label": "重甲/特殊"},
	{"id": "regular", "label": "常规"},
]

var _node: MapNode = null
var _initial_zid: String = ""
var _deck_ids: Array[String] = []
var _owned_items: Array = []
var _filter_id: String = "all"
var _selected_id: String = ""
var _preview_eat: bool = false
var _filter_btns: Dictionary = {}
var _grid: GridContainer = null
var _card_btns: Dictionary = {}
var _right_bg: Panel = null
var _stage_host: Control = null
var _detail_portrait: TextureRect = null
var _detail_name: Label = null
var _detail_tags: Label = null
var _detail_body: RichTextLabel = null


static func open(parent: Node, node: MapNode, initial_zombie_id: String = "", deck_override: Array = [], target_layer: int = 98) -> BattleZombieIntelOverlay:
	if parent == null or node == null: return null
	var existing := parent.get_node_or_null(OVERLAY_NAME)
	if existing != null and is_instance_valid(existing):
		parent.remove_child(existing); existing.queue_free()
	var ov := BattleZombieIntelOverlay.new()
	ov.name = OVERLAY_NAME; ov.layer = target_layer; ov.process_mode = Node.PROCESS_MODE_ALWAYS
	ov._node = node; ov._initial_zid = initial_zombie_id
	ov._deck_ids = _extract_deck_ids(deck_override)
	var rd := _get_run_data()
	ov._owned_items = (rd.get("owned_items") as Array).duplicate() if (rd != null and rd.get("owned_items") is Array) else []
	parent.add_child(ov)
	return ov


static func _get_run_data() -> Node:
	var ml := Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("RunData") if (ml != null and ml.root != null) else null


static func _extract_deck_ids(deck_override: Array) -> Array[String]:
	var out: Array[String] = []
	var src: Array = deck_override
	if src.is_empty():
		var rd := _get_run_data()
		if rd != null and rd.get("deck") is Array: src = rd.get("deck") as Array
	for item: Variant in src:
		var pid := str((item as Dictionary).get("plant_id", "")) if item is Dictionary else str(item)
		if pid != "" and not (pid in out): out.append(pid)
	return out


func _init() -> void: name = OVERLAY_NAME; layer = 98; process_mode = Node.PROCESS_MODE_ALWAYS
func get_selected_zombie_id() -> String: return _selected_id
func _close() -> void: queue_free()


func _ready() -> void:
	_build_ui(); _refresh_filter_labels(); set_filter("all")
	if _initial_zid != "": select_zombie(_initial_zid)
	MobileViewportHelper.attach_centered_layout(self)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and not MobileViewportHelper.is_back_consumed_this_frame():
		MobileViewportHelper.mark_back_consumed(); _close()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled(); _close(); return
	var entries := get_filtered_entries()
	if entries.is_empty(): return
	var step := -1 if event.is_action_pressed("ui_left") else (1 if event.is_action_pressed("ui_right") else (-4 if event.is_action_pressed("ui_up") else (4 if event.is_action_pressed("ui_down") else 0)))
	if step == 0: return
	var idx := 0
	for i in range(entries.size()):
		if str(entries[i].get("id", "")) == _selected_id: idx = i; break
	var next_idx := clampi(idx + step, 0, entries.size() - 1)
	if next_idx != idx: select_zombie(str(entries[next_idx].get("id", "")))
	get_viewport().set_input_as_handled()


func get_filtered_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _node == null: return out
	for z_v: Variant in _node.zombie_preview:
		if not (z_v is Dictionary): continue
		var z := z_v as Dictionary
		if _filter_id == "all": out.append(z)
		else:
			var zd := BattleZombieIntelRenderer.get_zombie_data(str(z.get("id", "")))
			if BattleZombieIntelRenderer.classify_filter_bucket(z, zd) == _filter_id: out.append(z)
	return out


func _refresh_filter_labels() -> void:
	var counts := {"all": 0, "elite_boss": 0, "special": 0, "regular": 0}
	if _node != null:
		for z_v: Variant in _node.zombie_preview:
			if not (z_v is Dictionary): continue
			var z := z_v as Dictionary
			var b := BattleZombieIntelRenderer.classify_filter_bucket(z, BattleZombieIntelRenderer.get_zombie_data(str(z.get("id", ""))))
			counts["all"] = int(counts["all"]) + 1; counts[b] = int(counts.get(b, 0)) + 1
	for f: Dictionary in FILTERS:
		var fid := str(f["id"])
		var btn := _filter_btns.get(fid, null) as Button
		if btn == null: continue
		var c := int(counts.get(fid, 0))
		btn.text = "%s (%d)" % [str(f["label"]), c]
		btn.disabled = (fid != "all" and c == 0)


func set_filter(fid: String) -> void:
	_filter_id = fid
	for k: Variant in _filter_btns:
		(_filter_btns[k] as Button).modulate = Color(1.0, 0.94, 0.56) if str(k) == fid else Color(0.88, 0.90, 0.88)
	_refresh_grid()
	var entries := get_filtered_entries()
	if entries.is_empty(): return
	var keep := false
	for e: Dictionary in entries:
		if str(e.get("id", "")) == _selected_id: keep = true; break
	select_zombie(_selected_id if keep else str(entries[0].get("id", "")))


func select_zombie(zid: String) -> void:
	_selected_id = zid; _preview_eat = false
	for k: Variant in _card_btns:
		var b := _card_btns[k] as Button
		var sel := (str(k) == zid)
		var sb := AlmanacBookHelper.make_card_box_style(sel, Color(0.46, 0.33, 0.14, 0.98) if sel else Color(0.32, 0.21, 0.12, 0.96), Color(0.66, 0.48, 0.24, 0.92))
		for st: String in ["normal", "hover", "pressed", "focus"]: b.add_theme_stylebox_override(st, sb)
	if _node == null: return
	for z_v: Variant in _node.zombie_preview:
		if z_v is Dictionary and str((z_v as Dictionary).get("id", "")) == zid:
			BattleZombieIntelRenderer.render_detail_pane(_right_bg, _stage_host, _detail_portrait, _detail_name, _detail_tags, _detail_body, z_v as Dictionary, _node, _deck_ids, _owned_items)
			return


func _build_ui() -> void:
	var shell := AlmanacBookHelper.build_book_shell(self, 0.44, "IntelDetailPage")
	var win := shell["win"] as Panel
	var scroll := shell["scroll"] as ScrollContainer
	_right_bg = shell["right_bg"] as Panel
	var fbar_rect := shell["fbar_rect"] as Rect2
	var total := _node.zombie_preview.size() if _node != null else 0
	var title_lbl := PvzSeedPacketHelper.make_ink_lbl("本关敌情（%d种）" % total, FontStyles.sz(22, 24, 26), Color(1.0, 0.93, 0.56), HORIZONTAL_ALIGNMENT_LEFT, false, true)
	title_lbl.position = Vector2(22.0, 14.0); title_lbl.size = Vector2(win.size.x - 94.0, 32.0)
	title_lbl.clip_text = true; title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS; win.add_child(title_lbl)
	AlmanacBookHelper.make_close_button(win, Vector2(win.size.x - 58.0, 9.0), _close, 42.0)
	var fbar := HBoxContainer.new()
	fbar.position = fbar_rect.position; fbar.size = fbar_rect.size; fbar.add_theme_constant_override("separation", 6); win.add_child(fbar)
	for f: Dictionary in FILTERS:
		var fid := str(f["id"]); var btn := Button.new()
		btn.name = "Filter_%s" % fid; btn.custom_minimum_size = Vector2(124.0 if (fid != "all" and fid != "regular") else 104.0, fbar_rect.size.y)
		btn.text = str(f["label"]); btn.add_theme_font_size_override("font_size", FontStyles.sz(13, 16, 18))
		VisualAssets.apply_stone_button_style(btn)
		btn.add_theme_stylebox_override("disabled", btn.get_theme_stylebox("normal"))
		btn.add_theme_color_override("font_disabled_color", btn.get_theme_color("font_color"))
		btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); set_filter(fid))
		fbar.add_child(btn); _filter_btns[fid] = btn
	_grid = GridContainer.new(); _grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 8); _grid.add_theme_constant_override("v_separation", 8); scroll.add_child(_grid)
	var rw := _right_bg.size.x
	_stage_host = Control.new(); _stage_host.name = "StageWindowHost"; _stage_host.position = Vector2(18.0, 14.0); _stage_host.size = Vector2(138.0, 122.0); _right_bg.add_child(_stage_host)
	_detail_portrait = TextureRect.new(); _detail_portrait.name = "DetailPortrait"; _detail_portrait.position = Vector2(26.0, 18.0); _detail_portrait.size = Vector2(122.0, 112.0)
	_detail_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; _detail_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_detail_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE; _right_bg.add_child(_detail_portrait)
	var pose_btn := Button.new(); pose_btn.position = Vector2(18.0, 14.0); pose_btn.size = Vector2(138.0, 122.0)
	pose_btn.flat = true; pose_btn.focus_mode = Control.FOCUS_NONE; pose_btn.pressed.connect(_toggle_stage_pose); _right_bg.add_child(pose_btn)
	_detail_name = AlmanacBookHelper.make_paper_lbl(_right_bg, Vector2(170.0, 18.0), Vector2(rw - 188.0, 40.0), "", 25, AlmanacBookHelper.INK_PAPER, true)
	_detail_tags = AlmanacBookHelper.make_paper_lbl(_right_bg, Vector2(170.0, 62.0), Vector2(rw - 188.0, 56.0), "", 16, Color(0.32, 0.20, 0.48), false, true)
	_detail_body = AlmanacBookHelper.make_paper_richtext(_right_bg, Vector2(18.0, 296.0), Vector2(rw - 36.0, _right_bg.size.y - 314.0), 17, 18)


func _toggle_stage_pose() -> void:
	var sf := ZombieVisualAssets.get_zombie_frames(_selected_id)
	if sf == null or not sf.has_animation("eat") or sf.get_frame_count("eat") <= 0: return
	_preview_eat = not _preview_eat; Sfx.play("ui_click", 0.04)
	_detail_portrait.texture = sf.get_frame_texture("eat" if _preview_eat else "walk", 0)


func _refresh_grid() -> void:
	for c in _grid.get_children(): _grid.remove_child(c); c.queue_free()
	_card_btns.clear()
	var mob := PlatformProfile.is_mobile()
	var cw := 146.0 if mob else 136.0
	var ch := 148.0 if mob else 138.0
	for z: Dictionary in get_filtered_entries():
		var zid := str(z.get("id", "basic")); var zd := BattleZombieIntelRenderer.get_zombie_data(zid); var is_b := bool(z.get("is_boss", false))
		var btn := Button.new(); btn.custom_minimum_size = Vector2(cw, ch); btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(func() -> void: Sfx.play("ui_click", 0.04); select_zombie(zid))
		var pal := ZombiePortraitCropHelper.get_biome_backdrop_colors(zd.theme_tags if zd != null else [], zd.lane_affinity if zd != null else "land")
		AlmanacBookHelper.make_backdrop_panel(btn, Vector2(8.0, 7.0), Vector2(cw - 16.0, 90.0 if mob else 82.0), pal["bg"] as Color, pal["bd"] as Color, 8)
		var tex := TextureRect.new(); tex.position = Vector2(12.0, 9.0); tex.size = Vector2(cw - 24.0, 86.0 if mob else 78.0)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.texture = BattleZombieIntelRenderer.get_card_texture(z, true); tex.modulate = Color.WHITE if is_b else ZombieTraits.get_base_tint(zid, false, false)
		tex.mouse_filter = Control.MOUSE_FILTER_IGNORE; btn.add_child(tex)
		var rtag := BattleZombieIntelRenderer.get_rank_tag(z, zd)
		var rp := BattleZombieIntelRenderer.make_corner_pill(btn, Vector2(6.0, 5.0), Vector2(36.0 if str(rtag["short"]).length() >= 2 else 28.0, 18.0), str(rtag["short"]), rtag["bg"] as Color, rtag["border"] as Color, rtag["fg"] as Color, 10)
		rp.name = "RankPill"
		if not (ZombieAlmanacOverlay.is_zombie_unlocked(zid) or UnlockService.get_zombie_kills(zid) > 0): BattleZombieIntelRenderer.make_corner_pill(btn, Vector2(cw - 30.0, 5.0), Vector2(24.0, 18.0), "新", Color(0.16, 0.56, 0.62, 0.96), Color(0.56, 0.94, 0.96, 0.96), Color(0.96, 1.0, 1.0), 10)
		var lbl := Label.new(); lbl.position = Vector2(4.0, 99.0 if mob else 91.0); lbl.size = Vector2(cw - 8.0, 44.0 if mob else 42.0)
		lbl.text = str(z.get("name", zid)); lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", FontStyles.sz(15, 18, 20))
		lbl.add_theme_constant_override("outline_size", 2); lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; lbl.max_lines_visible = 2; lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42) if is_b else Color(0.98, 0.96, 0.90))
		FontStyles.apply_body(lbl); btn.add_child(lbl); _grid.add_child(btn); _card_btns[zid] = btn
