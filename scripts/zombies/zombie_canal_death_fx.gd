extends RefCounted
class_name ZombieCanalDeathFX

## Dedicated render-only death atlas, not part of the live combat SpriteFrames.
const IDS: Array[String] = ["canal_lifeguard", "canal_sailor", "canal_diver"]
const CELL := Vector2i(408, 240)
const COUNT := 10
const FPS := 10.0
static var _cache: Dictionary = {}

class CanalCorpse extends AnimatedSprite2D:
	var age_after := -1.0
	func _ready() -> void:
		animation_finished.connect(func() -> void: age_after = 0.0)
	func _process(delta: float) -> void:
		if age_after < 0.0: return
		age_after += delta
		modulate.a = clampf(1.0 - maxf(0.0, age_after - 0.30) / 0.35, 0.0, 1.0)
		if age_after >= 0.65: queue_free()

static func get_frames(id: String) -> SpriteFrames:
	if not id in IDS: return null
	if _cache.has(id): return _cache[id] as SpriteFrames
	var tex := VisualAssets.get_texture("res://assets/zombies/%s/forward_death.png" % id)
	if tex == null or tex.get_width() != CELL.x * COUNT or tex.get_height() != CELL.y * 2: return null
	var sf := SpriteFrames.new()
	if sf.has_animation("default"): sf.remove_animation("default")
	for row in range(2):
		var anim := "death_forward" if row == 0 else "death_forward_alt"
		sf.add_animation(anim)
		sf.set_animation_speed(anim, FPS)
		sf.set_animation_loop(anim, false)
		for i in range(COUNT):
			var at := AtlasTexture.new()
			at.atlas = tex; at.region = Rect2(i * CELL.x, row * CELL.y, CELL.x, CELL.y)
			sf.add_frame(anim, at)
	_cache[id] = sf
	return sf

static func select_animation(zb: Node) -> String:
	var st := zb.get("trait_state") as Dictionary
	var equipped := float(zb.get("current_armor_health")) > 0.0 and not bool(zb.get("armor_broken")) and not bool(st.get("helmet_lost", false))
	return "death_forward" if equipped else "death_forward_alt"

static func spawn_death(zb: Node2D) -> bool:
	if zb == null or zb.get_parent() == null: return false
	var zd := zb.get("zombie_data") as Resource
	var id := str(zd.get("zombie_id")) if zd != null else ""
	if id not in ZombieCanalWaterDeathFX.IDS: return false
	var frames := get_frames(id)
	if ZombieCanalWaterDeathFX.spawn_death(zb, id, frames, select_animation(zb)): return true
	if frames == null: return false
	var parent := zb.get_parent()
	var tint: Color = zb.call("_get_base_tint")
	if not bool(zb.get("arm_dropped")):
		zb.set("arm_dropped", true)
		ZombieDeathFX.spawn_arm_drop(parent, zb.position, tint, id, zb.scale)
	# If the anchor broke on the lethal hit before its impact frame, release it
	# once here. A previously released anchor must never respawn.
	var st := zb.get("trait_state") as Dictionary
	if id == "canal_sailor" and bool(st.get("canal_anchor_pop", false)):
		st["canal_anchor_pop"] = false
		ZombieDeathFX.spawn_armor_pop(parent, zb.position, id, tint, zb.scale)
	var sp := zb.get("anim_sprite") as AnimatedSprite2D
	var base_pos: Vector2 = zb.get("_base_sprite_pos")
	var corpse := CanalCorpse.new()
	corpse.name = "CanalForwardDeath"
	corpse.set_meta("canal_death_id", id)
	corpse.z_index = 4
	corpse.sprite_frames = frames
	corpse.flip_h = sp.flip_h if sp != null else false
	corpse.scale = (sp.scale if sp != null else Vector2(0.78, 0.78)) * zb.scale
	corpse.position = zb.position + Vector2(-base_pos.x if corpse.flip_h else base_pos.x, base_pos.y) * zb.scale
	corpse.modulate = tint
	parent.add_child(corpse)
	corpse.play(select_animation(zb))
	if str(zb.get("_last_damage_type")) == "ice":
		FeedbackFX.spawn_ring_burst(parent, zb.position + Vector2(0, -14), Color(0.5, 0.92, 1.0, 0.92), 54.0, 0.32)
	return true

