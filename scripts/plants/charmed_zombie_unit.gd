extends Node2D
class_name CharmedZombieUnit

## 独立友方魅惑僵尸（不改动 zombie_base.gd），向右行进并与敌方僵尸锁步互啃

const CHARM_TINT: Color = Color(1.0, 0.56, 0.96, 1.0)

var row: int = 0
var max_health: float = 270.0
var current_health: float = 270.0
var bite_damage: float = 40.0
var bite_interval: float = 0.75
var move_speed: float = 44.0
var is_active: bool = true

var _sprite: Sprite2D = null
var _anim_sprite: AnimatedSprite2D = null
var _shadow_sprite: Sprite2D = null
var _walk_anim: String = "walk"
var _eat_anim: String = "eat"
var _bite_timer: float = 0.0
var _target: Node2D = null
var _attackers: Dictionary = {}
var _tint_comp: TintCompositor = TintCompositor.new()


func setup(tex: Texture2D, hp: float, dmg: float, spd: float, p_row: int) -> void:
	row = p_row
	max_health = maxf(120.0, hp)
	current_health = max_health
	bite_damage = maxf(25.0, dmg)
	move_speed = maxf(28.0, spd)
	z_index = 2
	_sprite = Sprite2D.new()
	_sprite.texture = tex
	_sprite.flip_h = true
	_sprite.position = Vector2(0.0, -24.0)
	_tint_comp.set_base(CHARM_TINT, _sprite)
	add_child(_sprite)
	add_to_group("charmed_zombies")


func setup_from_zombie(zb: Node, hp: float, dmg: float, spd: float, p_row: int) -> void:
	var src_anim: AnimatedSprite2D = zb.get("anim_sprite") as AnimatedSprite2D if (zb != null and is_instance_valid(zb)) else null
	if src_anim == null or src_anim.sprite_frames == null:
		var zd: ZombieData = zb.get("zombie_data") as ZombieData if (zb != null and is_instance_valid(zb)) else null
		setup(ZombieVisualAssets.get_zombie_portrait(zd.zombie_id) if zd != null else null, hp, dmg, spd, p_row)
		return
	row = p_row
	max_health = maxf(120.0, hp)
	current_health = max_health
	bite_damage = maxf(25.0, dmg)
	move_speed = maxf(28.0, spd)
	z_index = 2

	var zb_scale: Vector2 = (zb as Node2D).scale if zb is Node2D else Vector2.ONE
	var src_shadow: Sprite2D = zb.get("shadow_sprite") as Sprite2D if (zb != null and is_instance_valid(zb)) else null
	_shadow_sprite = Sprite2D.new()
	_shadow_sprite.name = "Shadow"
	_shadow_sprite.texture = src_shadow.texture if (src_shadow != null and src_shadow.texture != null) else VisualAssets.get_texture("res://assets/ui/plant_shadow.png")
	_shadow_sprite.position = Vector2(-src_shadow.position.x * zb_scale.x, src_shadow.position.y * zb_scale.y) if src_shadow != null else Vector2(-4.0, 38.0)
	_shadow_sprite.scale = Vector2(absf(src_shadow.scale.x * zb_scale.x), absf(src_shadow.scale.y * zb_scale.y)) if src_shadow != null else Vector2(0.95, 0.85)
	_shadow_sprite.modulate = Color(1.0, 1.0, 1.0, 0.72)
	add_child(_shadow_sprite)

	var x_sign: float = 1.0 if src_anim.flip_h else -1.0
	var frames: SpriteFrames = src_anim.sprite_frames
	_anim_sprite = AnimatedSprite2D.new()
	_anim_sprite.name = "AnimSprite"
	_anim_sprite.sprite_frames = frames
	_anim_sprite.centered = src_anim.centered
	_anim_sprite.offset = Vector2(src_anim.offset.x * x_sign, src_anim.offset.y)
	_anim_sprite.position = Vector2(src_anim.position.x * x_sign * zb_scale.x, src_anim.position.y * zb_scale.y)
	_anim_sprite.scale = Vector2(absf(src_anim.scale.x * zb_scale.x), absf(src_anim.scale.y * zb_scale.y))
	_anim_sprite.flip_h = true
	_tint_comp.set_base(CHARM_TINT, _anim_sprite)
	add_child(_anim_sprite)

	var z_base: ZombieBase = zb as ZombieBase
	var w_cand: String = ZombieDamageVisuals.get_anim_name(z_base, ZombieTraits.get_walk_anim(z_base)) if z_base != null else "walk"
	var e_cand: String = ZombieDamageVisuals.get_anim_name(z_base, ZombieTraits.get_eat_anim(z_base)) if z_base != null else "eat"
	_walk_anim = w_cand if frames.has_animation(w_cand) else ("walk" if frames.has_animation("walk") else str(src_anim.animation))
	_eat_anim = e_cand if frames.has_animation(e_cand) else ("eat" if frames.has_animation("eat") else _walk_anim)
	if frames.has_animation(_walk_anim):
		_anim_sprite.play(_walk_anim)
	add_to_group("charmed_zombies")


