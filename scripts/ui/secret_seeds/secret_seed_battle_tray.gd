extends Control
class_name SecretSeedBattleTray

## 彩蛋战斗额外卡槽栏：水世界独立睡莲槽 / 镜像草坪临时种子包(限3张) / 保龄球3格滚球储备栏

const TEMP_CAP := 3
const BOWL_CAP := 3

var active_kind: String = "" # "", "lily", "temp", "bowl"
var active_index: int = -1
var temp_cards: Array[Dictionary] = []
var bowl_balls: Array[String] = []
var _lily_cd_left: float = 0.0
var _bowl_refill_timer: float = 0.0
var _box: HBoxContainer = null
var _gm: GameManager = null
var _refill_lbl: Label = null


func _init() -> void:
	name = "SecretSeedBattleTray"
	position = Vector2(14.0, 96.0)
	size = Vector2(360.0, 78.0)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_box = HBoxContainer.new()
	_box.add_theme_constant_override("separation", 6)
	add_child(_box)
	_refill_lbl = Label.new()
	_refill_lbl.position = Vector2(0.0, 62.0)
	_refill_lbl.size = Vector2(260.0, 24.0)
	_refill_lbl.add_theme_font_size_override("font_size", FontStyles.sz(13, 18, 20))
	_refill_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.45))
	_refill_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_refill_lbl)


func setup_for_battle(gm: GameManager) -> void:
	_gm = gm
	temp_cards.clear()
	bowl_balls.clear()
	_lily_cd_left = 0.0
	clear_selection()
	if not SecretSeedService.is_active():
		visible = false
		return
	var need_any := SecretSeedService.has_rule("waterworld") or SecretSeedService.has_rule("mirror_lawn") or SecretSeedService.has_rule("bowling_nuts")
	visible = need_any
	if SecretSeedService.has_rule("bowling_nuts"):
		bowl_balls.append("wallnut")
		bowl_balls.append("wallnut")
		_bowl_refill_timer = SecretSeedBowling.get_refill_sec()
	_rebuild_ui()


func _process(delta: float) -> void:
	if not visible or _gm == null or _gm.game_state != GameManager.GameState.PLAYING:
		return
	var dirty := false
	if _lily_cd_left > 0.0:
		_lily_cd_left = maxf(0.0, _lily_cd_left - delta)
		if _lily_cd_left == 0.0:
			dirty = true
	if SecretSeedService.has_rule("bowling_nuts"):
		if bowl_balls.size() < BOWL_CAP:
			_bowl_refill_timer -= delta
			if _bowl_refill_timer <= 0.0:
				push_bowl_ball(BowlingMinigameHelper.pick_card_id())
				_bowl_refill_timer = SecretSeedBowling.get_refill_sec()
				dirty = true
			if _refill_lbl != null:
				_refill_lbl.text = "滚球补给: %.1fs (%d/%d)" % [maxf(0.0, _bowl_refill_timer), bowl_balls.size(), BOWL_CAP]
		elif _refill_lbl != null:
			_refill_lbl.text = "滚球已满 (%d/%d)" % [bowl_balls.size(), BOWL_CAP]
	elif _refill_lbl != null:
		_refill_lbl.text = ""
	if dirty:
		_rebuild_ui()


func push_temp_card(card: Dictionary) -> bool:
	if temp_cards.size() >= TEMP_CAP:
		return false
	temp_cards.append(card.duplicate(true))
	visible = true
	_rebuild_ui()
	return true


func push_bowl_ball(pid: String) -> bool:
	if bowl_balls.size() >= BOWL_CAP:
		return false
	bowl_balls.append(pid)
	visible = true
	_rebuild_ui()
	return true


func reduce_bowl_refill(sec: float) -> void:
	if SecretSeedService.has_rule("bowling_nuts") and bowl_balls.size() < BOWL_CAP:
		_bowl_refill_timer = maxf(0.05, _bowl_refill_timer - sec)


func has_selection() -> bool:
	return active_kind != ""


func clear_selection() -> void:
	active_kind = ""
	active_index = -1
	_rebuild_ui()


func _select(kind: String, idx: int) -> void:
	if active_kind == kind and active_index == idx:
		clear_selection()
		return
	if _gm != null and _gm.hud != null and _gm.hud.has_method("clear_selection"):
		_gm.hud.set("selected_slot", -1)
	active_kind = kind
	active_index = idx
	Sfx.play("ui_click", 0.04)
	_rebuild_ui()


