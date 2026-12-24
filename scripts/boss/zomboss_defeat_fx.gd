extends Node2D
class_name ZombossDefeatFX

## Dedicated mech defeat: no regular zombie corpse, no doubled nested driver clock.
const GROUP_NAME := "zomboss_defeat_fx"
const MECH_DEATH_RATE := 1.5 # 12 source fps -> 18 playback fps
const DRIVER_DEATH_RATE := 18.0 / 17.0
const HIT_HOLD := 0.14
const FLAG_HOLD := 1.25
const FADE_DURATION := 0.85
const BURSTS := [[1, "Boss_outerleg_foot"], [12, "Boss_outerarm_hand"], [24, "Boss_innerarm_upper"], [32, "Boss_body2"], [43, "Boss_head"], [57, "Boss_head"], [73, "Boss_body2"], [88, "Boss_outerleg_foot"]]

var mech_origin := Vector2(390.0, 120.0)
var _rig: ZombossReanimPlayer = null
var _driver: ZombossReanimPlayer = null
var _incoming: ZombossReanimPlayer = null
var _withdraw := false
var _phase := "hit"
var _elapsed := 0.0
var _phase_t := 0.0
var _burst_index := 0
var _flag_shown := false
var _fading := false
var _fade_t := 0.0
var _flag_hold_t := 0.0
var _tint := TintCompositor.new()

static func spawn_defeat(parent: Node, origin: Vector2, source: ZombossReanimPlayer = null, withdraw: bool = false) -> ZombossDefeatFX:
	if parent == null: return null
	var fx := ZombossDefeatFX.new()
	fx.name = "ZombossDefeatFX"; fx.mech_origin = origin
	fx._incoming = source; fx._withdraw = withdraw
	fx.z_index = 5
	parent.add_child(fx)
	return fx

static func is_playing(tree: SceneTree) -> bool:
	return tree != null and tree.get_first_node_in_group(GROUP_NAME) != null

func _ready() -> void:
	add_to_group(GROUP_NAME)
	global_position = mech_origin
	if is_instance_valid(_incoming):
		_rig = _incoming; _driver = _rig.driver_player
		_rig.reparent(self, true) # Keep exact lethal-hit pose/world transform.
	else:
		_driver = ZombossReanimPlayer.new()
		_driver.load_reanim("res://assets/zombies/dr_zomboss/reanim_driver.json")
		_driver.play_anim("anim_drive", true)
		_rig = ZombossReanimPlayer.new()
		_rig.load_reanim("res://assets/zombies/dr_zomboss/reanim_boss.json")
		_rig.play_anim("anim_idle", true)
		_rig.driver_player = _driver
		add_child(_rig)
	_incoming = null
	_rig.manual_tick = true; _rig.set_process(false)
	_rig.set_damage_stage(2); _rig.set_glow_mode("none")
	_tint.play_hit_flash(self, _rig, Color(1.65, 1.42, 1.24, 1.0), HIT_HOLD)
	if DisplayServer.get_name() != "headless":
		Sfx.play("boss_explosion", 0.02, 0.0)

func _exit_tree() -> void:
	if _rig != null and is_instance_valid(_rig): _rig.dispose()
	_rig = null; _driver = null

func _begin_death() -> void:
	_phase = "collapse"; _phase_t = 0.0
	_rig.back_arm_offset = Vector2.ZERO; _rig.rv_damaged = false
	_rig.play_anim("anim_death", false, MECH_DEATH_RATE, 0.16)
	_driver.play_anim("anim_death", false, DRIVER_DEATH_RATE, 0.12)

func _process(delta: float) -> void:
	_elapsed += delta; _phase_t += delta
	match _phase:
		"hit":
			if _phase_t < HIT_HOLD: return
			if _withdraw:
				_phase = "withdraw"; _phase_t = 0.0
				if _rig.current_anim != "anim_head_leave":
					_rig.play_anim("anim_head_leave", false, 1.5, 0.18)
				else: _rig.playing = true
				_driver.play_anim("anim_damage", false, 1.0, 0.12)
			else: _begin_death()
		"withdraw":
			_rig.advance_time(delta); _driver.advance_time(delta)
			if _rig.is_anim_finished(): _begin_death()
		"collapse":
			_rig.advance_time(delta); _driver.advance_time(delta)
			while _burst_index < BURSTS.size() and _rig.frame_f >= float(BURSTS[_burst_index][0]):
				_spawn_explosion_burst(str(BURSTS[_burst_index][1]))
				_burst_index += 1
			if _driver.current_anim == "anim_death" and _driver.is_anim_finished():
				_driver.play_anim("anim_flag", false)
				_flag_shown = true
				_show_white_flag_banner()
			elif _driver.current_anim == "anim_flag" and _driver.is_anim_finished():
				_driver.play_anim("anim_flag_loop", true)
			if _rig.is_anim_finished() and _driver.current_anim == "anim_flag_loop":
				_phase = "surrender"; _phase_t = 0.0
		"surrender":
			_driver.advance_time(delta)
			_rig.queue_redraw()
			_flag_hold_t += delta
			if _flag_hold_t >= FLAG_HOLD:
				_phase = "fade"; _fading = true; _fade_t = 0.0
		"fade":
			_driver.advance_time(delta); _rig.queue_redraw()
			_fade_t += delta
			_tint.set_factor("defeat_fade", Color(1.0, 1.0, 1.0, clampf(1.0 - _fade_t / FADE_DURATION, 0.0, 1.0)), _rig)
			if _fade_t >= FADE_DURATION:
				remove_from_group(GROUP_NAME)
				queue_free()

