extends RefCounted
class_name ZombieDeathFX

## 原版 PVZ 僵尸受损与死亡视觉特效工厂
## 全程使用原版 PvZ 帧动画与解包部件：
##   - 半血掉臂：原版完整手臂贴图 (zombie_arm.png / jackbox_arm.png) 抛落弹跳
##   - 护甲击碎：原版破损防具贴图 (cone_broken / bucket_broken / screendoor_broken / football_helmet_broken / newspaper_broken)
##   - 正常/寒霜死亡：原版掉头动画 (head_drop) + 无头蹒跚 (lost_head_walk/eat) -> 原版倒地 (die)
##   - 爆破/烈焰死亡：原版焦黑化灰序列 (boom_die)

const PARTS_DIR := "res://assets/zombies/parts/"
static var _part_cache: Dictionary = {}


static func _load_part(file_name: String) -> Texture2D:
	if _part_cache.has(file_name):
		return _part_cache[file_name]
	var path := PARTS_DIR + file_name
	var tex: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	_part_cache[file_name] = tex
	return tex


class _PhysicsDebris extends Node2D:
	var vel: Vector2 = Vector2.ZERO
	var rot_spd: float = 0.0
	var ground_y: float = 0.0
	var bounces_left: int = 1
	var age: float = 0.0
	var max_age: float = 0.95
	var tex: Texture2D = null
	var tint: Color = Color.WHITE
	var sprite_scale: Vector2 = Vector2.ONE
	var parts: Array = []

	func _ready() -> void:
		z_index = 6

	func _process(delta: float) -> void:
		age += delta
		vel.y += 560.0 * delta
		position += vel * delta
		rotation += rot_spd * delta
		if position.y >= ground_y:
			position.y = ground_y
			if bounces_left > 0:
				bounces_left -= 1
				vel.y = -absf(vel.y) * 0.36
				vel.x *= 0.60
				rot_spd *= 0.45
			else:
				vel = Vector2.ZERO
				rot_spd = 0.0
		if age >= max_age * 0.65:
			modulate.a = clampf(1.0 - (age - max_age * 0.65) / (max_age * 0.35), 0.0, 1.0)
		if age >= max_age:
			queue_free()

	func _draw() -> void:
		if not parts.is_empty():
			for p in parts:
				var pt: Texture2D = (p as Dictionary).get("tex", null)
				if pt == null:
					continue
				var sc := float((p as Dictionary).get("scale", 1.0)) * sprite_scale.x
				draw_set_transform((p as Dictionary).get("offset", Vector2.ZERO), float((p as Dictionary).get("rot", 0.0)), Vector2(sc, sc))
				draw_texture(pt, -pt.get_size() * 0.5, tint)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			return
		if tex != null:
			var sz := tex.get_size() * sprite_scale
			draw_texture_rect(tex, Rect2(-sz * 0.5, sz), false, tint)


class _PvzOneShotAnim extends AnimatedSprite2D:
	var hold_after: float = 0.25
	var fade_dur: float = 0.30
	var _finished: bool = false
	var _after_timer: float = 0.0

	func _ready() -> void:
		animation_finished.connect(_on_anim_done)

	func _on_anim_done() -> void:
		_finished = true
		_after_timer = 0.0

	func _process(delta: float) -> void:
		if not _finished:
			return
		_after_timer += delta
		if _after_timer >= hold_after:
			var ft := (_after_timer - hold_after) / maxf(0.05, fade_dur)
			modulate.a = clampf(1.0 - ft, 0.0, 1.0)
			if ft >= 1.0:
				queue_free()