func try_handle_cell_click(gm: GameManager, grid_pos: Vector2i) -> bool:
	if not has_selection() or gm == null or gm.grid_manager == null:
		return false
	if active_kind == "lily":
		if _lily_cd_left > 0.0:
			Sfx.play("ui_error", 0.04)
			return true
		var cost := SecretSeedWaterworld.get_lily_cost()
		if not gm.can_afford_plant(cost):
			if gm.hud and gm.hud.has_method("show_toast"):
				gm.hud.show_toast("睡莲需要 %d☀" % cost, Color(1.0, 0.48, 0.36))
			return true
		var cell := gm.grid_manager.get_cell(grid_pos.y, grid_pos.x)
		if cell == null or cell.terrain_type != TerrainRule.TerrainType.WATER or cell.has_carrier():
			return true
		if gm.spend_sun(cost) and SecretSeedWaterworld.place_free_lily(gm, grid_pos.y, grid_pos.x) != null:
			_lily_cd_left = 7.5 * SecretSeedWaterworld.get_lily_cd_mult()
			Sfx.play("plant_place", 0.05)
			clear_selection()
		return true
	if active_kind == "temp" and active_index >= 0 and active_index < temp_cards.size():
		var card := temp_cards[active_index]
		var pid := str(card.get("plant_id", "peashooter"))
		var star := int(card.get("star", 1))
		if SecretSeedBowling.try_intercept_placement(gm, pid, grid_pos):
			temp_cards.remove_at(active_index)
			clear_selection()
			return true
		var cell := gm.grid_manager.get_cell(grid_pos.y, grid_pos.x)
		var pd := DataRegistry.get_plant(pid)
		var sc := load("res://scenes/plants/%s.tscn" % pid) as PackedScene
		if cell == null or pd == null or sc == null:
			return true
		var fp := gm.grid_manager.check_placement_footprint(grid_pos.y, grid_pos.x, pd, gm.environment_controller)
		if not bool(fp.get("ok", false)):
			return true
		var anchor := fp["anchor"] as Vector2i
		var pl := sc.instantiate() as PlantBase
		pl.set_meta("secret_temp_card", true)
		pl.grid_pos = anchor
		pl.position = gm.grid_manager.grid_to_world(anchor.y, anchor.x)
		pl.setup(pd, star, cell.terrain_type, 0)
		gm.add_child(pl)
		gm.grid_manager.place_plant(pl, anchor.y, anchor.x)
		temp_cards.remove_at(active_index)
		Sfx.play("plant_place", 0.05)
		clear_selection()
		return true
	if active_kind == "bowl" and active_index >= 0 and active_index < bowl_balls.size():
		var bpid := bowl_balls[active_index]
		if BowlingMinigameHelper.try_launch_bowling_nut(gm, bpid, grid_pos):
			bowl_balls.remove_at(active_index)
			clear_selection()
		return true
	return false


func _rebuild_ui() -> void:
	if _box == null:
		return
	for c in _box.get_children():
		c.queue_free()
	if SecretSeedService.has_rule("waterworld"):
		var cost := SecretSeedWaterworld.get_lily_cost()
		var can_buy := _gm == null or _gm.can_afford_plant(cost)
		var b := _make_seed_packet_btn("lily_pad", str(cost), active_kind == "lily", _lily_cd_left > 0.0, can_buy, true)
		b.tooltip_text = "水世界专属睡莲槽（不占出战卡槽 · %d☀）" % cost
		b.pressed.connect(func() -> void: _select("lily", 0))
		_box.add_child(b)
	for i in range(temp_cards.size()):
		var c := temp_cards[i]
		var pid := str(c.get("plant_id", "peashooter"))
		var b := _make_seed_packet_btn(pid, "★%d" % int(c.get("star", 1)), active_kind == "temp" and active_index == i, false, true, false)
		b.tooltip_text = "临时种子包（仅本战有效）"
		var idx := i
		b.pressed.connect(func() -> void: _select("temp", idx))
		_box.add_child(b)
	for i in range(bowl_balls.size()):
		var bpid := bowl_balls[i]
		var tag := "爆" if bpid == "explode_o_nut" else ("巨" if bpid == "giant_wallnut" else "滚")
		var b := _make_seed_packet_btn(bpid, tag, active_kind == "bowl" and active_index == i, false, true, false)
		b.tooltip_text = "保龄球储备（点左3列红线左侧发射）"
		var idx := i
		b.pressed.connect(func() -> void: _select("bowl", idx))
		_box.add_child(b)


