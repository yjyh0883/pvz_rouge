extends RefCounted
class_name ZombieCCVisuals

## 僵尸控场视觉表现：程序化融化黄油块 / 寒冰脚冻冰块叠加层与定身着色

static var _butter_tex: ImageTexture = null
static var _ice_tex: ImageTexture = null
const STUN_STARS_PATH := "res://assets/effects/stun_stars.png"
const STUN_EMP_PATH := "res://assets/effects/stun_emp.png"
const TRINKET_SOURCES: Array[String] = ["emp_shock", "mower_backfire", "mower_roar", "trowel_quake", "rangefinder_slam"]


static func is_ice_source(source: String) -> bool:
	return source.begins_with("ice") or source == "winter_melon_freeze" or source == "boss_heavy_freeze"


static func is_trinket_source(source: String) -> bool:
	return source in TRINKET_SOURCES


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


static func get_ice_texture() -> Texture2D:
	if _ice_tex != null:
		return _ice_tex
	var w := 60
	var h := 40
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y: int in range(4, 37):
		for x: int in range(5, 55):
			var top_jag := 8 - int(round(sin(float(x) * 0.26) * 2.2))
			if x > 14 and x < 24: top_jag -= 2
			elif x > 36 and x < 46: top_jag -= 3
			var bot_lim := 35 - (1 if (x < 9 or x > 50) else 0)
			if y < top_jag or y > bot_lim:
				continue
			var side_inset := 3 if (y < top_jag + 3 and (x < 9 or x > 50)) else 0
			if x < 5 + side_inset or x > 54 - side_inset:
				continue
			var is_border := (y == top_jag or y == top_jag + 1 or y == bot_lim or x <= 6 + side_inset or x >= 53 - side_inset)
			var col := Color(0.56, 0.88, 1.0, 0.62)
			if is_border:
				col = Color(0.86, 0.98, 1.0, 0.94) if y <= top_jag + 1 else Color(0.18, 0.56, 0.82, 0.92)
			elif y > 28:
				col = Color(0.32, 0.72, 0.94, 0.74)
			elif (x + y > 24 and x + y < 30) or (x + y > 44 and x + y < 52):
				col = Color(0.92, 0.99, 1.0, 0.84)
			elif x > 22 and x < 25 and y > 14 and y < 29 and (x + y) % 2 == 0:
				col = Color(0.84, 0.97, 1.0, 0.78)
			elif y < top_jag + 5:
				col = Color(0.76, 0.95, 1.0, 0.78)
			img.set_pixel(x, y, col)
	_ice_tex = ImageTexture.create_from_image(img)
	return _ice_tex


static func get_trinket_stun_texture(is_emp: bool) -> Texture2D:
	var path := STUN_EMP_PATH if is_emp else STUN_STARS_PATH
	return VisualAssets.get_texture(path)


static func sync_stun_visual(zb: Node) -> void:
	if zb == null or not is_instance_valid(zb):
		return
	var stunned := bool(zb.get("is_stunned"))
	var src := str(zb.get_meta("stun_source", "")) if zb.has_meta("stun_source") else ""
	var is_ice := is_ice_source(src)
	var is_trinket := is_trinket_source(src)
	var is_emp := src == "emp_shock"
	var butter_ov := zb.get_node_or_null("ButterOverlay") as Sprite2D
	var ice_ov := zb.get_node_or_null("IceOverlay") as Sprite2D
	var fx_ov := zb.get_node_or_null("StunFxOverlay") as Sprite2D
	if stunned and is_ice:
		if butter_ov != null: butter_ov.visible = false
		if fx_ov != null: fx_ov.visible = false
		if ice_ov == null:
			ice_ov = Sprite2D.new()
			ice_ov.name = "IceOverlay"
			ice_ov.z_index = 3
			zb.add_child(ice_ov)
		ice_ov.texture = get_ice_texture()
		ice_ov.position = Vector2(2, 22)
		ice_ov.visible = true
	elif stunned and is_trinket:
		if butter_ov != null: butter_ov.visible = false
		if ice_ov != null: ice_ov.visible = false
		if fx_ov == null:
			fx_ov = Sprite2D.new()
			fx_ov.name = "StunFxOverlay"
			fx_ov.z_index = 3
			zb.add_child(fx_ov)
		fx_ov.texture = get_trinket_stun_texture(is_emp)
		fx_ov.position = Vector2(-4, -56)
		fx_ov.scale = Vector2(0.85, 0.85)
		fx_ov.visible = true
	elif stunned:
		if ice_ov != null: ice_ov.visible = false
		if fx_ov != null: fx_ov.visible = false
		if butter_ov == null:
			butter_ov = Sprite2D.new()
			butter_ov.name = "ButterOverlay"
			butter_ov.z_index = 3
			zb.add_child(butter_ov)
		butter_ov.texture = get_butter_texture()
		butter_ov.position = Vector2(-10, -52)
		butter_ov.visible = true
	else:
		if butter_ov != null: butter_ov.visible = false
		if ice_ov != null: ice_ov.visible = false
		if fx_ov != null: fx_ov.visible = false

	var anim := zb.get("anim_sprite") as AnimatedSprite2D
	var tc := zb.get("tint_comp") as TintCompositor
	var sf := zb.get("speed_factors") as FactorComposer
	if anim != null:
		if stunned:
			var tint := Color(0.62, 0.90, 1.32, 1.0) if is_ice else (Color(0.65, 0.94, 1.38, 1.0) if is_emp else (Color(1.25, 0.98, 0.62, 1.0) if is_trinket else Color(1.18, 1.05, 0.58, 1.0)))
			if tc != null: tc.set_factor("stun", tint, anim)
			else: anim.modulate = tint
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