class _PvzDeathCorpse extends AnimatedSprite2D:
	var stagger_dur: float = 0.38
	var stagger_speed: float = 16.0
	var move_dir: float = -1.0
	var die_offset: Vector2 = Vector2.ZERO
	var hold_after: float = 0.30
	var fade_dur: float = 0.35
	var _phase: int = 0
	var _timer: float = 0.0

	func _ready() -> void:
		z_index = 4
		animation_finished.connect(_on_anim_done)

	func _on_anim_done() -> void:
		if _phase == 1:
			_phase = 2
			_timer = 0.0

	func _process(delta: float) -> void:
		_timer += delta
		if _phase == 0:
			position.x += move_dir * stagger_speed * delta
			if _timer >= stagger_dur:
				_phase = 1
				_timer = 0.0
				position += die_offset
				if sprite_frames != null and sprite_frames.has_animation("die"):
					play("die")
				else:
					_phase = 2
		elif _phase == 2:
			if _timer >= hold_after:
				var ft := (_timer - hold_after) / maxf(0.05, fade_dur)
				modulate.a = clampf(1.0 - ft, 0.0, 1.0)
				if ft >= 1.0:
					queue_free()


static func spawn_arm_drop(parent: Node, world_pos: Vector2, tint: Color = Color.WHITE, zombie_id: String = "basic", z_scale: Vector2 = Vector2.ONE) -> void:
	if parent == null:
		return
	var layout := ZombieVisualAssets.get_sprite_layout(zombie_id)
	var arm_name := str(layout.get("arm_part", ""))
	if (zombie_id in ZombieVisualAssets.NEW_MECH_IDS) or arm_name == "":
		ZombieCustomDeathFX.spawn_cloth_hit_puff(parent, world_pos, tint, z_scale)
		return
	var arm_tex := _load_part(arm_name)
	if arm_tex == null:
		arm_tex = _load_part("zombie_arm_upper.png")
	var d := _PhysicsDebris.new()
	d.tint = tint
	d.sprite_scale = z_scale * (0.64 if zombie_id=="frontyard_tackle_captain" else 0.78)
	if arm_tex != null:
		d.parts = [{"tex": arm_tex, "offset": Vector2.ZERO, "rot": -0.15, "scale": 1.0}]
	d.position = world_pos + (layout.get("arm_offset", Vector2(-8, -14)) as Vector2) * z_scale
	d.ground_y = world_pos.y + (26.0 if zombie_id == ZombieMarshalVisuals.ID else 34.0) * z_scale.y
	d.vel = Vector2(randf_range(-74.0, -38.0) if zombie_id in [ZombieQueenVisuals.ID, ZombieMarshalVisuals.ID, ZombieLongneck.ID, "baiguling_banner", "baiguling_acolyte", "baiguling_lord", "canal_lifeguard", "canal_sailor", "canal_diver", "frontyard_tackle_captain"] else randf_range(38.0, 74.0), randf_range(-165.0, -130.0))
	d.rot_spd = randf_range(5.5, 9.0)
	d.max_age = 0.95
	parent.add_child(d)


static func spawn_armor_pop(parent: Node, world_pos: Vector2, armor_id: String, tint: Color = Color.WHITE, z_scale: Vector2 = Vector2.ONE) -> void:
	if parent == null or armor_id == "digger":
		return
	var layout := ZombieVisualAssets.get_sprite_layout(armor_id)
	var part_file := _get_broken_armor_file(armor_id)
	if part_file == "":
		ZombieCustomDeathFX.spawn_custom_armor_shatter(parent, world_pos, armor_id, z_scale)
		return
	var tex := _load_part(part_file)
	var d := _PhysicsDebris.new()
	d.tex = tex
	d.tint = tint
	d.sprite_scale = z_scale * (0.64 if armor_id=="frontyard_tackle_captain" else 0.78)
	d.position = world_pos + (layout.get("armor_offset", Vector2(0, -46)) as Vector2) * z_scale
	d.ground_y = world_pos.y + 36.0 * z_scale.y
	d.vel = Vector2(randf_range(40.0, 96.0), randf_range(-215.0, -165.0))
	d.rot_spd = randf_range(-10.0, 10.0)
	d.max_age = 0.95
	parent.add_child(d)