func _make_seed_packet_btn(pid: String, footer_txt: String, selected: bool, on_cd: bool, affordable: bool, is_water_card: bool) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(58.0, 72.0); b.size = Vector2(58.0, 72.0)
	b.clip_contents = true; b.focus_mode = Control.FOCUS_NONE; b.text = ""; b.disabled = on_cd
	var bg_col := Color(0.54, 0.84, 0.90, 0.96) if is_water_card else Color(0.76, 0.88, 0.62, 0.96)
	var bd_col := Color(1.0, 0.88, 0.24) if selected else (Color(0.20, 0.56, 0.72) if is_water_card else Color(0.52, 0.36, 0.18))
	var bw := 3 if selected else 2
	b.add_theme_stylebox_override("normal", AlmanacBookHelper.make_tile_style(bg_col, bd_col, bw, 6))
	b.add_theme_stylebox_override("hover", AlmanacBookHelper.make_tile_style(bg_col.lightened(0.08), bd_col, bw, 6))
	b.add_theme_stylebox_override("disabled", AlmanacBookHelper.make_tile_style(bg_col.darkened(0.35), Color(0.32, 0.38, 0.42), 2, 6))
	# 严格缩放居中（避免 lily_pad 80x80 原帧溢出裁剪）
	var art_clip := Control.new()
	art_clip.position = Vector2(4.0, 4.0); art_clip.size = Vector2(50.0, 44.0)
	art_clip.clip_contents = true; art_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(art_clip)
	var ico := TextureRect.new()
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ico.texture = VisualAssets.get_plant_portrait(pid)
	ico.modulate = Color(0.60, 0.64, 0.68, 0.85) if (on_cd or not affordable) else Color.WHITE
	art_clip.add_child(ico)
	ico.set_anchors_preset(Control.PRESET_FULL_RECT)
	ico.offset_left = 2.0; ico.offset_top = 0.0; ico.offset_right = -2.0; ico.offset_bottom = -1.0
	# 底部米白实心费用条（清除全局阴影/描边防止数字重影）
	var strip := ColorRect.new()
	strip.position = Vector2(3.0, 50.0); strip.size = Vector2(52.0, 19.0)
	strip.color = Color(0.97, 0.94, 0.84, 0.98); strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(strip)
	var lbl := Label.new()
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT); lbl.text = footer_txt
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", FontStyles.sz(13, 14, 15))
	lbl.add_theme_color_override("font_color", Color(0.14, 0.09, 0.05) if affordable else Color(0.82, 0.16, 0.14))
	lbl.add_theme_constant_override("outline_size", 0); lbl.add_theme_constant_override("shadow_outline_size", 0)
	lbl.add_theme_constant_override("shadow_offset_x", 0); lbl.add_theme_constant_override("shadow_offset_y", 0)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_child(lbl)
	if is_water_card:
		var badge := Panel.new()
		badge.position = Vector2(37.0, 2.0); badge.size = Vector2(18.0, 18.0)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_theme_stylebox_override("panel", AlmanacBookHelper.make_tile_style(Color(0.12, 0.48, 0.68, 0.92), Color(0.80, 0.96, 1.0), 1, 9))
		b.add_child(badge)
		var drop := Label.new()
		drop.set_anchors_preset(Control.PRESET_FULL_RECT); drop.text = "水"
		drop.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; drop.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		drop.add_theme_font_size_override("font_size", 11)
		drop.add_theme_color_override("font_color", Color(0.96, 0.99, 1.0))
		drop.add_theme_color_override("font_outline_color", Color(0.05, 0.16, 0.28, 0.92))
		drop.add_theme_constant_override("outline_size", 1); drop.add_theme_constant_override("shadow_offset_x", 0); drop.add_theme_constant_override("shadow_offset_y", 0)
		drop.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_child(drop)
	if on_cd:
		var veil := ColorRect.new()
		veil.position = Vector2(2.0, 2.0); veil.size = Vector2(54.0, 68.0)
		veil.color = Color(0.05, 0.10, 0.16, 0.56); veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(veil)
		var cd_l := Label.new()
		cd_l.set_anchors_preset(Control.PRESET_FULL_RECT); cd_l.text = "%.1fs" % _lily_cd_left
		cd_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; cd_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cd_l.add_theme_font_size_override("font_size", FontStyles.sz(13, 14, 15)); cd_l.add_theme_color_override("font_color", Color(0.94, 0.98, 1.0))
		cd_l.add_theme_color_override("font_outline_color", Color(0.05, 0.08, 0.12, 0.95)); cd_l.add_theme_constant_override("outline_size", 2)
		cd_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		veil.add_child(cd_l)
	return b
