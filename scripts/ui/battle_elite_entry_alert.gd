extends Control
class_name BattleEliteEntryAlert

## 战斗右缘只读高危精英入场短提示：仅监听 EventBus.zombie_spawned（零改刷怪、零额外音效/震屏）

const TAG_DURATION: float = 2.2
const TAG_FADE_SEC: float = 0.45
const TAG_SIZE_MOB := Vector2(122.0, 42.0)
const TAG_SIZE_DESK := Vector2(104.0, 34.0)

var _row_tags: Dictionary = {}
var _elapsed: float = 0.0
var _hud: Node = null


func _ready() -> void:
	name = "BattleEliteEntryAlert"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	z_index = 25
	_hud = get_parent()
	set_process(false)
	var ml: SceneTree = Engine.get_main_loop() as SceneTree
	var eb: Node = ml.root.get_node_or_null("EventBus") if (ml != null and ml.root != null) else null
	if eb != null and eb.has_signal("zombie_spawned"):
		eb.connect("zombie_spawned", _on_zombie_spawned)


func _exit_tree() -> void:
	var ml: SceneTree = Engine.get_main_loop() as SceneTree
	var eb: Node = ml.root.get_node_or_null("EventBus") if (ml != null and ml.root != null) else null
	if eb != null and eb.has_signal("zombie_spawned") and eb.is_connected("zombie_spawned", _on_zombie_spawned):
		eb.disconnect("zombie_spawned", _on_zombie_spawned)
	_row_tags.clear()


static func is_urgent_elite(zombie: Node) -> bool:
	if zombie == null or not is_instance_valid(zombie):
		return false
	if bool(zombie.get("is_boss")):
		return false
	var rank: int = int(zombie.get_meta("spawn_rank", -1))
	if rank == int(ZombieSpawnRanks.Rank.T3):
		return true
	var zd: ZombieData = zombie.get("zombie_data") as ZombieData
	return zd != null and ZombieSpawnRanks.classify(zd, false) == ZombieSpawnRanks.Rank.T3


func _on_zombie_spawned(zombie: Node) -> void:
	if not is_urgent_elite(zombie):
		return
	var row: int = clampi(int(zombie.get("row")), 0, GridManager.ROWS - 1)
	var zd: ZombieData = zombie.get("zombie_data") as ZombieData
	var zid: String = zd.zombie_id if zd != null else "basic"
	show_row_elite(row, zid)


func show_row_elite(row: int, zid: String) -> void:
	var r: int = clampi(row, 0, GridManager.ROWS - 1)
	var entry: Dictionary = _row_tags.get(r, {}) as Dictionary
	var tag: Panel = entry.get("panel") as Panel
	if tag == null or not is_instance_valid(tag):
		tag = _build_tag_panel()
		add_child(tag)
	var ico: TextureRect = tag.get_node_or_null("HeadIcon") as TextureRect
	if ico != null:
		ico.texture = ZombiePortraitCropHelper.get_headshot_texture(zid)
	tag.modulate.a = 1.0
	tag.visible = true
	_row_tags[r] = {"panel": tag, "rem": TAG_DURATION, "zid": zid}
	_reposition_tag(r, tag)
	set_process(true)


func get_active_tag_count() -> int:
	return _row_tags.size()


func get_tag_for_row(row: int) -> Panel:
	var entry: Dictionary = _row_tags.get(row, {}) as Dictionary
	return entry.get("panel") as Panel


func _build_tag_panel() -> Panel:
	var is_mob: bool = PlatformProfile.is_mobile()
	var tsz: Vector2 = TAG_SIZE_MOB if is_mob else TAG_SIZE_DESK
	var p := Panel.new()
	p.size = tsz
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.32, 0.08, 0.06, 0.90)
	sb.border_color = Color(1.0, 0.56, 0.18, 0.96)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	p.add_theme_stylebox_override("panel", sb)

	var arrow := Label.new()
	arrow.text = "◄"
	arrow.position = Vector2(4.0, 0.0)
	arrow.size = Vector2(18.0, tsz.y)
	arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow.add_theme_font_size_override("font_size", FontStyles.sz(13, 18, 18))
	arrow.add_theme_color_override("font_color", Color(1.0, 0.72, 0.24))
	p.add_child(arrow)

	var ico := TextureRect.new()
	ico.name = "HeadIcon"
	var isz: float = 30.0 if is_mob else 24.0
	ico.position = Vector2(22.0, roundf((tsz.y - isz) * 0.5))
	ico.size = Vector2(isz, isz)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(ico)

	var lbl := Label.new()
	lbl.text = "精英"
	lbl.position = Vector2(22.0 + isz + 4.0, 0.0)
	lbl.size = Vector2(tsz.x - (22.0 + isz + 8.0), tsz.y)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", FontStyles.sz(13, 18, 18))
	lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.78))
	lbl.add_theme_color_override("font_outline_color", Color(0.10, 0.04, 0.02, 0.95))
	lbl.add_theme_constant_override("outline_size", 2)
	p.add_child(lbl)
	return p


func _reposition_tag(row: int, tag: Panel) -> void:
	var vp: Viewport = get_viewport()
	var vsz: Vector2 = vp.get_visible_rect().size if (vp != null and vp.get_visible_rect().size.x > 1.0) else Vector2(1280.0, 720.0)
	var sm: Dictionary = PlatformProfile.get_safe_margins_viewport(vp) if vp != null else {"top": 0.0, "right": 0.0, "bottom": 0.0}
	var tree: SceneTree = get_tree()
	var grid: Node = tree.get_first_node_in_group("grid_manager") if tree != null else null
	var world_y: float = RoofLayoutHelper.get_entity_ground_y(grid, row, 1020.0)
	var screen_y: float = world_y
	if vp != null:
		screen_y = (vp.get_canvas_transform() * Vector2(1020.0, world_y)).y
	var right_limit: float = vsz.x - float(sm.get("right", 0.0)) - 10.0
	var px: float = right_limit - tag.size.x
	var py: float = clampf(screen_y - tag.size.y * 0.5, float(sm.get("top", 0.0)) + 66.0, vsz.y - float(sm.get("bottom", 0.0)) - tag.size.y - 10.0)
	if PlatformProfile.is_mobile() and _hud != null and is_instance_valid(_hud):
		var tool_r: Rect2 = MobileToolRailHelper.get_occupied_rect(_hud)
		if tool_r.has_area() and Rect2(px, py, tag.size.x, tag.size.y).intersects(tool_r.grow(6.0)):
			px = maxf(120.0, tool_r.position.x - 8.0 - tag.size.x)
	tag.position = Vector2(roundf(px), roundf(py))


func _process(delta: float) -> void:
	if _row_tags.is_empty():
		set_process(false); return
	_elapsed += delta
	var done: Array[int] = []
	for r_v: Variant in _row_tags.keys():
		var r: int = int(r_v)
		var entry: Dictionary = _row_tags[r] as Dictionary
		var tag: Panel = entry.get("panel") as Panel
		if tag == null or not is_instance_valid(tag):
			done.append(r); continue
		var rem: float = float(entry["rem"]) - delta
		entry["rem"] = rem
		if rem <= 0.0:
			tag.queue_free(); done.append(r); continue
		_reposition_tag(r, tag)
		tag.modulate.a = clampf(rem / TAG_FADE_SEC, 0.0, 1.0) if rem < TAG_FADE_SEC else (0.90 + sin(_elapsed * 10.0) * 0.10)
	for r: int in done:
		_row_tags.erase(r)
	if _row_tags.is_empty():
		set_process(false)