static func _get_broken_armor_file(armor_id: String) -> String:
	var dlc_b := ZombieDlcCatalog.get_armor_part_file(armor_id, "broken"); if dlc_b != "": return dlc_b
	if armor_id == "canal_diver": return "canal_diver_broken.png"
	if armor_id == "frost_bucket": return "frost_bucket_broken.png"
	if armor_id == "frost_cone":
		return "frost_cone_broken.png"
	if "bucket" in armor_id:
		return "bucket_broken.png"
	if armor_id == "screendoor":
		return "screendoor_broken.png"
	if armor_id == "football": return "football_helmet_broken.png"
	if armor_id == "frontyard_tackle_captain": return "frontyard_tackle_captain_helmet_shell.png"
	if armor_id == "newspaper":
		return "newspaper_broken.png"
	if armor_id == "ladder":
		return "ladder_broken.png"
	if armor_id == "bobsled":
		return "bobsled_broken.png"
	if armor_id == "cone":
		return "cone_broken.png"
	return ""

static func get_armor_damage_part(armor_id: String, stage: int) -> Texture2D:
	var s := clampi(stage, 1, 2)
	var dlc_d := ZombieDlcCatalog.get_armor_part_file(armor_id, "dmg%d" % s); if dlc_d != "": return _load_part(dlc_d)
	if armor_id == "frost_bucket":
		return _load_part("frost_bucket_dmg%d.png" % s)
	if armor_id == "frost_cone":
		return _load_part("frost_cone_dmg%d.png" % s)
	if "bucket" in armor_id:
		return _load_part("bucket_dmg%d.png" % s)
	if armor_id == "screendoor":
		return _load_part("screendoor_dmg%d.png" % s)
	if armor_id == "football": return _load_part("football_helmet_dmg%d.png" % s)
	if armor_id == "frontyard_tackle_captain": return _load_part("frontyard_tackle_captain_helmet_chip.png")
	if armor_id == "newspaper":
		return _load_part("newspaper_dmg%d.png" % s)
	return _load_part("cone_dmg%d.png" % s)


static func spawn_normal_death(parent: Node, world_pos: Vector2, frame_tex: Texture2D, tint: Color, z_scale: Vector2, is_ice: bool = false, zombie_id: String = "basic", was_eating: bool = false, sprite_pos: Vector2 = Vector2(-12, -16), sprite_scale: Vector2 = Vector2(0.78, 0.78), flip_h: bool = false) -> void:
	if parent == null: return
	if zombie_id == "yeti_treasure":
		YetiDeathFX.spawn_yeti_death(parent, world_pos, frame_tex, tint, z_scale, sprite_pos, sprite_scale, flip_h, _load_part("yeti_head.png"))
		if is_ice: FeedbackFX.spawn_ring_burst(parent, world_pos + Vector2(0, -14), Color(0.50, 0.92, 1.0, 0.92), 54.0, 0.32)
		return
	var layout := ZombieVisualAssets.get_sprite_layout(zombie_id)
	var df := ZombieVisualAssets.get_death_frames(zombie_id)
	if not df.has_animation("die") or zombie_id in ["canal_diver", "canal_sailor", "canal_lifeguard"]:
		ZombieCustomDeathFX.spawn_self_collapse_death(parent, world_pos, frame_tex, tint, z_scale, sprite_pos, sprite_scale, flip_h, is_ice, false, zombie_id)
		return
	var eff_scale := sprite_scale * z_scale
	var dir_x := 1.0 if flip_h else -1.0
	var sp_adj := Vector2(12.1 if flip_h else -12.1, -13.0) if zombie_id in ["peashooter_zombie", "gatling_zombie", "wallnut_zombie", "jalapeno_zombie"] else Vector2(-sprite_pos.x if flip_h else sprite_pos.x, sprite_pos.y)
	if df.has_animation("head_drop") and zombie_id not in [ZombieQueenVisuals.ID, ZombieMarshalVisuals.ID]:
		var head_anim := _PvzOneShotAnim.new()
		head_anim.z_index = 6; head_anim.sprite_frames = df; head_anim.modulate = tint; head_anim.scale = eff_scale; head_anim.flip_h = flip_h
		var h_off := layout.get("head_offset", Vector2.ZERO) as Vector2
		if flip_h: h_off.x = -h_off.x
		head_anim.position = world_pos + (sp_adj + h_off * sprite_scale) * z_scale
		head_anim.hold_after = 0.25; head_anim.fade_dur = 0.30
		parent.add_child(head_anim); head_anim.play("head_drop")
	elif not (zombie_id in ZombieDlcCatalog.SKIP_LOST_HEAD) and str(layout.get("head_part", "")) != "":
		var head := _PhysicsDebris.new()
		head.tex = _load_part(str(layout.get("head_part", "zombie_head.png")))
		head.tint = tint; head.sprite_scale = z_scale * 0.78
		head.position = world_pos + Vector2(6.0 if flip_h else -6.0, -46.0) * z_scale
		head.ground_y = world_pos.y + 34.0 * z_scale.y
		head.vel = Vector2(-dir_x * randf_range(44.0, 86.0), randf_range(-195.0, -150.0))
		head.rot_spd = -dir_x * randf_range(7.0, 11.0); head.bounces_left = 2; head.max_age = 1.10
		parent.add_child(head)
	var corpse := _PvzDeathCorpse.new()
	corpse.sprite_frames = df; corpse.modulate = tint; corpse.scale = eff_scale; corpse.flip_h = flip_h; corpse.move_dir = dir_x
	corpse.position = world_pos + sp_adj * z_scale
	var d_off := (layout.get("die_offset", Vector2.ZERO) as Vector2) * eff_scale
	if flip_h: d_off.x = -d_off.x
	corpse.die_offset = d_off
	var lh_anim := "lost_head_eat" if (was_eating and df.has_animation("lost_head_eat")) else "lost_head_walk"
	parent.add_child(corpse)
	if df.has_animation(lh_anim): corpse.play(lh_anim)
	else:
		corpse._phase = 1
		if df.has_animation("die"): corpse.play("die")
	if is_ice: FeedbackFX.spawn_ring_burst(parent, world_pos + Vector2(0, -14), Color(0.50, 0.92, 1.0, 0.92), 54.0, 0.32)


