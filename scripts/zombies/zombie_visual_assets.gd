extends RefCounted
class_name ZombieVisualAssets

## 原版 PvZ 僵尸动画与断肢/死亡特效资产工厂
## 优先加载由 .reanim.compiled 烘焙的多状态精灵图 (sheet.png + sheet.json)，与原版断肢/死亡序列无缝衔接

const ZOMBIE_SPRITE_ALIAS := {
	"frontyard_bucket_breaker":"frontyard_bucket_breaker","frontyard_tackle_captain":"frontyard_tackle_captain","frost_rime_guard":"frost_rime_guard","frost_ice_roller":"frost_ice_roller",
	"frost_cone": "cone",
	"frost_bucket": "bucket",
	"night_sprinter": "flag",
}

const DEATH_BASE_ALIAS := {
	"cone": "basic",
	"bucket": "basic",
	"frost_cone": "frost_cone",
	"frost_bucket": "frost_cone",
	"night_sprinter": "night_sprinter",
}

const NEW_MECH_IDS: Array[String] = [
	"sun_thief", "mirror_magician", "leaf_blower", "fog_sprayer",
	"lightning_rod", "paint_vandal", "cleanser_monk", "pot_mover", "whirlpool_diver",
]

const CLASSIC_BASIC_BODY_IDS: Array[String] = [
	"basic", "cone", "bucket", "screendoor", "flag", "newspaper", "newspaper_angry",
	"peashooter_zombie", "gatling_zombie", "wallnut_zombie", "jalapeno_zombie",
]

static var _frames_cache: Dictionary = {}
static var _death_cache: Dictionary = {}
static var _sheet_meta_cache: Dictionary = {}


static func _resolve_base_id(zombie_id: String) -> String:
	if ResourceLoader.exists("res://assets/zombies/%s/walk/frame_00.png" % zombie_id) or ResourceLoader.exists("res://assets/zombies/%s/sheet.png" % zombie_id):
		return zombie_id
	return str(ZOMBIE_SPRITE_ALIAS.get(zombie_id, zombie_id))


static func _get_sheet_meta(base_id: String) -> Dictionary:
	if _sheet_meta_cache.has(base_id):
		return _sheet_meta_cache[base_id] as Dictionary
	var json_path := "res://assets/zombies/%s/sheet.json" % base_id
	var out: Dictionary = {}
	if ResourceLoader.exists(json_path) or FileAccess.file_exists(json_path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(json_path))
		if parsed is Dictionary:
			out = parsed as Dictionary
	_sheet_meta_cache[base_id] = out
	return out


