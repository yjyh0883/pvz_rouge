extends Node2D
class_name LawnMower

## 原版 PvZ 草坪小推车（单路容错兜底：原版待机/行驶动画，受损后需于休整营修复）

signal mower_triggered(row_index: int)

const REST_X := 130.0
const TRIGGER_X := 156.0
const DRIVE_SPEED := 620.0
const EXIT_X := 1340.0
const IDLE_TEX_PATH := "res://assets/ui/lawn_mower.png"
const RUN_DIR := "res://assets/ui/lawn_mower_run"

static var _mower_frames: SpriteFrames = null

var row: int = 0
var is_running: bool = false
var _exhaust_timer: float = 0.0
var _smoke_offset: float = 0.0
var _anim: AnimatedSprite2D = null
var _shadow: Sprite2D = null


static func _get_mower_frames() -> SpriteFrames:
	if _mower_frames != null:
		return _mower_frames
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	sf.add_animation("idle")
	sf.set_animation_loop("idle", false)
	var idle_tex := VisualAssets.get_texture(IDLE_TEX_PATH)
	if idle_tex != null:
		sf.add_frame("idle", idle_tex)
	sf.add_animation("run")
	sf.set_animation_speed("run", 24.0)
	sf.set_animation_loop("run", true)
	var run_added := 0
	for i in range(17):
		var fp := "%s/frame_%02d.png" % [RUN_DIR, i]
		if ResourceLoader.exists(fp):
			var tex := VisualAssets.get_texture(fp)
			if tex != null:
				sf.add_frame("run", tex)
				run_added += 1
	if run_added == 0 and idle_tex != null:
		sf.add_frame("run", idle_tex)
	_mower_frames = sf
	return _mower_frames


static func spawn_row_mowers(parent: Node, damaged_rows: Array, on_triggered: Callable) -> Array[LawnMower]:
	var spawned: Array[LawnMower] = []
	if parent == null:
		return spawned
	for c in parent.get_children():
		if c is LawnMower and is_instance_valid(c):
			c.queue_free()
	var grid: Node = parent.get("grid_manager") as Node
	for r in range(GridManager.ROWS):
		if r in damaged_rows:
			continue
		var mower := LawnMower.new()
		mower.row = r
		mower.position = RoofLayoutHelper.get_mower_rest_pos(grid, r)
		mower.z_index = 4
		if on_triggered.is_valid():
			mower.mower_triggered.connect(on_triggered)
		parent.add_child(mower)
		spawned.append(mower)
	return spawned


func _ready() -> void:
	_shadow = Sprite2D.new()
	_shadow.name = "Shadow"
	_shadow.texture = VisualAssets.get_texture("res://assets/ui/plant_shadow.png")
	_shadow.position = Vector2(0.0, 22.0)
	_shadow.scale = Vector2(0.95, 0.72)
	_shadow.modulate.a = 0.65
	add_child(_shadow)

	_anim = AnimatedSprite2D.new()
	_anim.name = "AnimSprite"
	_anim.sprite_frames = _get_mower_frames()
	_anim.scale = Vector2(1.16, 1.16)
	_anim.play("idle")
	add_child(_anim)
	if get_tree() != null:
		sync_roof_posture(get_tree().get_first_node_in_group("grid_manager"))


func sync_roof_posture(grid: Node) -> void:
	if not RoofLayoutHelper.is_roof_active(grid):
		return
	var rot := WaterUnitVisualHelper.get_roof_mower_slope_rot(grid, position.x)
	if _anim != null:
		_anim.rotation = rot
	if _shadow != null:
		_shadow.rotation = rot
		if not is_running:
			_shadow.position = Vector2(2.0, 19.0)
			_shadow.scale = Vector2(0.80, 0.54)


