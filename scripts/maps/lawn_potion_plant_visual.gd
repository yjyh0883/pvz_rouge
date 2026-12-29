extends Node2D
class_name LawnPotionPlantVisual

## 植物吸收僵尸毒药后的通用分层负面视觉层（适配全图鉴平面序列帧，零 Autoload 静态引用）
## - BaseLayer (z=-1)：暗紫破损毒渍底座 + 向下警示标 ▼ + 催化5s倒计时危险环
## - MainNode  (z= 4)：四类药水专属负面动态特效（黑烟火花/骨胶盾与黏液/暗雾紫汗/催化眩晕螺旋与十字预警）

const NODE_NAME: String = "LawnPotionVisual"
const MIRE_DARK := Color(0.29, 0.11, 0.33, 0.72)  # #4A1C54
const MIRE_DEEP := Color(0.15, 0.05, 0.19, 0.82)
const TOXIC_GREEN := Color(0.45, 0.96, 0.38, 0.78)
const DANGER_RED := Color(0.96, 0.24, 0.20, 0.92)
const PHASE_TINT_KEY: String = "lawn_potion_phase"

var _plant: Node = null
var _potion_id: String = ""
var _t: float = 0.0
var _last_shield: float = 0.0
var _base_layer: Node2D = null
var _cloak_phase_on: bool = false


class _BaseLayer extends Node2D:
	var owner_fx: LawnPotionPlantVisual = null
	func _draw() -> void:
		if owner_fx != null and is_instance_valid(owner_fx):
			owner_fx._draw_base(self)


static func attach_or_sync(plant: Node) -> void:
	if plant == null or not is_instance_valid(plant):
		return
	var pid: String = str(plant.get_meta(LawnPotionPlantFx.META_POISONED, ""))
	var existing: LawnPotionPlantVisual = plant.get_node_or_null(NODE_NAME) as LawnPotionPlantVisual
	if pid == "":
		if existing != null:
			existing.queue_free()
		return
	if existing == null:
		existing = LawnPotionPlantVisual.new()
		existing.name = NODE_NAME
		existing.z_index = 4
		plant.add_child(existing)
	existing.setup_for(plant, pid)


func setup_for(plant: Node, pid: String) -> void:
	_plant = plant
	_potion_id = pid
	_last_shield = float(plant.get_meta(LawnPotionPlantFx.META_BONE_SHIELD, 0.0))
	if _base_layer == null:
		_base_layer = _BaseLayer.new()
		_base_layer.name = "BaseStain"
		_base_layer.z_index = -1
		_base_layer.owner_fx = self
		add_child(_base_layer)
	set_process(true)
	_sync_cloak_phase_tint()
	if DisplayServer.get_name() != "headless":
		queue_redraw()
		_base_layer.queue_redraw()


func _exit_tree() -> void:
	_plant = null
	_base_layer = null


func _process(delta: float) -> void:
	if _plant == null or not is_instance_valid(_plant) or not bool(_plant.get("is_active")):
		set_process(false)
		return
	_t += delta
	_sync_cloak_phase_tint()
	if _potion_id == IZombiePotionCatalog.GEL:
		var cur_sh: float = float(_plant.get_meta(LawnPotionPlantFx.META_BONE_SHIELD, 0.0))
		if _last_shield > 0.0 and cur_sh <= 0.0 and DisplayServer.get_name() != "headless" and _plant.get_parent() != null:
			FeedbackFX.spawn_ring_burst(_plant.get_parent(), (_plant as Node2D).position, Color(0.55, 0.94, 0.88, 0.92), 46.0, 0.28)
		_last_shield = cur_sh
	if DisplayServer.get_name() != "headless":
		queue_redraw()
		if _base_layer != null:
			_base_layer.queue_redraw()


func _sync_cloak_phase_tint() -> void:
	if _potion_id != IZombiePotionCatalog.CLOAK or _plant == null or not is_instance_valid(_plant):
		return
	var tc: TintCompositor = _plant.get("tint_comp") as TintCompositor
	var sp: CanvasItem = _plant.get("anim_sprite") as CanvasItem
	if tc == null or sp == null:
		return
	var immune_now: bool = BattleClock.now_ms() < int(_plant.get_meta(LawnPotionPlantFx.META_CLOAK_UNTIL_MS, 0))
	if immune_now != _cloak_phase_on:
		_cloak_phase_on = immune_now
		if immune_now:
			tc.set_factor(PHASE_TINT_KEY, Color(0.95, 0.90, 1.08, 0.66), sp)
		else:
			tc.clear_factor(PHASE_TINT_KEY, sp)


