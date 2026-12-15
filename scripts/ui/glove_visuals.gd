extends RefCounted
class_name GloveVisuals

## 禅境花园原版园艺手套（张开 / 抓握缩放倾角双态）驱动

const GLOVE_TEX_PATH := "res://assets/ui/zen_glove.png"
const GLOVE_GRAB_TEX_PATH := "res://assets/ui/zen_glove_grab.png"
static var _fallback_tex: ImageTexture = null


static func get_open_texture() -> Texture2D:
	var tex := VisualAssets.get_texture(GLOVE_TEX_PATH)
	return tex if tex != null else _get_fallback_texture()


static func get_grab_texture() -> Texture2D:
	var tex := VisualAssets.get_texture(GLOVE_GRAB_TEX_PATH)
	return tex if tex != null else get_open_texture()


static func _get_fallback_texture() -> Texture2D:
	if _fallback_tex == null:
		var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.32, 0.78, 0.36, 0.85))
		_fallback_tex = ImageTexture.create_from_image(img)
	return _fallback_tex


static func update_glove_sprites(glove_sp: Sprite2D, carried_sp: Sprite2D, ghost_sp: Sprite2D, tac: TacticalController, mouse_pos: Vector2, hover_in_grid: bool, hover_world: Vector2, hover_valid: bool, sway_angle: float, pulse_t: float) -> void:
	if glove_sp == null or carried_sp == null or ghost_sp == null or tac == null:
		return
	var picking := tac.picked_plant != null and is_instance_valid(tac.picked_plant) and tac.picked_plant.plant_data != null
	if picking:
		var pd := tac.picked_plant.plant_data
		carried_sp.texture = VisualAssets.get_plant_portrait(pd.plant_id)
		carried_sp.position = mouse_pos + Vector2(0.0, 10.0)
		carried_sp.rotation = sway_angle
		carried_sp.scale = Vector2(1.06, 1.06)
		carried_sp.modulate = Color(1.0, 1.0, 1.0, 0.96)
		carried_sp.visible = true

		glove_sp.texture = get_grab_texture()
		glove_sp.position = mouse_pos + Vector2(4.0, -22.0)
		glove_sp.rotation = sway_angle * 0.45 - 0.10
		glove_sp.scale = Vector2(0.86, 0.86)
		glove_sp.modulate = Color(1.04, 1.02, 0.96, 0.98)
		glove_sp.visible = true

		if hover_in_grid:
			ghost_sp.texture = VisualAssets.get_plant_portrait(pd.plant_id)
			ghost_sp.position = hover_world + (Vector2(0, 16) if pd.plant_type == "trap" else Vector2.ZERO)
			ghost_sp.rotation = 0.0
			ghost_sp.scale = Vector2(0.98, 0.98)
			ghost_sp.modulate = Color(0.55, 1.0, 0.95, 0.48) if hover_valid else Color(1.0, 0.40, 0.40, 0.45)
			ghost_sp.visible = true
		else:
			ghost_sp.visible = false
	else:
		carried_sp.visible = false
		ghost_sp.visible = false
		glove_sp.texture = get_open_texture()
		glove_sp.position = mouse_pos + Vector2(14.0, 14.0)
		var bob := 1.05 + 0.04 * sin(pulse_t * 6.0) if hover_valid else 0.95
		glove_sp.scale = Vector2(0.82 * bob, 0.82 * bob)
		glove_sp.rotation = -0.14 if hover_valid else -0.04
		glove_sp.modulate = Color(1.0, 1.0, 1.0, 0.98) if hover_valid else Color(0.92, 0.94, 0.96, 0.90)
		glove_sp.visible = true
