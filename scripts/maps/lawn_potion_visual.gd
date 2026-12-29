extends RefCounted
class_name LawnPotionVisual

## 草坪僵尸毒药瓶渲染器（邪恶歪脖裂纹烧瓶 + 暗紫绿毒沼底座与气泡预警）

const BOTTLE_PATHS: Dictionary = {
	IZombiePotionCatalog.RAGE: "res://assets/effects/lawn_potions/rage_serum.png",
	IZombiePotionCatalog.GEL: "res://assets/effects/lawn_potions/bone_gel.png",
	IZombiePotionCatalog.CLOAK: "res://assets/effects/lawn_potions/mist_cloak.png",
	IZombiePotionCatalog.CATALYST: "res://assets/effects/lawn_potions/catalyst_vial.png",
}
const MIRE_OUTER := Color(0.29, 0.11, 0.33, 0.72)  # #4A1C54
const MIRE_INNER := Color(0.16, 0.05, 0.21, 0.80)
const BUBBLE_TOXIC := Color(0.42, 1.0, 0.34, 0.82)  # #6CFF58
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
		pulse_t = float(get_instance_id() % 97) * 0.11
		set_process(DisplayServer.get_name() != "headless")

	func _process(delta: float) -> void:
		pulse_t += delta * 2.8
		queue_redraw()

	func _draw() -> void:
		if is_puddle:
			_draw_toxic_puddle()
			return
		_draw_toxic_bottle()

	func _draw_toxic_puddle() -> void:
		var pulse: float = 0.5 + 0.5 * sin(pulse_t)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.44))
		draw_circle(Vector2.ZERO, 33.0, Color(MIRE_OUTER.r, MIRE_OUTER.g, MIRE_OUTER.b, 0.52 + 0.14 * pulse))
		draw_circle(Vector2(-4.0, 2.0), 22.0, Color(MIRE_INNER.r, MIRE_INNER.g, MIRE_INNER.b, 0.68))
		draw_circle(Vector2(6.0, -3.0), 15.0, Color(liquid_color.r, liquid_color.g, liquid_color.b, 0.42 + 0.14 * pulse))
		draw_arc(Vector2.ZERO, 32.0, 0.0, TAU, 24, Color(BUBBLE_TOXIC.r, BUBBLE_TOXIC.g, BUBBLE_TOXIC.b, 0.25 + 0.18 * pulse), 2.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		_draw_rising_bubbles(20.0, 14.0, 2, 0.72)

	func _draw_toxic_bottle() -> void:
		var pulse: float = 0.5 + 0.5 * sin(pulse_t)
		var sway_rot: float = sin(pulse_t * 0.85) * 0.035
		# Grounded dark purple toxic stain + soft contact shadow beneath the bottle
		draw_set_transform(Vector2(0.0, 17.0), 0.0, Vector2(1.0, 0.40))
		draw_circle(Vector2.ZERO, 31.0, Color(MIRE_OUTER.r, MIRE_OUTER.g, MIRE_OUTER.b, 0.30 + 0.10 * pulse))
		draw_circle(Vector2.ZERO, 22.0, Color(MIRE_INNER.r, MIRE_INNER.g, MIRE_INNER.b, 0.46 + 0.08 * pulse))
		draw_circle(Vector2(0.0, -1.0), 18.0, Color(0.06, 0.03, 0.08, 0.52))
		draw_arc(Vector2.ZERO, 29.0 + pulse * 2.0, 0.0, TAU, 28, Color(BUBBLE_TOXIC.r, BUBBLE_TOXIC.g, BUBBLE_TOXIC.b, 0.18 + 0.14 * pulse), 1.6)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		_draw_rising_bubbles(22.0, 20.0, 3, 0.88)

		# PvZ1-style flask (128:152 aspect, ~60% of 114px cell height) with subtle ominous sway
		if bottle_texture != null:
			draw_set_transform(Vector2(0.0, 16.0), sway_rot, Vector2.ONE)
			draw_texture_rect(bottle_texture, Rect2(Vector2(-29.0, -65.0), Vector2(58.0, 69.0)), false)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			var c: Vector2 = Vector2(0.0, -8.0)
			draw_circle(c, 16.0, Color(0.18, 0.08, 0.22, 0.94))
			draw_circle(c, 13.0, Color(liquid_color.r, liquid_color.g, liquid_color.b, 0.92))
			draw_rect(Rect2(c + Vector2(-5.0, -21.0), Vector2(10.0, 8.0)), Color(0.76, 0.72, 0.64, 0.9))

		# Small crimson-purple hazard tick at bottom front
		var dy: float = 25.0 + pulse * 1.5
		draw_colored_polygon(PackedVector2Array([
			Vector2(-6.0, dy), Vector2(6.0, dy), Vector2(0.0, dy + 6.0)
		]), Color(0.88, 0.24, 0.42, 0.86))

	func _draw_rising_bubbles(spread_x: float, rise_h: float, count: int, alpha_mult: float) -> void:
		for i: int in range(count):
			var phase: float = fposmod(pulse_t * 0.45 + float(i) * (1.0 / float(count)), 1.0)
			var bx: float = sin(float(i) * 2.1 + pulse_t * 1.1) * spread_x * 0.68
			var by: float = 16.0 - phase * rise_h
			var r: float = (1.8 + 1.9 * (1.0 - phase)) * (0.9 if is_puddle else 1.0)
			var a: float = (1.0 - phase) * alpha_mult
			draw_circle(Vector2(bx, by), r, Color(BUBBLE_TOXIC.r, BUBBLE_TOXIC.g, BUBBLE_TOXIC.b, a))
			draw_circle(Vector2(bx - r * 0.3, by - r * 0.3), maxf(0.7, r * 0.35), Color(1.0, 1.0, 0.85, a * 0.7))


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
