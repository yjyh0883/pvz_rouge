extends RefCounted
class_name ZombieGardenTaiji

## 太极僵尸（garden_taiji · 方案 A）：
## - 慢速护阵先锋；周期停步展开旋转黑白阴阳太极气旋（2.8s）
## - 气旋期间将正面直射子弹柔和偏转至上下方（绝不误杀玩家前排植物！），吸收上限 6 层
## - 投掷/喷雾/火焰/陷阱/地刺/雷电绕过；眩晕/黄油/寒冰菇可立即打断气旋
## - 收势时按吸收层数赋予自身与身后 165px 内最多 2 名队友减伤护体（0.60x~0.75x）并轻推前滑
## 零 Autoload 与零 ZombieBase 静态引用，兼容独立 --script 数据校验。

const VORTEX_CD: float = 6.5
const VORTEX_DUR: float = 2.8
const MAX_ABSORB: int = 6
const AURA_BASE_DUR: float = 3.5
const AURA_PER_ORB: float = 0.45
const ALLY_RANGE_X: float = 165.0
const ALLY_BASE_PUSH: float = 22.0
const ALLY_PER_ORB_PUSH: float = 6.0
const BYPASS_TYPES: Array[String] = ["fume", "lob", "burn", "trap", "spike", "electric"]

class _TaijiVortexNode extends Node2D:
	var spin: float = 0.0
	var absorbed: int = 0
	var pulse: float = 0.0

	func _ready() -> void:
		position = Vector2(-34.0, -18.0)
		z_index = 8

	func _process(delta: float) -> void:
		spin += delta * 3.8
		if pulse > 0.0: pulse = maxf(0.0, pulse - delta * 3.0)
		queue_redraw()

	func _draw() -> void:
		var r: float = 26.0 + pulse * 6.0
		# 外圈气劲光环
		draw_arc(Vector2.ZERO, r + 5.0, spin, spin + TAU * 0.72, 20, Color(0.45, 0.92, 0.98, 0.72 + pulse * 0.2), 2.6)
		draw_arc(Vector2.ZERO, r + 8.0, -spin * 0.8, -spin * 0.8 + TAU * 0.55, 18, Color(1.0, 0.90, 0.52, 0.62), 2.0)
		# 旋转阴阳双鱼（100% 不透明，白底/绿草均清晰！）
		draw_circle(Vector2.ZERO, r, Color(0.96, 0.97, 0.98, 0.96))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 28, Color(0.10, 0.12, 0.16, 0.98), 2.2)
		var black_pts := PackedVector2Array()
		for i in range(15):
			var a := spin + float(i) * (PI / 14.0)
			black_pts.append(Vector2(cos(a), sin(a)) * r)
		draw_colored_polygon(black_pts, Color(0.10, 0.11, 0.14, 0.98))
		var top_dir := Vector2(cos(spin - PI * 0.5), sin(spin - PI * 0.5)) * (r * 0.5)
		var bot_dir := -top_dir
		draw_circle(top_dir, r * 0.5, Color(0.10, 0.11, 0.14, 0.98))
		draw_circle(bot_dir, r * 0.5, Color(0.96, 0.97, 0.98, 0.98))
		draw_circle(top_dir, r * 0.16, Color(0.96, 0.97, 0.98, 0.98))
		draw_circle(bot_dir, r * 0.16, Color(0.10, 0.11, 0.14, 0.98))
		# 已吸收能量珠（最多 6 颗环绕）
		for i in range(absorbed):
			var oa := -spin * 1.4 + float(i) * (TAU / float(maxi(1, absorbed)))
			var op := Vector2(cos(oa), sin(oa)) * (r + 12.0)
			draw_circle(op, 4.2, Color(0.45, 0.96, 1.0, 0.96))
			draw_circle(op, 2.0, Color(1.0, 1.0, 1.0, 0.96))

class _ReflectedShot extends Node2D:
	var direction := Vector2.LEFT
	var damage: float = 0.0
	var speed: float = 340.0
	var life: float = 3.5
	var attacker: Node = null
	var color := Color(0.63, 0.90, 0.32)

	func _process(delta: float) -> void:
		life -= delta
		if life <= 0.0: queue_free(); return
		var from := global_position
		var to := from + direction * speed * delta
		var grid := get_tree().get_first_node_in_group("grid_manager")
		var best: Node2D = null
		var distance := INF
		if grid != null:
			for candidate: Variant in grid.call("get_all_plants"):
				var plant := candidate as Node2D
				if not is_instance_valid(plant) or not bool(plant.get("is_active")): continue
				var center := plant.global_position + Vector2(0, -12)
				if (center - from).dot(direction) < 0.0: continue
				var closest := Geometry2D.get_closest_point_to_segment(center, from, to)
				if center.distance_squared_to(closest) > 32.0 * 32.0: continue
				var hit_t := from.distance_squared_to(center)
				if hit_t < distance: distance = hit_t; best = plant
		if best != null:
			best.call("take_damage", damage, attacker if is_instance_valid(attacker) else null)
			queue_free()
		else:
			global_position = to
			queue_redraw()

	func _draw() -> void:
		draw_line(-direction * 17.0, Vector2.ZERO, color, 3.0, true)
		draw_circle(Vector2.ZERO, 7.0, color)
		draw_circle(Vector2(-2, -2), 2.5, Color.WHITE)

