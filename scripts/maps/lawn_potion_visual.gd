extends RefCounted
class_name LawnPotionVisual

## 草坪邪恶药水瓶用原创矢量贴图区分四种药效，残余药渍保持轻量矢量绘制。


# Texture-backed decorative sprites retain the potion cell, hit rules and puddle lifecycle.
const BOTTLE_PATHS: Dictionary = {
	IZombiePotionCatalog.RAGE: "res://assets/effects/lawn_potions/rage_serum.svg",
	IZombiePotionCatalog.GEL: "res://assets/effects/lawn_potions/bone_gel.svg",
	IZombiePotionCatalog.CLOAK: "res://assets/effects/lawn_potions/mist_cloak.svg",
	IZombiePotionCatalog.CATALYST: "res://assets/effects/lawn_potions/catalyst_vial.svg",
}
static var _bottle_textures: Dictionary = {}


static func get_bottle_texture(potion_id: String) -> Texture2D:
	if _bottle_textures.has(potion_id):
		return _bottle_textures[potion_id] as Texture2D
	var path: String = str(BOTTLE_PATHS.get(potion_id, ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path) as Texture2D
	if tex != null:
		_bottle_textures[potion_id] = tex
	return tex


class _PotionNode extends Node2D:
	var potion_id: String = ""
	var is_puddle: bool = false
	var liquid_color: Color = Color(0.84, 0.42, 1.0)
	var pulse_t: float = 0.0
	var bottle_texture: Texture2D = null

	func _ready() -> void:
		set_process(is_puddle)

	func _process(delta: float) -> void:
		pulse_t += delta * 2.6
		queue_redraw()

	func _draw() -> void:
		if is_puddle:
			var a: float = 0.48 + 0.14 * sin(pulse_t)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.46))
			draw_circle(Vector2.ZERO, 30.0, Color(liquid_color.r, liquid_color.g, liquid_color.b, a * 0.55))
			draw_circle(Vector2(-6.0, 3.0), 16.0, Color(liquid_color.r, liquid_color.g, liquid_color.b, a))
			draw_circle(Vector2(10.0, -4.0), 11.0, Color(1.0, 1.0, 1.0, a * 0.25))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			return
		# Static bottle rests on the contact shadow; only puddles animate.
		var bob: float = 0.0
		# Soft ground shadow
		draw_set_transform(Vector2(0.0, 16.0), 0.0, Vector2(1.0, 0.42))
		draw_circle(Vector2.ZERO, 16.0, Color(0.06, 0.04, 0.08, 0.42))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if bottle_texture != null:
			draw_texture_rect(bottle_texture, Rect2(Vector2(-23.0, -37.0 + bob), Vector2(46.0, 55.0)), false)
			return
		# Fallback for incomplete asset imports.
		var c: Vector2 = Vector2(0.0, bob)
		draw_circle(c, 13.5, Color(0.18, 0.12, 0.22, 0.92))
		draw_circle(c, 11.5, Color(liquid_color.r, liquid_color.g, liquid_color.b, 0.92))
		draw_circle(c + Vector2(-3.5, -4.0), 3.6, Color(1.0, 1.0, 1.0, 0.52))
		# Neck & cork
		draw_rect(Rect2(c + Vector2(-4.5, -18.5), Vector2(9.0, 7.0)), Color(0.84, 0.90, 0.96, 0.88))
		draw_rect(Rect2(c + Vector2(-5.5, -23.0), Vector2(11.0, 5.0)), Color(0.62, 0.40, 0.22, 0.98))


static func create(potion_id: String, is_puddle: bool) -> Node2D:
	var n: _PotionNode = _PotionNode.new()
	n.name = "LawnPotionPuddle" if is_puddle else "LawnPotionBottle"
	n.potion_id = potion_id
	n.is_puddle = is_puddle
	n.z_index = 1 if is_puddle else 3
	var offer: Dictionary = IZombiePotionCatalog.get_offer(potion_id)
	n.liquid_color = offer.get("color", Color(0.84, 0.42, 1.0)) as Color
	if not is_puddle:
		n.bottle_texture = get_bottle_texture(potion_id)
	return n