static func get_sprite_layout(zombie_id: String) -> Dictionary:
	var base_id := _resolve_base_id(zombie_id)
	var layout: Dictionary
	match base_id:
		"newspaper", "newspaper_angry":
			layout = {"pos": Vector2(-19.8, -12.4), "scale": Vector2(0.76, 0.76), "head_offset": Vector2.ZERO, "die_offset": Vector2.ZERO, "arm_offset": Vector2(-8.0, -14.0), "armor_offset": Vector2(-12.0, -18.0), "arm_part": "zombie_arm.png", "head_part": "zombie_head.png"}
		"polevault":
			layout = {"pos": Vector2(-24.2, -21.6), "scale": Vector2(0.76, 0.76), "head_offset": Vector2.ZERO, "die_offset": Vector2.ZERO, "arm_offset": Vector2(-4.0, -14.0), "armor_offset": Vector2(0.0, -44.0), "arm_part": "zombie_arm.png", "head_part": "zombie_head.png"}
		"football":
			layout = {"pos": Vector2(-12.0, -25.4), "scale": Vector2(0.78, 0.78), "head_offset": Vector2.ZERO, "die_offset": Vector2(28.0, -12.0), "arm_offset": Vector2(-8.0, -14.0), "armor_offset": Vector2(-4.0, -52.0), "arm_part": "zombie_arm.png", "head_part": "football_head.png"}
		"frontyard_tackle_captain":
			layout = {"pos": Vector2(-6.0, -27.0), "scale": Vector2(0.64, 0.64), "head_offset": Vector2.ZERO, "die_offset": Vector2.ZERO, "arm_offset": Vector2(18.0, -26.0), "armor_offset": Vector2(-23.0, -73.0), "arm_part": "frontyard_tackle_captain_arm.png", "head_part": ""}
		"frontyard_bucket_breaker", "frost_rime_guard":
			layout = {"pos": Vector2(-4.0, -34.0), "scale": Vector2(0.76, 0.76), "head_offset": Vector2.ZERO, "die_offset": Vector2.ZERO, "arm_offset": Vector2(8.0, -24.0), "armor_offset": Vector2(-6.0, -70.0), "arm_part": "%s_arm.png" % base_id, "head_part": "%s_head.png" % base_id}
		"jackinthebox":
			layout = {"pos": Vector2(-6.3, -17.9), "scale": Vector2(0.76, 0.76), "head_offset": Vector2.ZERO, "die_offset": Vector2.ZERO, "arm_offset": Vector2(-6.0, -12.0), "armor_offset": Vector2(0.0, -40.0), "arm_part": "jackbox_arm.png", "head_part": "jackbox_head.png"}
		"frost_ice_roller":
			layout = {"pos": Vector2(20.0, -26.2), "scale": Vector2(0.76, 0.76), "head_offset": Vector2.ZERO, "die_offset": Vector2.ZERO, "arm_offset": Vector2.ZERO, "armor_offset": Vector2(-65.0, -18.0), "arm_part": "", "head_part": ""}
		"zomboni":
			layout = {"pos": Vector2(-18.0, -22.0), "scale": Vector2(0.76, 0.76), "head_offset": Vector2.ZERO, "die_offset": Vector2.ZERO, "arm_offset": Vector2.ZERO, "armor_offset": Vector2.ZERO, "arm_part": "", "head_part": ""}
		"dancing":
			layout = {"pos": Vector2(-7.2, -18.8), "scale": Vector2(0.78, 0.78), "head_offset": Vector2.ZERO, "die_offset": Vector2.ZERO, "arm_offset": Vector2(-8.0, -14.0), "armor_offset": Vector2.ZERO, "arm_part": "zombie_arm.png", "head_part": "jackson_head.png"}
		"backup_dancer":
			layout = {"pos": Vector2(-7.0, -21.5), "scale": Vector2(0.76, 0.76), "head_offset": Vector2.ZERO, "die_offset": Vector2.ZERO, "arm_offset": Vector2(-8.0, -14.0), "armor_offset": Vector2.ZERO, "arm_part": "zombie_arm.png", "head_part": "dancer_head.png"}
		"disco_dancing":
			layout = {"pos": Vector2(-8.0, -16.0), "scale": Vector2(0.78, 0.78), "head_offset": Vector2.ZERO, "die_offset": Vector2.ZERO, "arm_offset": Vector2(-8.0, -14.0), "armor_offset": Vector2.ZERO, "arm_part": "zombie_arm.png", "head_part": "zombie_head.png"}
		"disco_backup_dancer":
			layout = {"pos": Vector2(-8.0, -16.0), "scale": Vector2(0.76, 0.76), "head_offset": Vector2.ZERO, "die_offset": Vector2.ZERO, "arm_offset": Vector2(-8.0, -14.0), "armor_offset": Vector2.ZERO, "arm_part": "zombie_arm.png", "head_part": "zombie_head.png"}
		"imp":
			layout = {"pos": Vector2(1.7, 6.5), "scale": Vector2(0.74, 0.74), "head_offset": Vector2.ZERO, "die_offset": Vector2.ZERO, "arm_offset": Vector2(-4.0, -6.0), "armor_offset": Vector2.ZERO, "arm_part": "zombie_arm.png", "head_part": "zombie_head.png"}
		"yeti_treasure":
			layout = {"pos": Vector2(4.4, -26.6), "scale": Vector2(0.76, 0.76), "head_offset": Vector2(36.0, 10.0), "die_offset": Vector2.ZERO, "arm_offset": Vector2(-6.0, -18.0), "armor_offset": Vector2.ZERO, "arm_part": "zombie_arm.png", "head_part": "yeti_head.png"}
		"gargantuar":
			layout = {"pos": Vector2(-25.1, -40.9), "scale": Vector2(0.68, 0.68), "head_offset": Vector2.ZERO, "die_offset": Vector2.ZERO, "arm_offset": Vector2(-12.0, -34.0), "armor_offset": Vector2.ZERO, "arm_part": "zombie_arm.png", "head_part": "gargantuar_head.png"}
		"giga_gargantuar":
			layout = {"pos": Vector2(-25.1, -40.9), "scale": Vector2(0.68, 0.68), "head_offset": Vector2.ZERO, "die_offset": Vector2.ZERO, "arm_offset": Vector2(-12.0, -34.0), "armor_offset": Vector2.ZERO, "arm_part": "zombie_arm.png", "head_part": "giga_gargantuar_head.png"}
		"balloon":
			layout = {"pos": Vector2(22.0, -35.2), "scale": Vector2(0.76, 0.76), "head_offset": Vector2.ZERO, "die_offset": Vector2.ZERO, "arm_offset": Vector2(-6.0, -14.0), "armor_offset": Vector2.ZERO, "arm_part": "zombie_arm.png", "head_part": "balloon_head.png"}
		"ladder":
			layout = {"pos": Vector2(-30.3, -14.3), "scale": Vector2(0.76, 0.76), "head_offset": Vector2.ZERO, "die_offset": Vector2.ZERO, "arm_offset": Vector2(-6.0, -14.0), "armor_offset": Vector2(-12.0, -18.0), "arm_part": "zombie_arm.png", "head_part": "ladder_head.png"}
		"pogo":
			layout = {"pos": Vector2(-20.4, -7.9), "scale": Vector2(0.76, 0.76), "head_offset": Vector2.ZERO, "die_offset": Vector2.ZERO, "arm_offset": Vector2(-6.0, -14.0), "armor_offset": Vector2.ZERO, "arm_part": "zombie_arm.png", "head_part": "pogo_head.png"}
		"digger":
			layout = {"pos": Vector2(-21.5, -15.4), "scale": Vector2(0.76, 0.76), "head_offset": Vector2.ZERO, "die_offset": Vector2.ZERO, "arm_offset": Vector2(-6.0, -14.0), "armor_offset": Vector2.ZERO, "arm_part": "zombie_arm.png", "head_part": "digger_head.png"}
		"catapult":
			layout = {"pos": Vector2(40.5, -27.2), "scale": Vector2(0.74, 0.74), "head_offset": Vector2.ZERO, "die_offset": Vector2.ZERO, "arm_offset": Vector2.ZERO, "armor_offset": Vector2.ZERO, "arm_part": "", "head_part": ""}
		"dolphin_rider":
			layout = {"pos": Vector2(-62.0, -23.8), "scale": Vector2(0.76, 0.76), "head_offset": Vector2.ZERO, "die_offset": Vector2.ZERO, "arm_offset": Vector2(-6.0, -14.0), "armor_offset": Vector2.ZERO, "arm_part": "zombie_arm.png", "head_part": "dolphin_head.png"}
		"bobsled":
			layout = {"pos": Vector2(8.7, -10.2), "scale": Vector2(0.76, 0.76), "head_offset": Vector2.ZERO, "die_offset": Vector2.ZERO, "arm_offset": Vector2(-6.0, -14.0), "armor_offset": Vector2(-20.0, 12.0), "arm_part": "zombie_arm.png", "head_part": "bobsled_head.png"}
		"frost_cone", "frost_bucket":
			layout = {"pos": Vector2(-10.6, -19.3), "scale": Vector2(0.78, 0.78), "head_offset": Vector2(44.0, 14.0), "die_offset": Vector2.ZERO, "arm_offset": Vector2(-6.0, -14.0), "armor_offset": Vector2(0.0, -48.0), "arm_part": "frost_arm.png", "head_part": "frost_head.png"}
		"night_sprinter":
			layout = {"pos": Vector2(-21.8, -36.1), "scale": Vector2(0.78, 0.78), "head_offset": Vector2(44.0, 14.0), "die_offset": Vector2.ZERO, "arm_offset": Vector2(-8.0, -16.0), "armor_offset": Vector2.ZERO, "arm_part": "night_arm.png", "head_part": "night_head.png"}
		"sun_thief", "mirror_magician", "leaf_blower", "fog_sprayer", "lightning_rod", "paint_vandal", "cleanser_monk", "pot_mover", "whirlpool_diver":
			var m_pos := Vector2(-8.0, -29.6) if base_id == "fog_sprayer" else Vector2(0.0, -29.6)
			var m_arm := Vector2(-12.0, -34.0) if base_id == "mirror_magician" else (Vector2(0.0, -48.0) if base_id in ["lightning_rod", "cleanser_monk"] else Vector2.ZERO)
			layout = {"pos": m_pos, "scale": Vector2(0.78, 0.78), "head_offset": Vector2(44.0, 14.0), "die_offset": Vector2.ZERO, "arm_offset": Vector2(-6.0, -14.0), "armor_offset": m_arm, "arm_part": "%s_arm.png" % base_id, "head_part": "%s_head.png" % base_id}
		"dr_zomboss":
			layout = {"pos": Vector2(-28.0, -34.0), "scale": Vector2(0.76, 0.76), "head_offset": Vector2.ZERO, "die_offset": Vector2.ZERO, "arm_offset": Vector2.ZERO, "armor_offset": Vector2.ZERO, "arm_part": "", "head_part": ""}
		_:
			var dlc_l := ZombieDlcCatalog.get_layout(base_id)
			if not dlc_l.is_empty():
				layout = dlc_l
			else:
				layout = {
					"pos": Vector2(-12.1, -13.0), "scale": Vector2(0.78, 0.78),
					"head_offset": Vector2(44.0, 14.0), "die_offset": Vector2.ZERO,
					"arm_offset": Vector2(-6.0, -14.0), "armor_offset": Vector2(0.0, -48.0),
					"arm_part": "zombie_arm.png", "head_part": "zombie_head.png",
				}
	if base_id in ["duck_tube", "duck_cone", "duck_bucket"]:
		layout["arm_part"] = ""; layout["head_part"] = ""; layout["armor_offset"] = Vector2(-2.0, -66.0)
	var meta := _get_sheet_meta(base_id)
	if not meta.is_empty():
		var p_arr: Array = meta.get("pos", []) as Array
		var s_arr: Array = meta.get("scale", []) as Array
		if p_arr.size() >= 2:
			layout["pos"] = Vector2(float(p_arr[0]), float(p_arr[1]))
		if s_arr.size() >= 2:
			layout["scale"] = Vector2(float(s_arr[0]), float(s_arr[1]))
	return layout


