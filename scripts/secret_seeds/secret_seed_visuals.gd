extends RefCounted
class_name SecretSeedVisuals

## 彩蛋种子 P0 战内贴图与特效挂载工具（零 Autoload 静态引用）
## 统一管理吸血鬼斗篷/面具/王冠、怕痛铁桶/陶锅/破甲冷汗、水世界清洁船/漂流瓶、派对尖顶帽/礼仪花蝴蝶结与特效。

const TEX_VAMPIRE_CLOAK := "res://assets/secret_seeds/vampire_cloak.png"
const TEX_VAMPIRE_FACE := "res://assets/secret_seeds/vampire_face.png"
const TEX_VAMPIRE_CROWN := "res://assets/secret_seeds/vampire_crown.png"
const TEX_CERAMIC_POT := "res://assets/secret_seeds/painful_ceramic_pot.png"
const TEX_CERAMIC_POT_CRK := "res://assets/secret_seeds/painful_ceramic_pot_cracked.png"
const TEX_METAL_POT_1 := "res://assets/zombies/parts/bucket_dmg1.png"
const TEX_METAL_POT_2 := "res://assets/zombies/parts/bucket_dmg2.png"
const TEX_METAL_POT_BROKEN := "res://assets/zombies/parts/bucket_broken.png"
const TEX_PAINFUL_SWEAT := "res://assets/secret_seeds/painful_sweat.png"
const TEX_POOL_CLEANER := "res://assets/secret_seeds/pool_cleaner.png"
const TEX_DRIFT_BOTTLE := "res://assets/secret_seeds/drift_bottle.png"
const TEX_PARTY_HAT := "res://assets/secret_seeds/party_hat.png"
const TEX_PARTY_BOW := "res://assets/secret_seeds/party_marigold_bow.png"

static var _tex_cache: Dictionary = {}
static var _pool_cleaner_frames: SpriteFrames = null


static func _get_tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	if not ResourceLoader.exists(path):
		return null
	var tex := load(path) as Texture2D
	if tex != null:
		_tex_cache[path] = tex
	return tex


static func _is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


static func _make_sprite(node_name: String, path: String, pos: Vector2, sc: float, rot: float, zi: int) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.name = node_name
	sp.texture = _get_tex(path)
	sp.position = pos
	sp.scale = Vector2(sc, sc)
	sp.rotation = rot
	sp.z_index = zi
	return sp


# ==================== 永夜血月 · 吸血鬼 ====================

static func attach_vampire(zb: ZombieBase, is_boss_vamp: bool) -> void:
	if zb == null or not is_instance_valid(zb):
		return
	var old_badge := zb.get_node_or_null("VampireBadge")
	if old_badge != null:
		old_badge.queue_free()
	if zb.anim_sprite != null:
		zb.tint_comp.set_factor("vampire", Color(1.16, 0.72, 0.78) if not is_boss_vamp else Color(1.26, 0.60, 0.70), zb.anim_sprite)
	if zb.get_node_or_null("VampireCloak") == null:
		var cloak_pos := Vector2(11.0, -3.0) if is_boss_vamp else Vector2(10.0, -4.0)
		var cloak_sc := 0.80 if is_boss_vamp else 0.72
		var cloak := _make_sprite("VampireCloak", TEX_VAMPIRE_CLOAK, cloak_pos, cloak_sc, 0.0, -1)
		zb.add_child(cloak)
		if not _is_headless():
			var tw := cloak.create_tween().set_loops()
			tw.tween_property(cloak, "rotation", 0.06, 0.85).set_trans(Tween.TRANS_SINE)
			tw.tween_property(cloak, "rotation", -0.05, 0.85).set_trans(Tween.TRANS_SINE)
	if zb.get_node_or_null("VampireFace") == null:
		var face_sc := 0.42 if is_boss_vamp else 0.41
		var face := _make_sprite("VampireFace", TEX_VAMPIRE_FACE, Vector2(-22.0, -37.5), face_sc, 0.07, 2)
		zb.add_child(face)
	if is_boss_vamp and zb.get_node_or_null("VampireCrown") == null:
		var crown := _make_sprite("VampireCrown", TEX_VAMPIRE_CROWN, Vector2(-17.0, -58.0), 0.44, 0.14, 3)
		zb.add_child(crown)


static func spawn_holy_pulse(target: Node2D) -> void:
	if _is_headless() or target == null or not is_instance_valid(target) or not target.is_inside_tree():
		return
	var now_ms := BattleClock.now_ms()
	if now_ms < int(target.get_meta("_holy_fx_cd_ms", 0)):
		return
	target.set_meta("_holy_fx_cd_ms", now_ms + 380)
	var parent_n := target.get_parent()
	if parent_n == null:
		return
	FeedbackFX.spawn_ring_burst(parent_n, target.position + Vector2(0.0, -12.0), Color(1.0, 0.92, 0.45, 0.72), 42.0, 0.30)
	var beam := ColorRect.new()
	beam.size = Vector2(18.0, 68.0)
	beam.position = target.position + Vector2(-9.0, -76.0)
	beam.color = Color(1.0, 0.95, 0.56, 0.42)
	beam.mouse_filter = Control.MOUSE_FILTER_IGNORE
	beam.z_index = 10
	parent_n.add_child(beam)
	var tw := beam.create_tween()
	tw.set_parallel(true)
	tw.tween_property(beam, "modulate:a", 0.0, 0.32)
	tw.tween_property(beam, "scale:x", 1.5, 0.32)
	tw.chain().tween_callback(beam.queue_free)