func _sync_anim(want_eat: bool) -> void:
	if _anim_sprite == null or _anim_sprite.sprite_frames == null:
		return
	var target_anim: String = _eat_anim if want_eat else _walk_anim
	if _anim_sprite.sprite_frames.has_animation(target_anim) and _anim_sprite.animation != target_anim:
		_anim_sprite.play(target_anim)


static func _read_float(obj: Object, prop: String, fallback: float = 0.0) -> float:
	if obj == null:
		return fallback
	var v: Variant = obj.get(prop)
	return float(v) if (v is float or v is int) else fallback


static func _get_enemy_bite_damage(z: Node) -> float:
	if z == null or not is_instance_valid(z):
		return 15.0
	var zd: ZombieData = z.get("zombie_data") as ZombieData
	var base_d: float = zd.attack_damage if zd != null else _read_float(z, "bite_damage", 20.0)
	var dmg_m: float = _read_float(z, "custom_dmg_mult", 1.0)
	return maxf(15.0, base_d * dmg_m * 0.65)


func _is_duel_owned_by_other(z: Node) -> bool:
	if not z.has_meta("charmed_duel_owner"):
		return false
	var oid: int = int(z.get_meta("charmed_duel_owner", 0))
	if oid == 0 or oid == get_instance_id():
		return false
	if not is_instance_id_valid(oid):
		return false
	var owner_obj: Object = instance_from_id(oid)
	return owner_obj != null and is_instance_valid(owner_obj) and bool(owner_obj.get("is_active"))


func _sync_enemy_anim(z: Node, want_eat: bool) -> void:
	if not (z is ZombieBase):
		return
	var zb: ZombieBase = z as ZombieBase
	if zb.anim_sprite == null or zb.anim_sprite.sprite_frames == null:
		return
	var cur: String = str(zb.anim_sprite.animation)
	if cur in ZombieDamageVisuals.TRANSIENT_ANIMS or ZombieCanalCombatVisuals.is_baked_transient(cur) or ZombieNewMechVisuals.is_transient(cur):
		return
	if ZombieQueenVisuals.has_pose(zb) or ZombieMarshalVisuals.has_pose(zb):
		return
	if not want_eat and zb.is_eating:
		return
	var base_act: String = ZombieTraits.get_eat_anim(zb) if want_eat else ZombieTraits.get_walk_anim(zb)
	var target_anim: String = ZombieDamageVisuals.get_anim_name(zb, base_act)
	if zb.anim_sprite.sprite_frames.has_animation(target_anim) and zb.anim_sprite.animation != target_anim:
		zb.anim_sprite.play(target_anim)


static func _resolve_enemy(id: int) -> Node2D:
	if id == 0 or not is_instance_id_valid(id):
		return null
	var obj: Object = instance_from_id(id)
	return obj as Node2D if (obj != null and is_instance_valid(obj)) else null


static func _is_unengageable(z: Node) -> bool:
	if ZombieExtendedTraits.is_flying(z) or ZombieExtendedTraits.is_underground(z) or ZombiePansidongRappler.is_airborne(z):
		return true
	var st: Variant = z.get("trait_state")
	return st is Dictionary and bool((st as Dictionary).get("vaulting", false))


func _engage_enemy(z: Node2D) -> void:
	if z == null or not is_instance_valid(z) or _is_duel_owned_by_other(z):
		return
	var sf: Variant = z.get("speed_factors")
	if sf is FactorComposer:
		(sf as FactorComposer).set_factor("charmed_duel", 0.0)
	z.set_meta("charmed_duel_active", true)
	z.set_meta("charmed_duel_owner", get_instance_id())
	_sync_enemy_anim(z, true)
	var zid: int = z.get_instance_id()
	if not _attackers.has(zid):
		var cd: float = ZombieTraits.get_bite_cooldown(z as ZombieBase) if z is ZombieBase else bite_interval
		_attackers[zid] = minf(0.2, maxf(0.25, cd))


