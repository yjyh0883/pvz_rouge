extends RefCounted
class_name ZombieDamageVisuals

## 僵尸受损状态视觉引擎：分级护甲裂纹/凹陷叠加、半血断臂伤口与飞落碎屑、雪人徽记及材质受击音映射

static var _tex_cache: Dictionary = {}


static func get_part_texture(part_id: String) -> Texture2D:
	if _tex_cache.has(part_id):
		return _tex_cache[part_id] as Texture2D
	var ext_path := "res://assets/zombies/_parts/%s.png" % part_id
	if ResourceLoader.exists(ext_path):
		var ext_tex := load(ext_path) as Texture2D
		if ext_tex != null:
			_tex_cache[part_id] = ext_tex
			return ext_tex
	var tex := _build_part_texture(part_id)
	_tex_cache[part_id] = tex
	return tex


static func get_broken_armor_texture(zombie_id: String) -> Texture2D:
	if "frost_bucket" in zombie_id:
		return get_part_texture("frost_bucket_dmg2")
	if "bucket" in zombie_id:
		return get_part_texture("bucket_dmg2")
	if "frost_cone" in zombie_id:
		return get_part_texture("frost_cone_dmg2")
	if "newspaper" in zombie_id:
		return get_part_texture("newspaper_torn")
	return get_part_texture("cone_dmg2")


static func compute_armor_stage(zb: Node) -> int:
	if zb == null or zb.get("zombie_data") == null:
		return 0
	var zd: Resource = zb.get("zombie_data") as Resource
	if not bool(zd.get("is_armored")):
		return 0
	if bool(zb.get("armor_broken")) or float(zb.get("current_armor_health")) <= 0.0:
		return 3
	var max_arm := maxf(1.0, float(zd.get("armor_health")) * float(zb.get("custom_hp_mult")))
	var ratio := float(zb.get("current_armor_health")) / max_arm
	if ratio >= 0.66:
		return 0
	if ratio >= 0.33:
		return 1
	return 2


static func init_zombie_visuals(zb: Node) -> void:
	if zb == null:
		return
	zb.set("armor_damage_stage", 0)
	var ov := zb.get_node_or_null("DamageOverlay") as Sprite2D
	if ov:
		ov.visible = false
	var wound := zb.get_node_or_null("ArmWoundMark") as Sprite2D
	if wound:
		wound.visible = false
	var anim := zb.get("anim_sprite") as AnimatedSprite2D
	if anim:
		anim.rotation = 0.0
	var zd: Resource = zb.get("zombie_data") as Resource
	var zid := str(zd.get("zombie_id")) if zd != null else ""
	var crest := zb.get_node_or_null("YetiCrest") as Sprite2D
	if zid == "yeti_treasure" and not DirAccess.dir_exists_absolute("res://assets/zombies/yeti_treasure/walk") and not ResourceLoader.exists("res://assets/pvz/zombies/yeti/frames.tres"):
		if crest == null:
			crest = Sprite2D.new()
			crest.name = "YetiCrest"
			crest.z_index = 2
			zb.add_child(crest)
		crest.texture = get_part_texture("yeti_crest")
		crest.position = Vector2(-10, -56)
		crest.visible = true
	elif crest != null:
		crest.visible = false


