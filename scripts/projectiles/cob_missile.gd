extends Node2D
class_name CobMissile

## 玉米加农炮巨型导弹：竖直升空 → 高空俯冲砸向目标格 → 原版爆米花 3×3 毁灭爆炸

const MISSILE_TEX_PATH := "res://assets/plants/cob_cannon/cob_missile.png"
const TARGET_TEX_PATH := "res://assets/ui/cob_target.png"
const SHADOW_TEX_PATH := "res://assets/ui/cob_target_shadow.png"
const POPCORN_DIR := "res://assets/effects/popcorn"

const ASCENT_DUR := 0.55
const HANG_DUR := 0.30
const DESCENT_DUR := 0.55
const SKY_Y := -180.0

var start_pos: Vector2 = Vector2.ZERO
var target_pos: Vector2 = Vector2.ZERO
var damage: float = 1800.0
var radius: float = 155.0
var source_plant: Node = null

var _elapsed: float = 0.0
var _phase: int = 0
var _sprite: Sprite2D = null
var _reticle: Sprite2D = null
var _reticle_shadow: Sprite2D = null
var _impacted: bool = false


func setup(from_pos: Vector2, to_pos: Vector2, dmg: float, blast_radius: float, src: Node = null) -> void:
	start_pos = from_pos
	target_pos = to_pos
	damage = dmg
	radius = blast_radius
	source_plant = src
	position = Vector2.ZERO
	z_index = 25


func _ready() -> void:
	_reticle_shadow = Sprite2D.new()
	_reticle_shadow.texture = VisualAssets.get_texture(SHADOW_TEX_PATH)
	_reticle_shadow.position = target_pos + Vector2(0.0, 6.0)
	_reticle_shadow.scale = Vector2(1.4, 1.4)
	_reticle_shadow.modulate = Color(1.0, 1.0, 1.0, 0.45)
	_reticle_shadow.z_index = -18
	add_child(_reticle_shadow)

	_reticle = Sprite2D.new()
	_reticle.texture = VisualAssets.get_texture(TARGET_TEX_PATH)
	_reticle.position = target_pos
	_reticle.scale = Vector2(1.25, 1.25)
	_reticle.modulate = Color(1.0, 0.92, 0.92, 0.90)
	_reticle.z_index = -17
	add_child(_reticle)

	_sprite = Sprite2D.new()
	_sprite.texture = VisualAssets.get_texture(MISSILE_TEX_PATH)
	_sprite.position = start_pos
	_sprite.rotation = -PI * 0.5
	_sprite.scale = Vector2(0.95, 0.95)
	add_child(_sprite)


func _process(delta: float) -> void:
	if _impacted:
		return
	var tac := get_tree().get_first_node_in_group("tactical_controller") as TacticalController
	_elapsed += delta * (tac.get_plant_speed_mult() if tac != null else 1.0)
	if _phase == 0:
		var t := clampf(_elapsed / ASCENT_DUR, 0.0, 1.0)
		var ease_t := t * t
		_sprite.position = Vector2(start_pos.x, lerpf(start_pos.y, SKY_Y, ease_t))
		_sprite.rotation = -PI * 0.5
		if _reticle != null:
			var pulse := 1.22 + sin(_elapsed * 18.0) * 0.08
			_reticle.scale = Vector2(pulse, pulse)
		if t >= 1.0:
			_phase = 1
			_elapsed = 0.0
			_sprite.visible = false
	elif _phase == 1:
		if _reticle != null:
			var p2 := 1.15 + sin(_elapsed * 22.0) * 0.10
			_reticle.scale = Vector2(p2, p2)
		if _elapsed >= HANG_DUR:
			_phase = 2
			_elapsed = 0.0
			_sprite.visible = true
			_sprite.rotation = PI * 0.5
	elif _phase == 2:
		var t := clampf(_elapsed / DESCENT_DUR, 0.0, 1.0)
		var ease_in := t * t
		_sprite.position = Vector2(target_pos.x, lerpf(SKY_Y, target_pos.y - 12.0, ease_in))
		if _reticle_shadow != null:
			var ss := lerpf(1.45, 0.85, t)
			_reticle_shadow.scale = Vector2(ss, ss)
			_reticle_shadow.modulate.a = lerpf(0.32, 0.85, t)
		if _reticle != null:
			var rs := lerpf(1.18, 0.92, t)
			_reticle.scale = Vector2(rs, rs)
		if t >= 1.0:
			_detonate()


func _detonate() -> void:
	_impacted = true
	var parent := get_parent()
	if parent != null and is_inside_tree():
		_deal_aoe_damage()
		_spawn_popcorn_fx_at(parent)
		Sfx.play("cherry_boom", 0.04, 1.5)
		var gm := get_tree().get_first_node_in_group("game_manager") as Node2D
		if gm != null:
			FeedbackFX.shake_node(gm, 8.5, 0.34)
		FeedbackFX.spawn_ring_burst(parent, target_pos, Color(1.0, 0.86, 0.28, 0.95), radius * 0.95, 0.38)
		FeedbackFX.spawn_floating_text(parent, target_pos + Vector2(0.0, -48.0), "BOOM!", Color(1.0, 0.88, 0.26), 24)
	queue_free()


func _deal_aoe_damage() -> void:
	if not is_inside_tree():
		return
	var tree := get_tree()
	var src_star: int = int(source_plant.get("star_level")) if (source_plant != null and is_instance_valid(source_plant)) else 1
	for z_v in tree.get_nodes_in_group("zombies").duplicate():
		var z := z_v as Node2D
		if z == null or not is_instance_valid(z) or not bool(z.get("is_active")):
			continue
		if z.position.distance_to(target_pos) <= radius:
			var is_boss := bool(z.get("is_boss"))
			if z.has_method("take_damage"):
				var armor_m := (1.40 if src_star >= 4 else (1.25 if src_star >= 3 else 1.0)) if float(z.get("current_armor_health")) > 0.0 else 1.0
				EarlyBossCombat.capped_hit(z, damage * armor_m, "burn", EarlyBossCombat.COB_CAP)
			if is_instance_valid(z) and bool(z.get("is_active")):
				z.position.x = minf(1220.0, z.position.x + (10.0 if is_boss else 28.0))
				if src_star >= 4:
					BuildCombatEngine.apply_stun_to_zombie(z, 1.4, "cob_cannon")
	GraveCombatHelper.damage_graves_in_radius(tree.get_first_node_in_group("grid_manager") as GridManager, target_pos, radius, damage)
	if source_plant != null and is_instance_valid(source_plant):
		var gm := tree.get_first_node_in_group("game_manager")
		if gm != null and gm.get("brain_runtime") != null and gm.get("brain_runtime").has_method("on_plant_fired"):
			gm.get("brain_runtime").call("on_plant_fired", source_plant)


func _spawn_popcorn_fx_at(parent: Node) -> void:
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	sf.add_animation("pop")
	sf.set_animation_speed("pop", 12.0)
	sf.set_animation_loop("pop", false)
	for i in range(5):
		var tex := VisualAssets.get_texture("%s/frame_%02d.png" % [POPCORN_DIR, i])
		if tex != null:
			sf.add_frame("pop", tex)
	if sf.get_frame_count("pop") <= 0:
		return
	var fx := AnimatedSprite2D.new()
	fx.sprite_frames = sf
	fx.position = target_pos + Vector2(0.0, -18.0)
	fx.scale = Vector2(1.55, 1.55)
	fx.z_index = 26
	parent.add_child(fx)
	fx.animation_finished.connect(fx.queue_free)
	fx.play("pop")