func _release_enemy(z: Node) -> void:
	if z == null or not is_instance_valid(z):
		return
	if _is_duel_owned_by_other(z):
		return
	var sf: Variant = z.get("speed_factors")
	if sf is FactorComposer:
		(sf as FactorComposer).clear_factor("charmed_duel")
	if z.has_meta("charmed_duel_active"):
		z.remove_meta("charmed_duel_active")
	if z.has_meta("charmed_duel_owner"):
		z.remove_meta("charmed_duel_owner")
	if bool(z.get("is_active")) and not bool(z.get("is_stunned")):
		_sync_enemy_anim(z, false)


func _release_target() -> void:
	_target = null


func _release_all() -> void:
	for k in _attackers.keys():
		_release_enemy(_resolve_enemy(int(k)))
	_attackers.clear()
	_target = null


func _sync_attackers(delta: float) -> void:
	for k in _attackers.keys():
		var a: Node2D = _resolve_enemy(int(k))
		if a == null or not bool(a.get("is_active")) or bool(a.get("is_stunned")) or _is_unengageable(a) or a.position.x < position.x - 24.0 or a.position.x > position.x + 72.0:
			_attackers.erase(k)
			if a != null:
				_release_enemy(a)
	for zv in ZombieSpatialCache.get_in_row(get_tree(), row):
		var z := zv as Node2D
		if z == null or not is_instance_valid(z) or not bool(z.get("is_active")) or bool(z.get("is_stunned")) or _is_unengageable(z):
			continue
		if z == _target or (z.position.x >= position.x - 16.0 and z.position.x <= position.x + 56.0):
			_engage_enemy(z)
	for k in _attackers.keys():
		if not is_active:
			return
		var a: Node2D = _resolve_enemy(int(k))
		if a == null or not bool(a.get("is_active")):
			continue
		_sync_enemy_anim(a, true)
		var t: float = float(_attackers[k]) - delta
		if t <= 0.0:
			var zb := a as ZombieBase
			var cd: float = maxf(0.25, ZombieTraits.get_bite_cooldown(zb) if zb != null else bite_interval)
			_attackers[k] = cd
			Sfx.play(ZombieCanalCombatVisuals.melee_sfx(zb) if zb != null else "zombie_chomp", 0.12, -5.0)
			take_damage(_get_enemy_bite_damage(a))
			if not is_active:
				return
		else:
			_attackers[k] = t


func take_damage(amount: float) -> void:
	if not is_active:
		return
	current_health -= maxf(0.0, amount)
	if current_health <= 0.0:
		is_active = false
		_release_all()
		queue_free()
		return
	var vis: CanvasItem = _anim_sprite if _anim_sprite != null else _sprite
	if vis != null and amount > 0.0:
		_tint_comp.play_hit_flash(self, vis, Color(1.65, 1.35, 1.75, 1.0), 0.09)


func _process(delta: float) -> void:
	if not is_active:
		return
	if _target == null or not is_instance_valid(_target) or not bool(_target.get("is_active")) or absf(_target.position.x - position.x) > 72.0:
		_release_target()
		_target = _find_enemy()
	_sync_attackers(delta)
	if not is_active:
		return
	if _target != null:
		_sync_anim(true)
		_bite_timer -= delta
		if _bite_timer <= 0.0:
			_bite_timer = bite_interval
			Sfx.play("zombie_chomp", 0.12, -6.0)
			if _target.has_method("take_damage"):
				_target.call("take_damage", bite_damage, "normal")
			if not is_instance_valid(_target) or not bool(_target.get("is_active")):
				var dead_id: int = _target.get_instance_id() if is_instance_valid(_target) else 0
				_release_target()
				if dead_id != 0:
					_attackers.erase(dead_id)
				_sync_anim(false)
		return
	_sync_anim(false)
	position.x += move_speed * delta
	if position.x > 1320.0:
		is_active = false
		_release_all()
		queue_free()


func _find_enemy() -> Node2D:
	var best: Node2D = null
	var best_d: float = 52.0
	for zv in ZombieSpatialCache.get_in_row(get_tree(), row):
		var z := zv as Node2D
		if z == null or not is_instance_valid(z) or not bool(z.get("is_active")) or _is_unengageable(z):
			continue
		var d: float = absf(z.position.x - position.x)
		if d <= best_d:
			best_d = d
			best = z
	return best


func _exit_tree() -> void:
	_release_all()
