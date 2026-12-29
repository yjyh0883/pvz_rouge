extends RefCounted
class_name TerrainTileVisuals

## PvZ2 风格特殊地块浮雕砖块贴图生成器（96×110 程序化缓存）

const W := 96
const H := 110
const TILE_TEXTURE_PATHS := {
	TerrainRule.TerrainType.POWER_TILE: "res://assets/tiles/tile_power.png",
	TerrainRule.TerrainType.SUN_TILE: "res://assets/tiles/tile_sun.png",
	TerrainRule.TerrainType.LAVA_TILE: "res://assets/tiles/tile_lava.png",
	TerrainRule.TerrainType.ICE: "res://assets/tiles/tile_ice.png",
	TerrainRule.TerrainType.WATER: "res://assets/tiles/tile_water.png",
	TerrainRule.TerrainType.GRAVE: "res://assets/tiles/tile_grave_base.png",
}
const GRAVE_VARIANT_COUNT := 6
const GRAVE_DAMAGE_STAGES := 3
const GRAVE_RUBBLE_PATH := "res://assets/tiles/grave_rubble.png"
const GRAVE_CHIP_COUNT := 3
static var _cache: Dictionary = {}
static var _grave_cache: Array[Texture2D] = []
static var _grave_damage_cache: Dictionary = {}
static var _grave_rubble_tex: Texture2D = null
static var _grave_rubble_loaded: bool = false
static var _grave_chip_cache: Array[Texture2D] = []
static var _grave_chips_loaded: bool = false


static func get_grave_variant_index(grid_pos: Vector2i) -> int:
	return absi(grid_pos.x * 7 + grid_pos.y * 13) % GRAVE_VARIANT_COUNT


static func get_grave_texture(grid_pos: Vector2i, damage_stage: int = 0) -> Texture2D:
	var variant: int = get_grave_variant_index(grid_pos)
	var stage: int = clampi(damage_stage, 0, GRAVE_DAMAGE_STAGES - 1)
	if not _grave_damage_cache.has(variant):
		var stages: Array[Texture2D] = []
		var paths: Array[String] = [
			"res://assets/tiles/grave_var_%d.png" % variant,
			"res://assets/tiles/grave_var_%d_dmg1.png" % variant,
			"res://assets/tiles/grave_var_%d_dmg2.png" % variant,
		]
		var fallback: Texture2D = load("res://assets/ui/grave.png") as Texture2D if ResourceLoader.exists("res://assets/ui/grave.png") else null
		var last_ok: Texture2D = fallback
		for sp: String in paths:
			var tx: Texture2D = load(sp) as Texture2D if ResourceLoader.exists(sp) else null
			if tx != null:
				last_ok = tx
			stages.append(tx if tx != null else last_ok)
		_grave_damage_cache[variant] = stages
	var cached_stages: Array = _grave_damage_cache[variant] as Array
	if stage < cached_stages.size() and cached_stages[stage] is Texture2D:
		return cached_stages[stage] as Texture2D
	if _grave_cache.is_empty():
		for i in range(GRAVE_VARIANT_COUNT):
			var gp := "res://assets/tiles/grave_var_%d.png" % i
			if ResourceLoader.exists(gp):
				var tx := load(gp) as Texture2D
				if tx != null:
					_grave_cache.append(tx)
		if _grave_cache.is_empty() and ResourceLoader.exists("res://assets/ui/grave.png"):
			var fb := load("res://assets/ui/grave.png") as Texture2D
			if fb != null:
				_grave_cache.append(fb)
	return _grave_cache[variant % _grave_cache.size()] if not _grave_cache.is_empty() else null


static func get_grave_rubble_texture() -> Texture2D:
	if not _grave_rubble_loaded:
		_grave_rubble_loaded = true
		if ResourceLoader.exists(GRAVE_RUBBLE_PATH):
			_grave_rubble_tex = load(GRAVE_RUBBLE_PATH) as Texture2D
	return _grave_rubble_tex


static func get_grave_chip_textures() -> Array[Texture2D]:
	if not _grave_chips_loaded:
		_grave_chips_loaded = true
		for i: int in range(GRAVE_CHIP_COUNT):
			var cp: String = "res://assets/tiles/grave_chip_%d.png" % i
			if ResourceLoader.exists(cp):
				var tx: Texture2D = load(cp) as Texture2D
				if tx != null:
					_grave_chip_cache.append(tx)
	return _grave_chip_cache


static func get_tile_texture(terrain_type: int) -> Texture2D:
	if terrain_type == TerrainRule.TerrainType.GRASS:
		return null
	if _cache.has(terrain_type):
		return _cache[terrain_type] as Texture2D
	if TILE_TEXTURE_PATHS.has(terrain_type):
		var path := str(TILE_TEXTURE_PATHS[terrain_type])
		if ResourceLoader.exists(path):
			var ext_tex := load(path) as Texture2D
			if ext_tex != null:
				_cache[terrain_type] = ext_tex
				return ext_tex
	var tex := _build_texture(terrain_type)
	_cache[terrain_type] = tex
	return tex