static func spawn_garlic_fume(target: Node2D) -> void:
	if _is_headless() or target == null or not is_instance_valid(target) or not target.is_inside_tree():
		return
	var parent_n := target.get_parent()
	if parent_n == null:
		return
	FeedbackFX.spawn_ring_burst(parent_n, target.position + Vector2(0.0, -24.0), Color(0.42, 0.92, 0.34, 0.78), 54.0, 0.36)
	for i in range(4):
		var dot := Polygon2D.new()
		var pts := PackedVector2Array()
		for k in range(8):
			var a := TAU * float(k) / 8.0
			pts.append(Vector2(cos(a) * 5.0, sin(a) * 5.0))
		dot.polygon = pts
		dot.color = Color(0.56, 0.96, 0.42, 0.78)
		dot.position = target.position + Vector2(float(i - 1.5) * 14.0, -28.0)
		dot.z_index = 11
		parent_n.add_child(dot)
		var tw := dot.create_tween()
		tw.set_parallel(true)
		tw.tween_property(dot, "position:y", dot.position.y - randf_range(26.0, 44.0), 0.48)
		tw.tween_property(dot, "modulate:a", 0.0, 0.48)
		tw.chain().tween_callback(dot.queue_free)


# ==================== 怕痛的僵尸 · 铁桶/陶锅 ====================

static func attach_painful_hat(zb: ZombieBase, is_metal: bool) -> void:
	if zb == null or not is_instance_valid(zb) or zb.get_node_or_null("SecretPotSprite") != null:
		return
	var sp: Sprite2D
	if is_metal:
		sp = _make_sprite("SecretPotSprite", TEX_METAL_POT_1, Vector2(-16.0, -54.0), 0.68, -0.14, 2)
	else:
		sp = _make_sprite("SecretPotSprite", TEX_CERAMIC_POT, Vector2(-15.0, -57.0), 0.58, 0.0, 2)
	sp.set_meta("is_metal_pot", is_metal)
	zb.add_child(sp)


static func sync_painful_hat_damage(zb: ZombieBase, predicted_rem: float = -1.0) -> void:
	if zb == null or not is_instance_valid(zb):
		return
	var sp := zb.get_node_or_null("SecretPotSprite") as Sprite2D
	if sp == null or bool(sp.get_meta("cracked_shown", false)):
		return
	var init_a := float(zb.get_meta("secret_painful_init_armor", 0.0))
	if init_a <= 0.0:
		return
	var cur := predicted_rem if predicted_rem >= 0.0 else zb.current_armor_health
	if cur / init_a <= 0.50:
		sp.set_meta("cracked_shown", true)
		var is_metal := bool(sp.get_meta("is_metal_pot", false))
		var dmg_tex := _get_tex(TEX_METAL_POT_2 if is_metal else TEX_CERAMIC_POT_CRK)
		if dmg_tex != null:
			sp.texture = dmg_tex


static func pop_painful_hat(zb: ZombieBase) -> void:
	if zb == null or not is_instance_valid(zb):
		return
	var sp := zb.get_node_or_null("SecretPotSprite") as Sprite2D
	var is_metal := false
	if sp != null:
		is_metal = bool(sp.get_meta("is_metal_pot", false))
		sp.queue_free()
	var p := zb.get_parent()
	if _is_headless() or p == null:
		return
	var pop_tex := _get_tex(TEX_METAL_POT_BROKEN if is_metal else TEX_CERAMIC_POT_CRK)
	if pop_tex != null:
		var fx := Sprite2D.new()
		fx.texture = pop_tex
		fx.position = zb.position + Vector2(-14.0, -56.0)
		fx.scale = Vector2(0.66, 0.66) if is_metal else Vector2(0.58, 0.58)
		fx.z_index = 12
		p.add_child(fx)
		var tw := fx.create_tween()
		tw.set_parallel(true)
		tw.tween_property(fx, "position", fx.position + Vector2(randf_range(38.0, 72.0), -62.0), 0.34).set_ease(Tween.EASE_OUT)
		tw.tween_property(fx, "rotation", 6.2, 0.56)
		tw.tween_property(fx, "modulate:a", 0.0, 0.56)
		tw.chain().tween_callback(fx.queue_free)
	var sweat := _make_sprite("PainfulSweatFx", TEX_PAINFUL_SWEAT, zb.position + Vector2(12.0, -46.0), 0.38, 0.28, 13)
	if sweat.texture != null:
		p.add_child(sweat)
		var stw := sweat.create_tween()
		stw.set_parallel(true)
		stw.tween_property(sweat, "position:y", sweat.position.y + 18.0, 1.35).set_trans(Tween.TRANS_SINE)
		stw.tween_property(sweat, "modulate:a", 0.0, 1.35).set_delay(0.35)
		stw.chain().tween_callback(sweat.queue_free)
	else:
		sweat.free()