func _process(delta: float) -> void:
	if not is_running:
		if DisplayServer.get_name() != "headless":
			var ring := get_node_or_null("CleanerWaterRing") as WaterUnitVisualHelper.WaterContactRing
			if ring != null and ring.visible:
				ring.phase += delta * 2.2
				ring.queue_redraw()
		_check_trigger()
		return
	position.x += DRIVE_SPEED * delta
	var grid: Node = get_tree().get_first_node_in_group("grid_manager") if get_tree() != null else null
	if RoofLayoutHelper.is_roof_active(grid):
		position.y = RoofLayoutHelper.get_entity_ground_y(grid, row, position.x) + 4.0
		var target_rot := WaterUnitVisualHelper.get_roof_mower_slope_rot(grid, position.x)
		if _anim != null:
			_anim.rotation = move_toward(_anim.rotation, target_rot, delta * 2.8)
		if _shadow != null:
			_shadow.rotation = move_toward(_shadow.rotation, target_rot, delta * 2.8)
	_smoke_offset += delta * 28.0
	if _anim != null:
		_anim.position.y = sin(_smoke_offset) * 1.3
	_exhaust_timer -= delta
	if _exhaust_timer <= 0.0:
		_exhaust_timer = 0.08
		FeedbackFX.spawn_ring_burst(get_parent(), position + Vector2(-30, -4), Color(0.88, 0.88, 0.85, 0.45), 14.0, 0.22)
	_sweep_row_zombies()
	if position.x >= EXIT_X:
		queue_free()


func _check_trigger() -> void:
	TacticalItemCombat.tick_mower_backfire(self)
	var grid: Node = get_tree().get_first_node_in_group("grid_manager") if get_tree() != null else null
	var trig_x: float = RoofLayoutHelper.get_mower_trigger_x(grid)
	for z in get_tree().get_nodes_in_group("zombies"):
		if not is_instance_valid(z) or not z.is_active:
			continue
		if z.has_method("get_row") and int(z.call("get_row")) == row:
			if z.position.x <= trig_x:
				_activate()
				return


func _activate() -> void:
	if is_running:
		return
	is_running = true
	if _anim != null:
		_anim.play("run")
	var ring := get_node_or_null("CleanerWaterRing") as CanvasItem
	if ring != null:
		ring.visible = false
	var grid: Node = get_tree().get_first_node_in_group("grid_manager") if get_tree() != null else null
	var is_water_row: bool = grid != null and grid.has_method("get_terrain_at") and int(grid.call("get_terrain_at", row, 4)) == TerrainRule.TerrainType.WATER
	if is_water_row and grid != null and WaterUnitVisualHelper.is_waterpark_roof(grid):
		var wl: Variant = grid.get("water_lane_layer")
		if wl != null and is_instance_valid(wl) and wl.has_method("trigger_left_gate"):
			wl.call("trigger_left_gate", row)
		if DisplayServer.get_name() != "headless" and get_parent() != null:
			var gp := Vector2(WaterparkLeftEdgeHelper.BUMPER_X + 6.0, position.y)
			FeedbackFX.spawn_ring_burst(get_parent(), gp, Color(0.86, 0.98, 1.0, 0.85), 34.0, 0.28)
			FeedbackFX.spawn_ring_burst(get_parent(), gp + Vector2(10.0, -4.0), Color(0.72, 0.94, 1.0, 0.70), 22.0, 0.22)
	Sfx.play("pool_cleaner" if is_water_row else "mower_start", 0.03)
	mower_triggered.emit(row)
	FeedbackFX.shake_node(get_parent() as Node2D, 5.5, 0.24)
	if ToolUpgradeService.get_level("mower") >= 2:
		for zv: Variant in get_tree().get_nodes_in_group("zombies"):
			var zb: Node2D = zv as Node2D
			if zb != null and is_instance_valid(zb) and bool(zb.get("is_active")) and zb.has_method("get_row"):
				if absi(int(zb.call("get_row")) - row) == 1 and zb.position.x <= TRIGGER_X + 140.0:
					ZombieControlHelper.apply_controlled_knockback(zb, 50.0)
	_sweep_row_zombies()


func _sweep_row_zombies() -> void:
	for z in get_tree().get_nodes_in_group("zombies"):
		if not is_instance_valid(z) or not z.is_active:
			continue
		if z.has_method("get_row") and int(z.call("get_row")) == row:
			if z.position.x <= position.x + 38.0 and z.position.x >= position.x - 160.0:
				if z.has_method("take_damage"):
					z.set_meta("_skip_warlord_siphon", true)
					if z is ZombieBase and EarlyBossCombat.has_boss_cap(z):
						if not z.has_meta("early_mower_%d" % get_instance_id()): z.set_meta("early_mower_%d" % get_instance_id(),true); EarlyBossCombat.mower(z)
					elif z is ZombieBase and BossMowerGuard.is_mainline_boss(z):
						BossMowerGuard.apply_mower_hit(z, get_instance_id())
					else: z.call("take_damage", 99999.0, "normal")
