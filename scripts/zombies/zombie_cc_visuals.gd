extends RefCounted
class_name ZombieCCVisuals

## 僵尸控场视觉表现：程序化融化黄油块叠加层与定身着色

static var _butter_tex: ImageTexture = null


static func get_butter_texture() -> Texture2D:
	if _butter_tex != null:
		return _butter_tex
	var img := Image.create(36, 28, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y: int in range(5, 22):
		for x: int in range(5, 31):
			var corner := (x < 8 and y < 8) or (x > 27 and y < 8)
			if corner:
				continue
			var col := Color(1.0, 0.88, 0.24, 0.96)
			if y < 9:
				col = Color(1.0, 0.96, 0.56, 0.98)
			elif y > 17 or x > 26:
				col = Color(0.92, 0.70, 0.12, 0.96)
			img.set_pixel(x, y, col)
	for drop_x: int in [10, 18, 25]:
		for dy: int in range(21, 26):
			if dy == 25 and drop_x == 18:
				continue
			img.set_pixel(drop_x, dy, Color(0.98, 0.82, 0.18, 0.92))
			img.set_pixel(drop_x + 1, dy, Color(0.95, 0.76, 0.14, 0.88))
	_butter_tex = ImageTexture.create_from_image(img)
	return _butter_tex


static func sync_stun_visual(zb: Node) -> void:
	if zb == null or not is_instance_valid(zb):
		return
	var stunned := bool(zb.get("is_stunned"))
	var ov := zb.get_node_or_null("ButterOverlay") as Sprite2D
	if stunned:
		if ov == null:
			ov = Sprite2D.new()
			ov.name = "ButterOverlay"
			ov.z_index = 3
			zb.add_child(ov)
		ov.texture = get_butter_texture()
		ov.position = Vector2(-10, -52)
		ov.visible = true
	elif ov != null:
		ov.visible = false

	var anim := zb.get("anim_sprite") as AnimatedSprite2D
	var tc := zb.get("tint_comp") as TintCompositor
	var sf := zb.get("speed_factors") as FactorComposer
	if anim != null:
		if stunned:
			if tc != null: tc.set_factor("stun", Color(1.18, 1.05, 0.58, 1.0), anim)
			else: anim.modulate = Color(1.18, 1.05, 0.58, 1.0)
			if sf != null: sf.set_factor("stun", 0.0)
			anim.speed_scale = 0.0
		else:
			if sf != null: sf.clear_factor("stun")
			if tc != null:
				tc.clear_factor("stun", anim)
			else:
				var is_sl := bool(zb.get("is_slowed"))
				var base_col: Color = zb.call("_get_base_tint") if zb.has_method("_get_base_tint") else Color.WHITE
				anim.modulate = Color(0.55, 0.82, 1.0) if is_sl else base_col
			if zb.has_method("_sync_anim_speed"):
				zb.call("_sync_anim_speed")
			else:
				var is_sl2 := bool(zb.get("is_slowed")); var is_enr := bool(zb.get("is_enraged"))
				anim.speed_scale = maxf(0.35, (1.55 if is_enr else 1.0) * (1.0 - float(zb.get("slow_amount")))) if is_sl2 else (1.55 if is_enr else 1.0)