static func get_zombie_portrait(zombie_id: String) -> Texture2D:
	var sf := get_zombie_frames(zombie_id)
	if sf != null and sf.has_animation("walk") and sf.get_frame_count("walk") > 0:
		return sf.get_frame_texture("walk", 0)
	var base_id := _resolve_base_id(zombie_id)
	var tex := VisualAssets.get_texture("res://assets/zombies/%s/walk/frame_00.png" % base_id)
	return tex if tex != null else VisualAssets.get_texture("res://assets/zombies/basic/walk/frame_00.png")


static func get_zombie_frames(zombie_id: String, active_theme_id: String = "day_frontyard") -> SpriteFrames:
	var cache_key := "%s:%s" % [active_theme_id, zombie_id]
	if _frames_cache.has(cache_key):
		return _frames_cache[cache_key]

	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")

	var base_id := _resolve_base_id(zombie_id)
	var theme_walk := "res://assets/themes/%s/zombies/%s/walk" % [active_theme_id, zombie_id]
	var theme_eat := "res://assets/themes/%s/zombies/%s/eat" % [active_theme_id, zombie_id]
	var use_theme := DirAccess.dir_exists_absolute(theme_walk)
	if not use_theme and _load_sheet_frames(sf, base_id):
		pass
	else:
		if not use_theme and not DirAccess.dir_exists_absolute("res://assets/zombies/%s/walk" % base_id):
			base_id = "basic"
		var walk_dir := theme_walk if use_theme else ("res://assets/zombies/%s/walk" % base_id)
		var eat_dir := theme_eat if DirAccess.dir_exists_absolute(theme_eat) else ("res://assets/zombies/%s/eat" % base_id)
		_add_if_exists(sf, "walk", walk_dir, 12.0, true)
		_add_if_exists(sf, "eat", eat_dir, 12.0, true)

	for extra in [
		["walk_alt", 12.0, true], ["eat_alt", 12.0, true], ["swim", 10.0, true],
		["jump", 15.0, false], ["open", 11.0, false],
		["boom", 12.0, false], ["lost_paper", 14.0, false],
		["summon", 12.0, false], ["damaged1", 12.0, true], ["damaged2", 12.0, true],
	]:
		var ename := str(extra[0])
		if not sf.has_animation(ename):
			_add_if_exists(sf, ename, "res://assets/zombies/%s/%s" % [base_id, ename], float(extra[1]), bool(extra[2]))

	_frames_cache[cache_key] = sf
	return sf