static func spawn_ash_death(parent: Node, world_pos: Vector2, frame_tex: Texture2D, z_scale: Vector2, zombie_id: String = "basic", sprite_pos: Vector2 = Vector2(-12, -16), sprite_scale: Vector2 = Vector2(0.78, 0.78), flip_h: bool = false) -> void:
	if parent == null:
		return
	Sfx.play("zombie_ash", 0.08, -3.0)
	var df := ZombieVisualAssets.get_death_frames(zombie_id)
	if df.has_animation("boom_die"):
		var ash := _PvzOneShotAnim.new()
		ash.z_index = 6; ash.sprite_frames = df; ash.scale = sprite_scale * z_scale; ash.flip_h = flip_h
		ash.position = world_pos + (Vector2(12.1 if flip_h else -12.1, -13.0) if zombie_id in ["peashooter_zombie", "gatling_zombie", "wallnut_zombie", "jalapeno_zombie"] else Vector2(-sprite_pos.x if flip_h else sprite_pos.x, sprite_pos.y)) * z_scale
		ash.hold_after = 0.28; ash.fade_dur = 0.35
		parent.add_child(ash); ash.play("boom_die")
	else:
		ZombieCustomDeathFX.spawn_self_collapse_death(parent, world_pos, frame_tex, Color.WHITE, z_scale, sprite_pos, sprite_scale, flip_h, false, true, zombie_id)


static func spawn_jack_explosion(parent: Node, world_pos: Vector2) -> void:
	if parent == null:
		return
	Sfx.play("cherry_boom", 0.06, -1.0)
	var sf := ZombieVisualAssets.get_zombie_frames("jackinthebox")
	if sf.has_animation("boom"):
		var fx := _PvzOneShotAnim.new()
		fx.z_index = 12
		fx.sprite_frames = sf
		fx.scale = Vector2(0.95, 0.95)
		fx.position = world_pos + Vector2(-10, -24)
		fx.hold_after = 0.05
		fx.fade_dur = 0.20
		parent.add_child(fx)
		fx.play("boom")
	FeedbackFX.spawn_ring_burst(parent, world_pos, Color(1.0, 0.35, 0.20, 0.95), 145.0, 0.35)
