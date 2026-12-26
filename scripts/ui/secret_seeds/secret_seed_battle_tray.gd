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
	position = Vector2(18.0, 96.0)
	size = Vector2(360.0, 62.0)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_box = HBoxContainer.new()
	_box.add_theme_constant_override("separation", 6)
	add_child(_box)
	_refill_lbl = Label.new()
	_refill_lbl.position = Vector2(0.0, 62.0)
	_refill_lbl.size = Vector2(220.0, 18.0)
	_refill_lbl.add_theme_font_size_override("font_size", 11)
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
		var b := _make_slot_btn("睡莲\n%d☀" % SecretSeedWaterworld.get_lily_cost(), "lily_pad", active_kind == "lily", _lily_cd_left > 0.0)
		b.tooltip_text = "水世界专属睡莲槽（不占出战卡槽）"
		b.pressed.connect(func() -> void: _select("lily", 0))
		_box.add_child(b)
	for i in range(temp_cards.size()):
		var c := temp_cards[i]
		var pid := str(c.get("plant_id", "peashooter"))
		var b := _make_slot_btn("0☀\n★%d" % int(c.get("star", 1)), pid, active_kind == "temp" and active_index == i, false)
		b.tooltip_text = "临时种子包（仅本战有效）"
		var idx := i
		b.pressed.connect(func() -> void: _select("temp", idx))
		_box.add_child(b)
	for i in range(bowl_balls.size()):
		var bpid := bowl_balls[i]
		var tag := "爆" if bpid == "explode_o_nut" else ("巨" if bpid == "giant_wallnut" else "滚")
		var b := _make_slot_btn(tag + "\n球", bpid, active_kind == "bowl" and active_index == i, false)
		b.tooltip_text = "保龄球储备（点左3列红线左侧发射）"
		var idx := i
		b.pressed.connect(func() -> void: _select("bowl", idx))
		_box.add_child(b)


func _make_slot_btn(txt: String, pid: String, selected: bool, on_cd: bool) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(54.0, 56.0)
	b.focus_mode = Control.FOCUS_NONE
	b.text = txt
	b.disabled = on_cd
	b.add_theme_font_size_override("font_size", 10)
	var bg := Color(0.28, 0.56, 0.24, 0.96) if selected else Color(0.20, 0.14, 0.08, 0.92)
	var bd := Color(1.0, 0.90, 0.36) if selected else Color(0.68, 0.52, 0.28)
	b.add_theme_stylebox_override("normal", AlmanacBookHelper.make_tile_style(bg, bd, 2, 6))
	b.add_theme_stylebox_override("hover", AlmanacBookHelper.make_tile_style(bg.lightened(0.1), bd, 2, 6))
	var ico := TextureRect.new()
	ico.texture = VisualAssets.get_plant_portrait(pid)
	ico.position = Vector2(10.0, 2.0)
	ico.size = Vector2(34.0, 34.0)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(ico)
	return b