static func _load_sheet_frames(sf: SpriteFrames, base_id: String, filter_names: Array = []) -> bool:
	var meta := _get_sheet_meta(base_id)
	var sheet_path := "res://assets/zombies/%s/sheet.png" % base_id
	if meta.is_empty() or not ResourceLoader.exists(sheet_path):
		return false
	var sheet_tex := VisualAssets.get_texture(sheet_path)
	if sheet_tex == null:
		return false
	var cw := int(meta.get("cell_w", 0)); var ch := int(meta.get("cell_h", 0))
	var anims: Array = meta.get("animations", []) as Array
	if cw <= 0 or ch <= 0 or anims.is_empty():
		return false
	for a_v: Variant in anims:
		var a: Dictionary = a_v as Dictionary
		var aname := str(a.get("name", ""))
		var row := int(a.get("row", 0)); var cnt := int(a.get("count", 0))
		if aname == "" or cnt <= 0: continue
		if not filter_names.is_empty() and not (aname in filter_names): continue
		var alt_file := str(a.get("sheet", ""))
		var a_tex: Texture2D = sheet_tex if alt_file == "" else VisualAssets.get_texture("res://assets/zombies/%s/%s" % [base_id, alt_file])
		if a_tex == null: continue
		var a_cw := int(a.get("cell_w", cw)); var a_ch := int(a.get("cell_h", ch))
		if a_cw <= 0 or a_ch <= 0: continue
		sf.add_animation(aname)
		sf.set_animation_speed(aname, float(a.get("fps", 12.0)))
		sf.set_animation_loop(aname, bool(a.get("loop", true)))
		var columns := maxi(1, int(a.get("columns", cnt)))
		for frame: int in range(cnt):
			var at := AtlasTexture.new(); at.atlas = a_tex; at.region = Rect2((frame % columns) * a_cw, (row + floori(float(frame) / columns)) * a_ch, a_cw, a_ch)
			var durations: Array = a.get("durations", []) as Array
			sf.add_frame(aname, at, maxf(0.1, float(durations[frame])) if frame < durations.size() else 1.0)
	return sf.has_animation("die") if not filter_names.is_empty() else sf.has_animation("walk")