static func sync_damage_state(zb: Node) -> void:
	if zb == null or zb.get("zombie_data") == null:
		return
	if ZombieSpecialTraits.update_zomboni_visual(zb):
		return
	var zd: Resource = zb.get("zombie_data") as Resource
	var zid := str(zd.get("zombie_id"))
	var prev_stage := int(zb.get("armor_damage_stage"))
	var new_stage := compute_armor_stage(zb)
	zb.set("armor_damage_stage", new_stage)

	var ov := zb.get_node_or_null("DamageOverlay") as Sprite2D
	if new_stage == 1 or new_stage == 2:
		if ov == null:
			ov = Sprite2D.new()
			ov.name = "DamageOverlay"
			ov.z_index = 1
			zb.add_child(ov)
		var off_tex: Texture2D = ZombieDeathFX.get_armor_damage_part(zid, new_stage)
		ov.texture = off_tex if off_tex != null else get_part_texture(_overlay_id_for(zid, new_stage))
		ov.position = Vector2(-24, -14) if ("newspaper" in zid or "screendoor" in zid) else Vector2(-10, -48)
		ov.scale = Vector2(0.82, 0.82)
		ov.visible = true
		if new_stage > prev_stage and not (zb.has_method("is_hidden_in_fog") and bool(zb.call("is_hidden_in_fog"))):
			_spawn_armor_chips(zb.get_parent(), zb.position + ov.position, zid)
	elif ov != null:
		ov.visible = false

	var anim := zb.get("anim_sprite") as AnimatedSprite2D
	if bool(zb.get("arm_dropped")) and anim != null:
		var act := "eat" if bool(zb.get("is_eating")) else "walk"
		var target_anim := get_anim_name(zb, act)
		if target_anim != act and anim.sprite_frames != null and anim.sprite_frames.has_animation(target_anim):
			if anim.animation != target_anim:
				anim.play(target_anim)
		else:
			anim.rotation = -0.055
			var wound := zb.get_node_or_null("ArmWoundMark") as Sprite2D
			if wound == null:
				wound = Sprite2D.new()
				wound.name = "ArmWoundMark"
				wound.z_index = 1
				zb.add_child(wound)
			wound.texture = get_part_texture("arm_wound")
			wound.position = Vector2(-4, -18)
			wound.visible = true


static func get_anim_name(zb: Node, base_action: String) -> String:
	if zb == null:
		return base_action
	var anim := zb.get("anim_sprite") as AnimatedSprite2D
	if bool(zb.get("arm_dropped")) and anim != null and anim.sprite_frames != null:
		var armless := base_action + "_armless"
		if anim.sprite_frames.has_animation(armless):
			return armless
	return base_action


static func get_hit_sfx_id(zb: Node, damage_type: String) -> String:
	if zb != null and float(zb.get("current_armor_health")) > 0.0 and zb.get("zombie_data") != null:
		var zid := str((zb.get("zombie_data") as Resource).get("zombie_id"))
		if "bucket" in zid:
			return "hit_metal"
		if "newspaper" in zid:
			return "hit_paper"
		return "hit_plastic"
	return "hit_ice" if damage_type == "ice" else "hit_flesh"


static func _overlay_id_for(zid: String, stage: int) -> String:
	var s := "dmg1" if stage == 1 else "dmg2"
	if "frost_bucket" in zid:
		return "frost_bucket_" + s
	if "bucket" in zid:
		return "bucket_" + s
	if "frost_cone" in zid:
		return "frost_cone_" + s
	if "newspaper" in zid:
		return "newspaper_torn"
	return "cone_" + s


static func _spawn_armor_chips(parent: Node, pos: Vector2, zid: String) -> void:
	if parent == null:
		return
	var col := Color(0.95, 0.94, 0.85) if "newspaper" in zid else (Color(0.58, 0.86, 1.0) if "frost" in zid else (Color(0.75, 0.78, 0.82) if "bucket" in zid else Color(0.96, 0.56, 0.16)))
	for i: int in range(4):
		var chip := ColorRect.new()
		chip.size = Vector2(5, 4); chip.color = col; chip.position = pos; chip.z_index = 7
		parent.add_child(chip)
		var tw := chip.create_tween().set_parallel(true)
		tw.tween_property(chip, "position", pos + Vector2(randf_range(-24, 28), randf_range(-28, 12)), 0.28)
		tw.tween_property(chip, "modulate:a", 0.0, 0.28)
		tw.chain().tween_callback(chip.queue_free)