func _spawn_explosion_burst(track: String) -> void:
	if DisplayServer.get_name() == "headless" or get_parent() == null: return
	var pos := _rig.get_track_world_pos(track)
	if pos.distance_to(mech_origin) < 20.0: pos = _rig.get_track_world_pos("Boss_outerleg_foot")
	pos = Vector2(clampf(pos.x, 850.0, 1180.0), clampf(pos.y, 110.0, 590.0))
	if ResourceLoader.exists("res://assets/zombies/dr_zomboss/fx/boss_explosion_1.png"):
		var burst := _ExplosionBurst.new()
		add_child(burst); burst.global_position = pos
	else: FeedbackFX.spawn_ring_burst(get_parent(), pos, Color(1.0, 0.62, 0.22, 0.92), 86.0, 0.34)
	FeedbackFX.shake_node(get_parent() as Node2D, 6.0, 0.22)
	var gfx := BossGroundFXLayer.ensure(get_parent())
	if gfx != null and not ResourceLoader.exists("res://assets/zombies/dr_zomboss/fx/zomboss_debris.png"): gfx.spawn_debris(pos, Color(0.95, 0.56, 0.20), 10, 170.0, "chunk")
	Sfx.play("boss_explosion", 0.08, -3.5)

func _show_white_flag_banner() -> void:
	if DisplayServer.get_name() == "headless" or get_parent() == null: return
	var pos := _rig.get_track_world_pos("Boss_head2")
	FeedbackFX.spawn_floating_text(get_parent(), Vector2(clampf(pos.x, 800.0, 1120.0), clampf(pos.y - 75.0, 130.0, 530.0)), "僵王博士举白旗投降!", Color(1.0, 0.96, 0.72), 20)

class _ExplosionBurst extends Node2D:
	var frames: Array[Texture2D] = []
	var cloud: Texture2D = null
	var debris: Texture2D = null
	var t := 0.0
	var bits: Array[Dictionary] = []
	func _ready() -> void:
		z_index = 1
		for i in range(1, 4):
			frames.append(load("res://assets/zombies/dr_zomboss/fx/boss_explosion_%d.png" % i) as Texture2D)
		cloud = load("res://assets/zombies/dr_zomboss/fx/explosion_cloud.png") as Texture2D
		debris = load("res://assets/zombies/dr_zomboss/fx/zomboss_debris.png") as Texture2D
		var rng := RandomNumberGenerator.new()
		rng.seed = 6781 + int(global_position.x + global_position.y)
		for i in range(5):
			bits.append({"vel": Vector2(rng.randf_range(-145.0, 135.0), rng.randf_range(-235.0, -120.0)), "size": rng.randf_range(28.0, 42.0), "rot": rng.randf_range(-5.0, 5.0), "index": i})
	func _process(delta: float) -> void:
		t += delta
		queue_redraw()
		if t >= 0.95: queue_free()
	func _draw() -> void:
		if t < 0.26 and frames.size() == 3:
			var frame := mini(2, floori(t / 0.085))
			var tex := frames[frame]
			if tex != null:
				var size := 135.0 + 70.0 * t / 0.26
				draw_texture_rect(tex, Rect2(Vector2(-size, -size) * 0.5, Vector2(size, size)), false, Color(1.0, 1.0, 1.0, 1.0 - maxf(0.0, t-0.17)/0.09))
		if cloud != null and t >= 0.12:
			var s := 77.0 + 145.0 * t
			var c := Vector2(-s*0.5, -s*0.5-50.0*t)
			draw_texture_rect(cloud, Rect2(c, Vector2(s,s)), false, Color(0.87,0.83,0.79,clampf(1.0-(t-0.12)/0.83,0.0,0.8)))
		if debris != null:
			var cell_w := float(debris.get_width()) / 5.0
			for bit: Dictionary in bits:
				var v := bit["vel"] as Vector2
				var pos := v*t + Vector2(0.0, 290.0*t*t)
				var s := float(bit["size"])
				draw_set_transform(pos, float(bit["rot"])*t, Vector2.ONE)
				draw_texture_rect_region(debris, Rect2(Vector2(-s*0.5,-s*0.5),Vector2(s,s)), Rect2(Vector2(float(bit["index"])*cell_w,0.0),Vector2(cell_w,float(debris.get_height()))), Color(1.0,1.0,1.0,clampf((0.95-t)/0.25,0.0,1.0)))
			draw_set_transform(Vector2.ZERO)