static func _build_texture(terrain_type: int) -> Texture2D:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	match terrain_type:
		TerrainRule.TerrainType.POWER_TILE:
			_draw_power_brick(img)
		TerrainRule.TerrainType.SUN_TILE:
			_draw_sun_brick(img)
		TerrainRule.TerrainType.LAVA_TILE:
			_draw_lava_brick(img)
		TerrainRule.TerrainType.ICE:
			_draw_ice_brick(img)
		TerrainRule.TerrainType.WATER:
			_draw_water_brick(img)
		TerrainRule.TerrainType.GRAVE:
			_draw_grave_brick(img)
	return ImageTexture.create_from_image(img)


static func _fill_bevel_brick(img: Image, top_col: Color, mid_col: Color, bot_col: Color, border_col: Color, alpha_base: float = 0.96) -> void:
	for y in range(2, H - 2):
		var ty := float(y - 2) / float(H - 5)
		var base := top_col.lerp(mid_col, ty * 1.4) if ty < 0.5 else mid_col.lerp(bot_col, (ty - 0.5) * 2.0)
		for x in range(2, W - 2):
			var edge := mini(mini(x - 2, W - 3 - x), mini(y - 2, H - 3 - y))
			var corner_dist := absf(float(x) - float(W) * 0.5) / (float(W) * 0.5) + absf(float(y) - float(H) * 0.5) / (float(H) * 0.5)
			if corner_dist > 1.88:
				continue
			var col := base
			if edge <= 2:
				col = border_col
			elif edge <= 6:
				var top_left := (x - 2 <= 6 or y - 2 <= 6)
				col = base.lightened(0.22) if top_left else base.darkened(0.28)
			col.a = alpha_base
			img.set_pixel(x, y, col)


static func _draw_power_brick(img: Image) -> void:
	_fill_bevel_brick(img, Color(0.14, 0.30, 0.34), Color(0.09, 0.21, 0.26), Color(0.06, 0.14, 0.18), Color(0.20, 0.92, 0.72), 0.95)
	var glow := Color(0.24, 1.0, 0.78, 0.96)
	var soft := Color(0.16, 0.80, 0.65, 0.55)
	for x in range(11, W - 11):
		for dy in [11, 12, H - 13, H - 12]:
			img.set_pixel(x, dy, glow)
	for y in range(11, H - 11):
		for dx in [11, 12, W - 13, W - 12]:
			img.set_pixel(dx, y, glow)
	var cx := float(W) * 0.5
	var cy := float(H) * 0.5
	for y in range(22, H - 22):
		for x in range(18, W - 18):
			var d := absf(float(x) - cx) / 24.0 + absf(float(y) - cy) / 28.0
			if d < 0.35:
				img.set_pixel(x, y, Color(0.75, 1.0, 0.92, 0.98))
			elif d < 0.72:
				img.set_pixel(x, y, glow)
			elif d < 1.02:
				img.set_pixel(x, y, soft)


static func _draw_sun_brick(img: Image) -> void:
	_fill_bevel_brick(img, Color(0.86, 0.68, 0.24), Color(0.72, 0.52, 0.14), Color(0.50, 0.34, 0.08), Color(1.0, 0.90, 0.42), 0.96)
	var rim := Color(0.42, 0.26, 0.06, 0.90)
	var gold_hi := Color(1.0, 0.95, 0.58, 0.98)
	var gold_mid := Color(1.0, 0.80, 0.22, 0.92)
	for x in range(12, W - 12):
		img.set_pixel(x, 12, rim); img.set_pixel(x, H - 13, rim)
		img.set_pixel(x, 14, gold_hi); img.set_pixel(x, H - 15, gold_hi)
	for y in range(12, H - 12):
		img.set_pixel(12, y, rim); img.set_pixel(W - 13, y, rim)
		img.set_pixel(14, y, gold_hi); img.set_pixel(W - 15, y, gold_hi)
	var c := Vector2(float(W) * 0.5, float(H) * 0.5)
	for y in range(18, H - 18):
		for x in range(14, W - 14):
			var p := Vector2(float(x) + 0.5, float(y) + 0.5) - c
			var dist := p.length()
			if dist < 11.5:
				img.set_pixel(x, y, gold_hi)
			elif dist < 16.5:
				img.set_pixel(x, y, gold_mid)
			elif dist < 29.0:
				var ang := p.angle()
				var wave := pow(absf(cos(ang * 4.0)), 6.0)
				if dist < 17.0 + wave * 12.0:
					img.set_pixel(x, y, gold_mid if dist > 22.0 else gold_hi)