static func _build_part_texture(part_id: String) -> ImageTexture:
	var img := Image.create(44, 44, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	if part_id.begins_with("cone") or part_id.begins_with("frost_cone"):
		var frost := part_id.begins_with("frost")
		var heavy := part_id.ends_with("dmg2")
		var base := Color(0.42, 0.82, 0.98) if frost else Color(0.94, 0.50, 0.14)
		for y: int in range(6, 38):
			var hw := int(float(y - 4) * 0.44)
			for x: int in range(22 - hw, 22 + hw):
				if heavy and x > 23 and y < 22:
					continue
				var c := base.lightened(0.24) if y in [18, 19, 28, 29] else (base.darkened(0.18) if x > 24 else base)
				img.set_pixel(x, y, c)
		_draw_seg(img, 20, 12, 16, 26, Color(0.12, 0.08, 0.05, 0.92))
		if heavy:
			_draw_seg(img, 16, 26, 26, 33, Color(0.12, 0.08, 0.05, 0.95))
	elif part_id.begins_with("bucket") or part_id.begins_with("frost_bucket"):
		var frost := part_id.begins_with("frost")
		var heavy := part_id.ends_with("dmg2")
		var base := Color(0.46, 0.80, 0.96) if frost else Color(0.66, 0.70, 0.74)
		for y: int in range(8, 36):
			var hw := 12 + (1 if (y > 20 and heavy) else 0)
			for x: int in range(22 - hw, 22 + hw):
				if heavy and ((x - 26) * (x - 26) + (y - 17) * (y - 17) < 28):
					img.set_pixel(x, y, base.darkened(0.45))
				else:
					img.set_pixel(x, y, base.lightened(0.20) if x < 18 else (base.darkened(0.16) if x > 27 else base))
		_draw_seg(img, 14, 14, 28, 24, Color(0.18, 0.20, 0.24, 0.9))
	elif part_id == "newspaper_torn":
		for y: int in range(10, 34):
			for x: int in range(8, 36):
				if (x > 19 and x < 26 and y > 13 and y < 24) or (x + y > 62):
					continue
				var c := Color(0.32, 0.30, 0.28) if (y % 5 == 0 and x > 11 and x < 32) else Color(0.92, 0.90, 0.82)
				img.set_pixel(x, y, c)
	elif part_id == "arm_debris":
		for y: int in range(17, 27):
			for x: int in range(6, 23):
				img.set_pixel(x, y, Color(0.38, 0.25, 0.16))
			for x: int in range(23, 38):
				img.set_pixel(x, y, Color(0.56, 0.70, 0.45))
	elif part_id == "head_debris":
		for y: int in range(8, 36):
			for x: int in range(8, 36):
				if (x - 22) * (x - 22) + (y - 22) * (y - 22) <= 169:
					img.set_pixel(x, y, Color(0.55, 0.69, 0.44))
		for ey: int in range(16, 22):
			for ex: int in range(13, 19):
				img.set_pixel(ex, ey, Color(0.96, 0.97, 0.86))
			for ex: int in range(23, 29):
				img.set_pixel(ex, ey, Color(0.96, 0.97, 0.86))
		img.set_pixel(15, 19, Color.BLACK); img.set_pixel(25, 19, Color.BLACK)
	elif part_id == "arm_wound":
		for y: int in range(16, 28):
			for x: int in range(14, 30):
				if (x - 22) * (x - 22) + (y - 22) * (y - 22) <= 44:
					img.set_pixel(x, y, Color(0.58, 0.14, 0.14, 0.90))
	elif part_id == "yeti_crest":
		for y: int in range(10, 32):
			for x: int in range(10, 34):
				if y > 20 and absf(float(x - 22)) < 11.0:
					img.set_pixel(x, y, Color(0.92, 0.97, 1.0, 0.96))
				elif y <= 20 and (absf(float(x - 13)) < 3.5 or absf(float(x - 31)) < 3.5):
					img.set_pixel(x, y, Color(0.75, 0.92, 1.0, 0.98))
		for y: int in range(24, 34):
			for x: int in range(17, 27):
				img.set_pixel(x, y, Color(1.0, 0.84, 0.22))
	return ImageTexture.create_from_image(img)


static func _draw_seg(img: Image, x0: int, y0: int, x1: int, y1: int, col: Color) -> void:
	for i: int in range(24):
		var t := float(i) / 23.0
		var px := clampi(int(round(lerpf(float(x0), float(x1), t))), 0, img.get_width() - 1)
		var py := clampi(int(round(lerpf(float(y0), float(y1), t))), 0, img.get_height() - 1)
		img.set_pixel(px, py, col)
		if px + 1 < img.get_width():
			img.set_pixel(px + 1, py, col)
