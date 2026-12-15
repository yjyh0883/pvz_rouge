extends RefCounted
class_name ZombieVisualAssets

## 原版 PvZ 僵尸动画与断肢/死亡特效资产工厂
## 集中管理各僵尸帧动画、死亡/掉头/焦黑序列与贴图锚点对齐参数

const ZOMBIE_SPRITE_ALIAS := {
	"frost_cone": "cone",
	"frost_bucket": "bucket",
	"night_sprinter": "flag",
	"yeti_treasure": "basic",
}

const DEATH_BASE_ALIAS := {
	"cone": "basic",
	"bucket": "basic",
	"frost_cone": "basic",
	"frost_bucket": "basic",
	"night_sprinter": "flag",
	"yeti_treasure": "basic",
}

static var _frames_cache: Dictionary = {}
static var _death_cache: Dictionary = {}


static func get_sprite_layout(zombie_id: String) -> Dictionary:
	var base_id := str(ZOMBIE_SPRITE_ALIAS.get(zombie_id, zombie_id))
	match base_id:
		"newspaper", "newspaper_angry":
			return {
				"pos": Vector2(-4.0, -20.0), "scale": Vector2(0.76, 0.76),
				"head_offset": Vector2.ZERO, "die_offset": Vector2.ZERO,
				"arm_offset": Vector2(-10.0, -14.0), "armor_offset": Vector2(-10.0, -24.0),
				"arm_part": "zombie_arm.png", "head_part": "zombie_head.png",
			}
		"polevault":
			return {
				"pos": Vector2(-46.0, -32.0), "scale": Vector2(0.76, 0.76),
				"head_offset": Vector2.ZERO, "die_offset": Vector2.ZERO,
				"arm_offset": Vector2(-4.0, -14.0), "armor_offset": Vector2(0.0, -44.0),
				"arm_part": "zombie_arm.png", "head_part": "zombie_head.png",
			}
		"football":
			return {
				"pos": Vector2(-8.0, -20.0), "scale": Vector2(0.78, 0.78),
				"head_offset": Vector2.ZERO, "die_offset": Vector2(28.0, -12.0),
				"arm_offset": Vector2(-8.0, -14.0), "armor_offset": Vector2(-4.0, -52.0),
				"arm_part": "zombie_arm.png", "head_part": "football_head.png",
			}
		"jackinthebox":
			return {
				"pos": Vector2(-22.0, -22.0), "scale": Vector2(0.76, 0.76),
				"head_offset": Vector2.ZERO, "die_offset": Vector2.ZERO,
				"arm_offset": Vector2(-6.0, -12.0), "armor_offset": Vector2(0.0, -40.0),
				"arm_part": "jackbox_arm.png", "head_part": "zombie_head.png",
			}
		"zomboni":
			return {
				"pos": Vector2(-18.0, -22.0), "scale": Vector2(0.76, 0.76),
				"head_offset": Vector2.ZERO, "die_offset": Vector2.ZERO,
				"arm_offset": Vector2.ZERO, "armor_offset": Vector2.ZERO,
				"arm_part": "", "head_part": "",
			}
		"dancing":
			return {
				"pos": Vector2(-14.0, -22.0), "scale": Vector2(0.78, 0.78),
				"head_offset": Vector2.ZERO, "die_offset": Vector2.ZERO,
				"arm_offset": Vector2(-8.0, -14.0), "armor_offset": Vector2.ZERO,
				"arm_part": "zombie_arm.png", "head_part": "zombie_head.png",
			}
		"backup_dancer":
			return {
				"pos": Vector2(-12.0, -18.0), "scale": Vector2(0.76, 0.76),
				"head_offset": Vector2.ZERO, "die_offset": Vector2.ZERO,
				"arm_offset": Vector2(-8.0, -14.0), "armor_offset": Vector2.ZERO,
				"arm_part": "zombie_arm.png", "head_part": "zombie_head.png",
			}
		"imp":
			return {
				"pos": Vector2(-6.0, -4.0), "scale": Vector2(0.74, 0.74),
				"head_offset": Vector2.ZERO, "die_offset": Vector2.ZERO,
				"arm_offset": Vector2(-4.0, -6.0), "armor_offset": Vector2.ZERO,
				"arm_part": "zombie_arm.png", "head_part": "zombie_head.png",
			}
		_:
			return {
				"pos": Vector2(-12.0, -16.0), "scale": Vector2(0.78, 0.78),
				"head_offset": Vector2(44.0, 14.0), "die_offset": Vector2.ZERO,
				"arm_offset": Vector2(-8.0, -14.0), "armor_offset": Vector2(0.0, -46.0),
				"arm_part": "zombie_arm.png", "head_part": "zombie_head.png",
			}