func _draw_base(c: CanvasItem) -> void:
	if _plant == null or not is_instance_valid(_plant):
		return
	var pulse: float = 0.5 + 0.5 * sin(_t * 4.2)
	var now_ms: int = BattleClock.now_ms()
	var stain_col: Color = MIRE_DARK
	if _potion_id == IZombiePotionCatalog.GEL:
		stain_col = Color(0.11, 0.34, 0.32, 0.78)
	elif _potion_id == IZombiePotionCatalog.RAGE and now_ms >= int(_plant.get_meta(LawnPotionPlantFx.META_RAGE_UNTIL_MS, 0)):
		stain_col = Color(0.38, 0.08, 0.14, 0.80)

	# Dark cracked toxic stain under roots
	c.draw_set_transform(Vector2(0.0, 26.0), 0.0, Vector2(1.0, 0.40))
	c.draw_circle(Vector2.ZERO, 34.0, Color(stain_col.r, stain_col.g, stain_col.b, 0.54 + 0.12 * pulse))
	c.draw_circle(Vector2(-3.0, 2.0), 23.0, Color(MIRE_DEEP.r, MIRE_DEEP.g, MIRE_DEEP.b, 0.70))
	c.draw_arc(Vector2.ZERO, 33.0, 0.0, TAU, 26, Color(TOXIC_GREEN.r, TOXIC_GREEN.g, TOXIC_GREEN.b, 0.24 + 0.14 * pulse), 2.0)

	# Catalyst 5s shrinking countdown ring + orthogonal neighbor warning chevrons
	if _potion_id == IZombiePotionCatalog.CATALYST:
		var end_ms: int = int(_plant.get_meta(LawnPotionPlantFx.META_CATALYST_END_MS, 0))
		if end_ms > 0:
			var frac: float = clampf(float(end_ms - now_ms) / (LawnPotionPlantFx.CATALYST_BACKFIRE_SEC * 1000.0), 0.0, 1.0)
			var urgent: bool = (end_ms - now_ms) <= 2000
			var ring_col: Color = (Color(1.0, 0.22, 0.16, 0.95) if fmod(_t * 7.0, 1.0) > 0.4 else Color(1.0, 0.86, 0.26, 0.95)) if urgent else Color(1.0, 0.78, 0.22, 0.88)
			c.draw_arc(Vector2.ZERO, 39.0, 0.0, TAU, 32, Color(0.18, 0.06, 0.04, 0.55), 5.0)
			c.draw_arc(Vector2.ZERO, 39.0, -PI * 0.5, -PI * 0.5 + TAU * frac, 32, ring_col, 4.2)
			c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			if urgent:
				_draw_catalyst_neighbor_warnings(c, pulse)
			return
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_catalyst_neighbor_warnings(c: CanvasItem, pulse: float) -> void:
	var a: float = 0.45 + 0.45 * pulse
	var col: Color = Color(1.0, 0.28, 0.14, a)
	for dir: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
		var p: Vector2 = dir * Vector2(54.0, 58.0)
		var perp: Vector2 = Vector2(-dir.y, dir.x)
		c.draw_colored_polygon(PackedVector2Array([p + dir * 8.0, p - dir * 3.0 + perp * 7.0, p - dir * 3.0 - perp * 7.0]), col)


func _draw() -> void:
	if _plant == null or not is_instance_valid(_plant):
		return
	var now_ms: int = BattleClock.now_ms()
	var pulse: float = 0.5 + 0.5 * sin(_t * 5.0)
	# Downward crimson-purple debuff chevron at base front (signals hazard, never positive aura)
	var dy: float = 34.0 + pulse * 1.4
	draw_colored_polygon(PackedVector2Array([
		Vector2(-6.5, dy - 1.0), Vector2(6.5, dy - 1.0), Vector2(0.0, dy + 6.5)
	]), Color(0.14, 0.04, 0.12, 0.90))
	draw_colored_polygon(PackedVector2Array([
		Vector2(-5.0, dy), Vector2(5.0, dy), Vector2(0.0, dy + 5.0)
	]), Color(0.92, 0.26, 0.42, 0.96))

	match _potion_id:
		IZombiePotionCatalog.RAGE:
			_draw_rage_fx(now_ms < int(_plant.get_meta(LawnPotionPlantFx.META_RAGE_UNTIL_MS, 0)))
		IZombiePotionCatalog.GEL:
			_draw_gel_fx(float(_plant.get_meta(LawnPotionPlantFx.META_BONE_SHIELD, 0.0)))
		IZombiePotionCatalog.CLOAK:
			_draw_cloak_fx(now_ms < int(_plant.get_meta(LawnPotionPlantFx.META_CLOAK_UNTIL_MS, 0)))
		IZombiePotionCatalog.CATALYST:
			_draw_catalyst_fx(int(_plant.get_meta(LawnPotionPlantFx.META_CATALYST_END_MS, 0)) - now_ms)