static func _state(zb: Node) -> Dictionary:
	var raw: Variant = zb.get("trait_state")
	if raw is Dictionary: return raw as Dictionary
	var created: Dictionary = {}; zb.set("trait_state", created); return created

static func _play_anim(zb: Node, anim_name: String) -> void:
	var sp := zb.get("anim_sprite") as AnimatedSprite2D
	if sp != null and sp.sprite_frames != null and sp.sprite_frames.has_animation(anim_name): sp.play(anim_name)

static func _set_tint(zb: Node, key: String, col: Color, clear: bool = false) -> void:
	var tc: Variant = zb.get("tint_comp")
	var sp := zb.get("anim_sprite") as AnimatedSprite2D
	if tc == null or sp == null: return
	if clear: (tc as Object).call("clear_factor", key, sp)
	else: (tc as Object).call("set_factor", key, col, sp)

static func _popup(zb: Node2D, text: String, col: Color) -> void:
	if zb == null or zb.get_parent() == null: return
	if zb.has_method("is_hidden_in_fog") and bool(zb.call("is_hidden_in_fog")): return
	FeedbackFX.spawn_floating_text(zb.get_parent(), zb.position + Vector2(0.0, -64.0), text, col, 15)

static func on_spawn(zb: Node) -> void:
	var st := _state(zb)
	st["taiji_cd"] = 2.4
	st["taiji_vortex_t"] = 0.0
	st["taiji_absorbed"] = 0
	st["taiji_aura_t"] = 0.0
	st["taiji_aura_mult"] = 1.0

static func get_damage_mult(zb: Node) -> float:
	if zb == null or not is_instance_valid(zb): return 1.0
	var raw: Variant = zb.get("trait_state")
	if not (raw is Dictionary): return 1.0
	var st := raw as Dictionary
	return float(st.get("taiji_aura_mult", 1.0)) if float(st.get("taiji_aura_t", 0.0)) > 0.0 else 1.0

static func tick_aura(zb: Node, delta: float) -> void:
	if zb == null or not is_instance_valid(zb): return
	var raw: Variant = zb.get("trait_state")
	if not (raw is Dictionary): return
	var st := raw as Dictionary
	var at := float(st.get("taiji_aura_t", 0.0))
	if at <= 0.0: return
	at = maxf(0.0, at - delta); st["taiji_aura_t"] = at
	if at <= 0.0:
		st["taiji_aura_mult"] = 1.0
		_set_tint(zb, "taiji_aura", Color.WHITE, true)

static func _remove_vortex(zb: Node) -> void:
	if zb == null or not is_instance_valid(zb): return
	var v := zb.get_node_or_null("TaijiVortexFX")
	if v != null: v.queue_free()

static func _end_vortex(zb: Node2D, grant_shield: bool) -> void:
	var st := _state(zb)
	var absorbed := int(st.get("taiji_absorbed", 0))
	st["taiji_vortex_t"] = 0.0
	st["taiji_absorbed"] = 0
	_remove_vortex(zb)
	if not grant_shield:
		_play_anim(zb, "eat" if bool(zb.get("is_eating")) else "walk")
		return
	var dur := AURA_BASE_DUR + float(absorbed) * AURA_PER_ORB
	var mult := 0.60 if absorbed > 0 else 0.75
	_apply_aura(zb, dur, mult)
	var pushed := 0
	var tree := zb.get_tree()
	if tree != null:
		var z_row := int(zb.get("row"))
		for zv in ZombieSpatialCache.get_near_rows(tree, z_row, 1):
			var oz := zv as Node2D
			if oz == null or not is_instance_valid(oz) or oz == zb or not bool(oz.get("is_active")): continue
			var dx := oz.position.x - zb.position.x
			if dx < -10.0 or dx > ALLY_RANGE_X: continue
			_apply_aura(oz, dur, mult)
			oz.position.x = maxf(80.0, oz.position.x - (ALLY_BASE_PUSH + float(absorbed) * ALLY_PER_ORB_PUSH))
			pushed += 1
			if pushed >= 2: break
	if zb.get_parent() != null and (not zb.has_method("is_hidden_in_fog") or not bool(zb.call("is_hidden_in_fog"))):
		FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position + Vector2(0.0, -16.0), Color(0.50, 0.94, 1.0, 0.85), 76.0, 0.34)
		_popup(zb, "借力护阵×%d!" % (1 + pushed) if pushed > 0 else "阴阳护体!", Color(0.62, 0.96, 1.0))
	_play_anim(zb, "eat" if bool(zb.get("is_eating")) else "walk")