static func get_zombie_portrait(zombie_id: String) -> Texture2D:
	var base_id := str(ZOMBIE_SPRITE_ALIAS.get(zombie_id, zombie_id))
	var tex := VisualAssets.get_texture("res://assets/zombies/%s/walk/frame_00.png" % base_id)
	if tex != null:
		return tex
	return VisualAssets.get_texture("res://assets/zombies/basic/walk/frame_00.png")


static func get_zombie_frames(zombie_id: String, active_theme_id: String = "day_frontyard") -> SpriteFrames:
	var cache_key := "%s:%s" % [active_theme_id, zombie_id]
	if _frames_cache.has(cache_key):
		return _frames_cache[cache_key]

	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")

	var base_id := str(ZOMBIE_SPRITE_ALIAS.get(zombie_id, zombie_id))
	if not DirAccess.dir_exists_absolute("res://assets/zombies/%s/walk" % base_id):
		base_id = "basic"
	var theme_walk := "res://assets/themes/%s/zombies/%s/walk" % [active_theme_id, zombie_id]
	var theme_eat := "res://assets/themes/%s/zombies/%s/eat" % [active_theme_id, zombie_id]
	var walk_dir := theme_walk if DirAccess.dir_exists_absolute(theme_walk) else ("res://assets/zombies/%s/walk" % base_id)
	var eat_dir := theme_eat if DirAccess.dir_exists_absolute(theme_eat) else ("res://assets/zombies/%s/eat" % base_id)
	_add_if_exists(sf, "walk", walk_dir, 12.0, true)
	_add_if_exists(sf, "eat", eat_dir, 12.0, true)

	for extra in [
		["walk_alt", 12.0, true], ["eat_alt", 12.0, true],
		["jump", 15.0, false], ["open", 11.0, false],
		["boom", 12.0, false], ["lost_paper", 14.0, false],
		["summon", 12.0, false], ["damaged1", 12.0, true], ["damaged2", 12.0, true],
	]:
		var ename := str(extra[0])
		_add_if_exists(sf, ename, "res://assets/zombies/%s/%s" % [base_id, ename], float(extra[1]), bool(extra[2]))

	_frames_cache[cache_key] = sf
	return sf


static func get_death_frames(zombie_id: String) -> SpriteFrames:
	var base_id := str(ZOMBIE_SPRITE_ALIAS.get(zombie_id, zombie_id))
	var d_id := str(DEATH_BASE_ALIAS.get(base_id, base_id))
	if _death_cache.has(d_id):
		return _death_cache[d_id]

	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")

	var fallback := "newspaper" if d_id == "newspaper_angry" else "basic"
	_add_with_fallback(sf, "lost_head_walk", d_id, fallback, 14.0, true, d_id == "zomboni")
	_add_with_fallback(sf, "lost_head_eat", d_id, fallback, 12.0, true, d_id == "zomboni")
	_add_with_fallback(sf, "die", d_id, fallback, 12.0, false)
	_add_with_fallback(sf, "head_drop", d_id, fallback, 13.0, false, d_id in ["football", "jackinthebox", "zomboni"])
	_add_with_fallback(sf, "boom_die", d_id, fallback, 13.0, false)

	_death_cache[d_id] = sf
	return sf


static func _add_with_fallback(sf: SpriteFrames, anim: String, primary: String, fallback: String, fps: float, loop: bool, skip_fallback: bool = false) -> void:
	var p_dir := "res://assets/zombies/%s/%s" % [primary, anim]
	if DirAccess.dir_exists_absolute(p_dir):
		_add_if_exists(sf, anim, p_dir, fps, loop)
		return
	if skip_fallback:
		return
	var f_dir := "res://assets/zombies/%s/%s" % [fallback, anim]
	if DirAccess.dir_exists_absolute(f_dir):
		_add_if_exists(sf, anim, f_dir, fps, loop)


static func _add_if_exists(sf: SpriteFrames, anim_name: String, dir_path: String, fps: float, loop: bool) -> void:
	if not DirAccess.dir_exists_absolute(dir_path):
		return
	sf.add_animation(anim_name)
	sf.set_animation_speed(anim_name, fps)
	sf.set_animation_loop(anim_name, loop)
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	var files: Array[String] = []
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.ends_with(".png"):
			files.append(fname)
		fname = dir.get_next()
	dir.list_dir_end()
	files.sort()
	for f in files:
		var tex := VisualAssets.get_texture(dir_path + "/" + f)
		if tex:
			sf.add_frame(anim_name, tex)