func _draw_rage_fx(is_boost: bool) -> void:
	# Rising dark soot puffs in both phases
	for i: int in range(3):
		var ph: float = fposmod(_t * 0.85 + float(i) * 0.33, 1.0)
		var px: float = sin(_t * 3.0 + float(i) * 2.2) * 14.0
		var py: float = 6.0 - ph * 46.0
		draw_circle(Vector2(px, py), 4.2 + ph * 3.8, Color(0.20, 0.14, 0.18, (1.0 - ph) * 0.56))
	if is_boost:
		var jx: float = sin(_t * 34.0) * 2.2
		for i: int in range(3):
			var ph: float = fposmod(_t * 1.9 + float(i) * 0.34, 1.0)
			var sx: float = jx + (float(i) - 1.0) * 15.0 + cos(_t * 9.0 + float(i)) * 4.0
			var sy: float = 10.0 - ph * 40.0
			draw_colored_polygon(PackedVector2Array([
				Vector2(sx, sy - 5.0), Vector2(sx + 3.0, sy + 1.0), Vector2(sx, sy + 5.0), Vector2(sx - 2.0, sy + 1.0)
			]), Color(1.0, 0.56, 0.18, (1.0 - ph) * 0.92))
	else:
		# Phase 2 bleed drops
		for i: int in range(2):
			var ph: float = fposmod(_t * 0.95 + float(i) * 0.5, 1.0)
			var dx: float = -16.0 if i == 0 else 16.0
			var dy: float = -10.0 + ph * 36.0
			draw_circle(Vector2(dx, dy), 3.0, Color(0.78, 0.12, 0.24, (1.0 - ph) * 0.90))


func _draw_gel_fx(shield_hp: float) -> void:
	if shield_hp > 0.0:
		var ratio: float = clampf(shield_hp / LawnPotionPlantFx.BONE_GEL_SHIELD_HP, 0.0, 1.0)
		var arc_col: Color = Color(0.54, 0.94, 0.88, 0.38 + 0.38 * ratio)
		draw_arc(Vector2(0.0, -2.0), 30.0, -2.55, -0.59, 18, arc_col, 3.0)
		draw_arc(Vector2(0.0, -2.0), 30.0, 0.52, 2.62, 18, Color(0.28, 0.68, 0.66, 0.34 + 0.32 * ratio), 2.8)
		# Shield micro-bar at base
		draw_rect(Rect2(-19.0, 27.0, 38.0, 6.0), Color(0.08, 0.06, 0.05, 0.92))
		draw_rect(Rect2(-17.0, 29.0, 34.0 * ratio, 2.0), Color(0.52, 0.98, 0.92, 0.98))
	# Heavy sticky teal ooze drips (always visible to signify permanent slow & glove-lock)
	for i: int in range(2):
		var ph: float = fposmod(_t * 0.72 + float(i) * 0.5, 1.0)
		var dx: float = -18.0 if i == 0 else 19.0
		var dy: float = 4.0 + ph * 24.0
		draw_circle(Vector2(dx, dy), 3.1, Color(0.32, 0.84, 0.76, (1.0 - ph) * 0.82))


func _draw_cloak_fx(immune: bool) -> void:
	# Swirling dark-violet mist veil
	var a: float = 0.58 if immune else 0.42
	for i: int in range(2):
		var ang: float = _t * (2.4 if immune else 1.2) + float(i) * PI
		var p: Vector2 = Vector2(cos(ang) * 24.0, (4.0 if immune else 14.0) + sin(ang * 2.0) * 8.0)
		draw_circle(p, 9.0 if immune else 7.5, Color(0.46, 0.24, 0.68, a * 0.58))
		draw_circle(p + Vector2(5.0, -2.0), 5.5, Color(0.76, 0.58, 0.96, a * 0.42))
	# Purple anxious sweat drop near top-right
	var ph: float = fposmod(_t * 0.8, 1.0)
	var sp: Vector2 = Vector2(20.0, -28.0 + ph * 12.0)
	draw_colored_polygon(PackedVector2Array([sp + Vector2(0, -5), sp + Vector2(3.5, 2), sp + Vector2(-3.5, 2)]), Color(0.76, 0.42, 0.98, (1.0 - ph) * 0.92))
	draw_circle(sp + Vector2(0, 2), 3.2, Color(0.76, 0.42, 0.98, (1.0 - ph) * 0.92))


func _draw_catalyst_fx(rem_ms: int) -> void:
	var urgent: bool = rem_ms <= 2000
	# Dizzy spiral coil hovering near top-right
	var center: Vector2 = Vector2(18.0, -29.0)
	var pts: PackedVector2Array = PackedVector2Array()
	for s: int in range(18):
		var k: float = float(s) / 17.0
		var ang: float = _t * (8.0 if urgent else 4.5) + k * TAU * 2.0
		pts.append(center + Vector2(cos(ang), sin(ang)) * (1.8 + k * 7.0))
	draw_polyline(pts, DANGER_RED if urgent else Color(1.0, 0.86, 0.28, 0.92), 2.2, true)
	if urgent:
		var pulse: float = 0.5 + 0.5 * sin(_t * 20.0)
		draw_arc(Vector2(0.0, -4.0), 28.0 + pulse * 5.0, 0.0, TAU, 24, Color(1.0, 0.26, 0.14, 0.55 + 0.35 * pulse), 2.8)