# ==================== 疯狂水世界 · 清洁船 & 漂流瓶 ====================

static func _get_pool_cleaner_frames() -> SpriteFrames:
	if _pool_cleaner_frames != null:
		return _pool_cleaner_frames
	var tex := _get_tex(TEX_POOL_CLEANER)
	if tex == null:
		return null
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	for anim_name in ["idle", "run"]:
		sf.add_animation(anim_name)
		sf.set_animation_loop(anim_name, anim_name == "run")
		sf.set_animation_speed(anim_name, 8.0)
		sf.add_frame(anim_name, tex)
	_pool_cleaner_frames = sf
	return _pool_cleaner_frames


static func apply_pool_cleaner(mower: Node) -> void:
	if mower == null or not is_instance_valid(mower):
		return
	var sf := _get_pool_cleaner_frames()
	var anim := mower.get_node_or_null("AnimSprite") as AnimatedSprite2D
	if anim != null and sf != null:
		anim.sprite_frames = sf
		anim.scale = Vector2(0.95, 0.95)
		anim.play("idle")
		if not _is_headless():
			var tw := anim.create_tween().set_loops()
			tw.tween_property(anim, "position:y", -2.5, 0.75).set_trans(Tween.TRANS_SINE)
			tw.tween_property(anim, "position:y", 1.5, 0.75).set_trans(Tween.TRANS_SINE)
	if mower is CanvasItem:
		(mower as CanvasItem).modulate = Color.WHITE
	mower.set_meta("pool_cleaner_visual", true)


static func spawn_drift_bottle(gm: Node, world_pos: Vector2, reward_text: String) -> void:
	if _is_headless() or gm == null or not is_instance_valid(gm) or not gm.is_inside_tree():
		return
	var bottle := _make_sprite("DriftBottleFx", TEX_DRIFT_BOTTLE, world_pos + Vector2(0.0, -8.0), 0.72, -0.12, 12)
	if bottle.texture == null:
		bottle.free()
		return
	gm.add_child(bottle)
	FeedbackFX.spawn_ring_burst(gm, world_pos, Color(0.75, 0.95, 1.0, 0.80), 28.0, 0.45)
	var tw := bottle.create_tween()
	tw.tween_property(bottle, "position:y", bottle.position.y - 14.0, 0.28).set_trans(Tween.TRANS_SINE)
	tw.tween_property(bottle, "position:y", bottle.position.y - 4.0, 0.26).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(bottle, "modulate:a", 0.0, 0.26)
	tw.tween_callback(func() -> void:
		if is_instance_valid(gm) and reward_text != "":
			FeedbackFX.spawn_floating_text(gm, world_pos + Vector2(0.0, -34.0), reward_text, Color(0.55, 0.98, 0.88), 15)
		if is_instance_valid(bottle):
			bottle.queue_free()
	)


# ==================== 周年派对 · 尖顶帽 & 礼仪蝴蝶结 ====================

static func attach_party_hat(zb: ZombieBase) -> void:
	if zb == null or not is_instance_valid(zb) or zb.get_node_or_null("PartyHatSprite") != null:
		return
	var hat := _make_sprite("PartyHatSprite", TEX_PARTY_HAT, Vector2(-14.0, -62.0), 0.54, 0.175, 2)
	zb.add_child(hat)


static func attach_party_marigold_bow(plant: Node2D) -> void:
	if plant == null or not is_instance_valid(plant):
		return
	if plant.get_node_or_null("PartyMarigoldBow") == null:
		var bow := _make_sprite("PartyMarigoldBow", TEX_PARTY_BOW, Vector2(0.0, -34.0), 0.44, 0.0, 2)
		plant.add_child(bow)
	if _is_headless() or not plant.is_inside_tree():
		return
	var p := plant.get_parent()
	if p == null:
		return
	var palette: Array[Color] = [Color(1.0, 0.35, 0.52), Color(1.0, 0.86, 0.22), Color(0.32, 0.82, 1.0), Color(0.55, 0.95, 0.42)]
	for i in range(10):
		var c := ColorRect.new()
		c.size = Vector2(5.0, 8.0)
		c.color = palette[i % palette.size()]
		c.position = plant.position + Vector2(randf_range(-12.0, 12.0), -30.0)
		c.rotation = randf_range(-1.2, 1.2)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.z_index = 14
		p.add_child(c)
		var tw := c.create_tween()
		tw.set_parallel(true)
		tw.tween_property(c, "position", c.position + Vector2(randf_range(-38.0, 38.0), randf_range(-38.0, 18.0)), 0.72).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "rotation", c.rotation + randf_range(-3.0, 3.0), 0.72)
		tw.tween_property(c, "modulate:a", 0.0, 0.72).set_delay(0.20)
		tw.chain().tween_callback(c.queue_free)