static func get_death_frames(zombie_id: String) -> SpriteFrames:
	var base_id := _resolve_base_id(zombie_id)
	var d_id := str(ZombieDlcCatalog.DEATH_BASE_ALIAS.get(base_id, DEATH_BASE_ALIAS.get(base_id, base_id)))
	if _death_cache.has(d_id):
		return _death_cache[d_id]

	var sf := SpriteFrames.new()
	if sf.has_animation("default"): sf.remove_animation("default")
	if d_id in ["baiguling_skull", "baiguling_banner", "baiguling_acolyte", "baiguling_lord", "red_eye_tyrant", "frontyard_tackle_captain", "frontyard_bucket_breaker", "frost_rime_guard"]:
		_load_sheet_frames(sf, d_id, ["die"] if d_id in ["baiguling_acolyte", "baiguling_lord", "red_eye_tyrant", "frontyard_tackle_captain", "frontyard_bucket_breaker", "frost_rime_guard"] else ["die", "die_helmet", "die_dmg1", "die_dmg2"])
		_death_cache[d_id] = sf
		return sf
	_load_sheet_frames(sf, d_id, ["lost_head_walk", "lost_head_eat", "die"])

	var fallback := "newspaper" if d_id == "newspaper_angry" else "basic"
	var lh_fb := "zbot_armless" if d_id in ["peashooter_zombie", "gatling_zombie", "wallnut_zombie", "jalapeno_zombie"] else fallback
	var is_new_mech := d_id in NEW_MECH_IDS
	var skip_die_fb := not (d_id in CLASSIC_BASIC_BODY_IDS)
	var skip_boom_fb := not (d_id in CLASSIC_BASIC_BODY_IDS)
	var skip_lh := (d_id in ["zomboni", "gargantuar", "giga_gargantuar", "catapult", "balloon", "ladder", "pogo", "digger", "dolphin_rider", "bobsled", "yeti_treasure"]) or (d_id in ZombieDlcCatalog.SKIP_LOST_HEAD) or is_new_mech
	var skip_hd := (d_id in ["dancing", "backup_dancer", "football", "jackinthebox", "yeti_treasure", "zomboni", "gargantuar", "giga_gargantuar", "catapult", "balloon", "ladder", "pogo", "digger", "dolphin_rider", "bobsled", "frost_cone", "frost_bucket", "night_sprinter"]) or (d_id in ZombieDlcCatalog.NO_HEAD_DROP) or is_new_mech
	for pair in [["lost_head_walk", 14.0, true, skip_lh, lh_fb], ["lost_head_eat", 12.0, true, skip_lh, lh_fb], ["die", 12.0, false, skip_die_fb, fallback], ["head_drop", 13.0, false, skip_hd, fallback], ["boom_die", 13.0, false, skip_boom_fb, fallback]]:
		if not sf.has_animation(str(pair[0])):
			_add_with_fallback(sf, str(pair[0]), d_id, str(pair[4]), float(pair[1]), bool(pair[2]), bool(pair[3]))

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
		if not dir.current_is_dir():
			var clean := fname.trim_suffix(".import") if fname.ends_with(".png.import") else (fname if fname.ends_with(".png") else "")
			if clean != "" and not (clean in files):
				files.append(clean)
		fname = dir.get_next()
	dir.list_dir_end()
	files.sort()
	for f in files:
		var tex := VisualAssets.get_texture(dir_path + "/" + f)
		if tex:
			sf.add_frame(anim_name, tex)
