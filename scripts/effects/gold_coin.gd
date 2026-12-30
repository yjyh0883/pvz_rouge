extends Area2D
class_name GoldCoin

## 战斗内掉落金币实体（仅宝藏雪人掉落，鼠标悬停自动吸附，波末全额收取）

var gold_amount: int = 8
var is_from_yeti: bool = true
var is_silver: bool = false
var collected: bool = false
var lifetime: float = 14.0
var _vel: Vector2 = Vector2.ZERO
var _ground_y: float = 0.0
var _hover_delay: float = 0.14
var _sprite: Sprite2D = null

const COIN_TEX_PATH := "res://assets/ui/coin_gold.png"
static var _fallback_tex: ImageTexture = null


static func get_coin_texture() -> Texture2D:
	var tex := VisualAssets.get_texture(COIN_TEX_PATH)
	if tex != null:
		return tex
	if _fallback_tex == null:
		var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		img.fill(Color(1.0, 0.86, 0.22, 1.0))
		_fallback_tex = ImageTexture.create_from_image(img)
	return _fallback_tex


func _ready() -> void:
	z_index = 46
	add_to_group("gold_coins")
	var cs := CollisionShape2D.new()
	var sh := CircleShape2D.new(); sh.radius = 44.0
	cs.shape = sh; add_child(cs)
	_sprite = Sprite2D.new()
	var tex_p := "res://assets/effects/coin_silver.png" if is_silver else COIN_TEX_PATH
	var tex := VisualAssets.get_texture(tex_p)
	_sprite.texture = tex if tex != null else get_coin_texture()
	_sprite.scale = Vector2(0.86, 0.86) if is_silver else Vector2(0.82, 0.82)
	add_child(_sprite)
	_ground_y = minf(635.0, position.y + randf_range(12.0, 32.0))
	_vel = Vector2(randf_range(-52.0, 52.0), randf_range(-165.0, -110.0))


func _try_collect_screen_pos(screen_pos: Vector2) -> bool:
	var wpos: Vector2 = get_canvas_transform().affine_inverse() * screen_pos
	if wpos.distance_to(global_position) <= PlatformProfile.get_pickup_radius(76.0):
		collect()
		MobileTouchHelper.mark_pickup_consumed()
		return true
	return false


func _input(event: InputEvent) -> void:
	if collected or _hover_delay > 0.0:
		return
	if event is InputEventMouseMotion:
		_try_collect_screen_pos((event as InputEventMouseMotion).position)
	elif event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		if _try_collect_screen_pos((event as InputEventScreenTouch).position) and PlatformProfile.is_mobile():
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		_try_collect_screen_pos((event as InputEventScreenDrag).position)


func _process(delta: float) -> void:
	var real_dt := delta / maxf(0.05, Engine.time_scale)
	if collected:
		return
	_hover_delay = maxf(0.0, _hover_delay - real_dt)
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()
		return
	if lifetime < 2.5:
		modulate.a = 0.50 + 0.50 * absf(sin(lifetime * 10.0))

	if position.y < _ground_y or _vel.y < 0.0:
		_vel.y += 420.0 * delta
		position += _vel * delta
		if position.y >= _ground_y and _vel.y > 0.0:
			position.y = _ground_y
			_vel = Vector2(_vel.x * 0.35, -_vel.y * 0.32 if absf(_vel.y) > 45.0 else 0.0)

	if _hover_delay <= 0.0:
		var mpos := get_global_mouse_position()
		if mpos.length_squared() > 4.0 and mpos.distance_to(global_position) <= PlatformProfile.get_pickup_radius(76.0):
			collect()


func collect() -> void:
	if collected:
		return
	collected = true
	Sfx.play("gold_collect", 0.08, -2.0)
	RunData.add_gold(gold_amount)
	if is_from_yeti:
		RunData.wave_yeti_gold += gold_amount
	if get_parent():
		FeedbackFX.spawn_ring_burst(get_parent(), position, Color(1.0, 0.86, 0.22, 0.92), 38.0, 0.20)
		FeedbackFX.spawn_floating_text(get_parent(), position + Vector2(0, -16), "+%dG" % gold_amount, Color(1.0, 0.90, 0.25), 17, 56)
	var tw := create_tween().set_parallel(true)
	tw.set_speed_scale(1.0 / maxf(0.05, Engine.time_scale))
	tw.tween_property(self, "position", Vector2(846, 40), 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale", Vector2(0.42, 0.42), 0.32)
	tw.tween_property(self, "modulate:a", 0.25, 0.32)
	tw.chain().tween_callback(queue_free)