static func _draw_lava_brick(img: Image) -> void:
	_fill_bevel_brick(img, Color(0.24, 0.17, 0.16), Color(0.16, 0.11, 0.11), Color(0.10, 0.07, 0.07), Color(0.95, 0.36, 0.10), 0.96)
	var c := Vector2(float(W) * 0.5, float(H) * 0.5)
	var cracks := [
		[Vector2(14, 18), Vector2(36, 36), c, Vector2(68, 72), Vector2(82, 92)],
		[Vector2(80, 18), Vector2(62, 40), c, Vector2(30, 74), Vector2(15, 92)],
		[Vector2(48, 12), Vector2(52, 34), c, Vector2(44, 78), Vector2(49, 98)],
		[Vector2(12, 56), Vector2(32, 52), c, Vector2(66, 58), Vector2(84, 53)],
	]
	for path in cracks:
		for i in range(path.size() - 1):
			_paint_glow_seg(img, path[i], path[i + 1], 4.8, Color(0.88, 0.24, 0.05, 0.90))
			_paint_glow_seg(img, path[i], path[i + 1], 2.2, Color(1.0, 0.82, 0.22, 0.98))
	for y in range(int(c.y) - 12, int(c.y) + 13):
		for x in range(int(c.x) - 12, int(c.x) + 13):
			var d := Vector2(float(x) - c.x, float(y) - c.y).length()
			if d < 5.0:
				img.set_pixel(x, y, Color(1.0, 0.95, 0.55, 1.0))
			elif d < 10.5:
				img.set_pixel(x, y, Color(1.0, 0.45, 0.10, 0.95))


static func _paint_glow_seg(img: Image, a: Vector2, b: Vector2, r: float, col: Color) -> void:
	var ab := b - a
	var ab2 := maxf(0.001, ab.length_squared())
	for y in range(maxi(4, int(minf(a.y, b.y) - r)), mini(H - 4, int(maxf(a.y, b.y) + r + 1))):
		for x in range(maxi(4, int(minf(a.x, b.x) - r)), mini(W - 4, int(maxf(a.x, b.x) + r + 1))):
			var p := Vector2(float(x), float(y))
			var t := clampf((p - a).dot(ab) / ab2, 0.0, 1.0)
			if (p - (a + ab * t)).length() <= r:
				img.set_pixel(x, y, col)


static func _draw_ice_brick(img: Image) -> void:
	_fill_bevel_brick(img, Color(0.68, 0.94, 1.0), Color(0.46, 0.82, 0.98), Color(0.32, 0.66, 0.90), Color(0.86, 0.98, 1.0), 0.88)
	var shine := Color(0.95, 0.99, 1.0, 0.72)
	for y in range(10, H - 10):
		for x in range(10, W - 10):
			var band1 := absf(float(x) * 0.9 - float(y) + 12.0)
			var band2 := absf(float(x) * 0.9 - float(y) - 24.0)
			if band1 < 5.0 or band2 < 3.0:
				img.set_pixel(x, y, shine)
	var c := Vector2(float(W) * 0.5, float(H) * 0.5)
	for k in range(3):
		var dir := Vector2.from_angle(float(k) * PI / 3.0) * 18.0
		_paint_glow_seg(img, c - dir, c + dir, 1.6, Color(0.96, 1.0, 1.0, 0.92))


static func _draw_water_brick(img: Image) -> void:
	_fill_bevel_brick(img, Color(0.18, 0.58, 0.92), Color(0.12, 0.44, 0.82), Color(0.08, 0.30, 0.68), Color(0.48, 0.82, 0.98), 0.92)
	for row_y: int in [26, 46, 66, 86]:
		for x in range(12, W - 12):
			var wy: int = row_y + int(round(sin(float(x) * 0.24 + float(row_y)) * 2.4))
			if wy > 8 and wy < H - 8:
				img.set_pixel(x, wy, Color(0.75, 0.94, 1.0, 0.82))
				img.set_pixel(x, wy + 1, Color(0.45, 0.80, 0.98, 0.65))


static func _draw_grave_brick(img: Image) -> void:
	_fill_bevel_brick(img, Color(0.26, 0.22, 0.30), Color(0.18, 0.15, 0.22), Color(0.12, 0.10, 0.16), Color(0.46, 0.40, 0.56), 0.94)
	_paint_glow_seg(img, Vector2(18, 22), Vector2(44, 48), 1.3, Color(0.08, 0.06, 0.10, 0.85))
	_paint_glow_seg(img, Vector2(76, 30), Vector2(54, 64), 1.3, Color(0.08, 0.06, 0.10, 0.85))
	_paint_glow_seg(img, Vector2(22, 86), Vector2(68, 76), 1.3, Color(0.08, 0.06, 0.10, 0.85))