static func _apply_aura(zb: Node, dur: float, mult: float) -> void:
	var st := _state(zb)
	st["taiji_aura_t"] = maxf(float(st.get("taiji_aura_t", 0.0)), dur)
	st["taiji_aura_mult"] = minf(float(st.get("taiji_aura_mult", 1.0)), mult)
	_set_tint(zb, "taiji_aura", Color(0.86, 0.96, 1.16))

static func process_state(zb: Node2D, delta: float) -> Variant:
	if zb == null: return null
	var st := _state(zb)
	var vt := float(st.get("taiji_vortex_t", 0.0))
	if vt > 0.0:
		if bool(zb.get("is_stunned")):
			_end_vortex(zb, false); return null
		vt -= delta; st["taiji_vortex_t"] = vt
		var v := zb.get_node_or_null("TaijiVortexFX") as _TaijiVortexNode
		if v != null: v.absorbed = int(st.get("taiji_absorbed", 0))
		if vt <= 0.0:
			_end_vortex(zb, false)
		return true
	if bool(zb.get("is_eating")) or bool(zb.get("is_stunned")) or zb.position.x > 1120.0:
		return null
	var cd := float(st.get("taiji_cd", VORTEX_CD)) - delta
	st["taiji_cd"] = cd
	if cd > 0.0: return null
	st["taiji_cd"] = VORTEX_CD; st["taiji_vortex_t"] = VORTEX_DUR; st["taiji_absorbed"] = 0
	var fx := _TaijiVortexNode.new(); fx.name = "TaijiVortexFX"; zb.add_child(fx)
	_play_anim(zb, "taiji_guard"); _popup(zb, "太极气旋!", Color(0.70, 0.96, 1.0))
	return true

static func try_deflect_projectile(proj: Node, zb: Node) -> bool:
	if proj == null or zb == null or not is_instance_valid(zb): return false
	var zd := zb.get("zombie_data") as ZombieData
	if zd == null or zd.trait_id != "taiji_vortex" or bool(zb.get("is_stunned")): return false
	var st := _state(zb)
	if float(st.get("taiji_vortex_t", 0.0)) <= 0.0: return false
	var shot := proj as Node2D
	var caster := zb as Node2D
	if shot == null or caster == null or caster.get_parent() == null or proj.is_queued_for_deletion(): return false
	if bool(proj.get("is_lobbed")) or str(proj.get("damage_type_override")) in BYPASS_TYPES: return false
	var dir: Vector2 = proj.get("custom_dir")
	if dir.is_zero_approx(): dir = proj.get("_move_dir")
	if dir.x <= 0.0 or shot.global_position.x > caster.global_position.x: return false
	var abs_n := mini(MAX_ABSORB, int(st.get("taiji_absorbed", 0)) + 1)
	st["taiji_absorbed"] = abs_n
	var v := zb.get_node_or_null("TaijiVortexFX") as _TaijiVortexNode
	if v != null: v.absorbed = abs_n; v.pulse = 1.0
	var returned := _ReflectedShot.new()
	returned.direction = -dir.normalized()
	returned.damage = maxf(0.0, float(proj.get("damage")))
	returned.speed = maxf(120.0, float(proj.get("speed")))
	returned.attacker = zb
	returned.z_index = 17
	if float(proj.get("slow_effect")) > 0.0: returned.color = Color(0.50, 0.85, 1.0)
	caster.get_parent().add_child(returned)
	returned.global_position = shot.global_position
	Sfx.play("hit_metal", 0.14, -6.0)
	proj.queue_free()
	return true

static func on_stun(zb: Node) -> void:
	if zb == null or not is_instance_valid(zb): return
	var st := _state(zb)
	if float(st.get("taiji_vortex_t", 0.0)) > 0.0:
		_end_vortex(zb as Node2D, false)
		_popup(zb as Node2D, "运劲打断!", Color(1.0, 0.78, 0.34))

static func on_death(zb: Node) -> void:
	_remove_vortex(zb)
