extends RefCounted
class_name BlindboxMorphFX

## 盲盒分队（chaos_seed）模仿者式变身动画与分帧预热器
## 1) 进战后每帧预热 1 株候选植物场景与精灵帧，消除种植盲盒时的瞬时磁盘加载卡顿
## 2) 种植触发盲盒变异时，在原位呈现原版模仿者旋转蓄力 → 白紫烟云爆开 → 真身弹跳揭晓动画
## 零 Autoload 静态引用。

const NODE_NAME := "BlindboxMorphFX"
const PREWARM_NODE_NAME := "BlindboxPrewarmer"
const SPIN_DUR_NORMAL := 0.52
const SPIN_DUR_BOMBER := 0.38
const SMOKE_DUR := 0.48
const PUFF_COUNT := 10
const SPARK_COUNT := 8

static var _scene_cache: Dictionary = {}
static var _exists_cache: Dictionary = {}


static func get_cached_scene(plant_id: String, path: String) -> PackedScene:
	if _scene_cache.has(plant_id):
		var cached: Variant = _scene_cache[plant_id]
		if cached is PackedScene:
			return cached as PackedScene
	if path == "" or not ResourceLoader.exists(path):
		return null
	var ps := load(path) as PackedScene
	if ps != null:
		_scene_cache[plant_id] = ps
	return ps


static func get_valid_scene_ids(raw_ids: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for cid: String in raw_ids:
		if not _exists_cache.has(cid):
			_exists_cache[cid] = ResourceLoader.exists("res://scenes/plants/%s.tscn" % cid)
		if bool(_exists_cache[cid]):
			out.append(cid)
	return out


static func start_prewarm(gm: Node) -> void:
	if gm == null or not is_instance_valid(gm) or DisplayServer.get_name() == "headless":
		return
	if gm.get_node_or_null(PREWARM_NODE_NAME) != null:
		return
	var runner := _PrewarmRunner.new()
	runner.name = PREWARM_NODE_NAME
	var queue: Array[String] = []
	var tree := gm.get_tree()
	var dr := tree.root.get_node_or_null("DataRegistry") if tree != null else null
	if dr != null and dr.has_method("get_all_plant_ids"):
		for id_v in (dr.call("get_all_plant_ids") as Array):
			var sid := str(id_v)
			if RandomPlantMorphService.is_blindbox_eligible(sid):
				queue.append(sid)
	runner.queue = queue
	gm.add_child(runner)


static func play_morph(plant: Node2D, is_miracle: bool = false) -> Node2D:
	if plant == null or not is_instance_valid(plant):
		return null
	var old := plant.get_node_or_null(NODE_NAME)
	if old != null and is_instance_valid(old):
		old.queue_free()
	var is_bomber: bool = plant.get("explosion_timer") != null
	var spin_dur := SPIN_DUR_BOMBER if is_bomber else SPIN_DUR_NORMAL
	if is_bomber:
		var cur_t: float = float(plant.get("explosion_timer"))
		plant.set("explosion_timer", maxf(cur_t, spin_dur + 0.42))
	elif plant.get("attack_timer") != null:
		plant.set("attack_timer", maxf(float(plant.get("attack_timer")), spin_dur))
	plant.set_meta("blindbox_morph_playing", true)
	plant.set_meta("blindbox_morph_done", false)
	var fx := _MorphSequence.new()
	fx.name = NODE_NAME
	fx.plant = plant
	fx.spin_dur = spin_dur
	fx.is_miracle = is_miracle
	fx.z_index = 12
	plant.add_child(fx)
	Sfx.play("imitater_morph", 0.04)
	return fx


class _PrewarmRunner extends Node:
	var queue: Array[String] = []
	var _warmed_imitater: bool = false

	func _process(_delta: float) -> void:
		if not _warmed_imitater:
			_warmed_imitater = true
			ImitaterVisuals.get_sprite_frames()
			ImitaterVisuals.get_portrait_texture()
			return
		if queue.is_empty():
			queue_free()
			return
		var pid: String = queue.pop_front()
		var path := "res://scenes/plants/%s.tscn" % pid
		BlindboxMorphFX.get_cached_scene(pid, path)
		VisualAssets.get_plant_frames(pid)


class _MorphSequence extends Node2D:
	var plant: Node2D = null
	var spin_dur: float = SPIN_DUR_NORMAL
	var is_miracle: bool = false
	var _t: float = 0.0
	var _revealed: bool = false
	var _imitater_sp: AnimatedSprite2D = null
	var _puffs: Array[Dictionary] = []
	var _sparks: Array[Dictionary] = []
	var _orig_anim_vis: bool = true
	var _orig_star_vis: bool = true

	func _ready() -> void:
		if plant == null or not is_instance_valid(plant):
			queue_free()
			return
		var anim := plant.get("anim_sprite") as CanvasItem
		if anim != null and is_instance_valid(anim):
			_orig_anim_vis = anim.visible
			anim.visible = false
		var sl := plant.get("star_label") as CanvasItem
		if sl != null and is_instance_valid(sl):
			_orig_star_vis = sl.visible
			sl.visible = false
		if DisplayServer.get_name() != "headless":
			_imitater_sp = AnimatedSprite2D.new()
			_imitater_sp.name = "ImitaterSpinner"
			_imitater_sp.sprite_frames = ImitaterVisuals.get_sprite_frames()
			_imitater_sp.position = Vector2(0.0, 2.0)
			_imitater_sp.scale = Vector2(0.95, 0.95)
			if _imitater_sp.sprite_frames != null and _imitater_sp.sprite_frames.has_animation("idle"):
				_imitater_sp.play("idle")
			add_child(_imitater_sp)
			queue_redraw()

	func _exit_tree() -> void:
		if not _revealed and plant != null and is_instance_valid(plant):
			_restore_plant_visibility()
			plant.set_meta("blindbox_morph_playing", false)

	func _restore_plant_visibility() -> void:
		var anim := plant.get("anim_sprite") as CanvasItem
		if anim != null and is_instance_valid(anim):
			anim.visible = _orig_anim_vis
		var sl := plant.get("star_label") as CanvasItem
		if sl != null and is_instance_valid(sl):
			sl.visible = _orig_star_vis

	func _process(delta: float) -> void:
		if plant == null or not is_instance_valid(plant) or not bool(plant.get("is_active")):
			queue_free()
			return
		_t += delta
		if not _revealed:
			var u := clampf(_t / maxf(0.05, spin_dur), 0.0, 1.0)
			if _imitater_sp != null and is_instance_valid(_imitater_sp):
				var ang := u * u * TAU * 2.5
				var c := cos(ang)
				var sx := (1.0 if c >= 0.0 else -1.0) * maxf(0.14, absf(c)) * lerpf(0.92, 1.12, u)
				var sy := lerpf(0.95, 1.14, u) + sin(ang * 2.0) * 0.08
				_imitater_sp.scale = Vector2(sx, sy)
				_imitater_sp.position = Vector2(0.0, 2.0 - sin(u * PI) * 14.0)
				_imitater_sp.rotation = sin(u * TAU * 3.0) * 0.10 * u
				var glow := 1.0 + pow(u, 2.2) * 0.65
				_imitater_sp.modulate = Color(glow, glow * 0.95, glow * 1.08, 1.0)
			if _t >= spin_dur:
				_trigger_reveal()
		else:
			var st := _t - spin_dur
			if st >= SMOKE_DUR:
				queue_free()
				return
		if DisplayServer.get_name() != "headless":
			queue_redraw()

	func _trigger_reveal() -> void:
		_revealed = true
		if _imitater_sp != null and is_instance_valid(_imitater_sp):
			_imitater_sp.queue_free()
			_imitater_sp = null
		_restore_plant_visibility()
		plant.set_meta("blindbox_morph_playing", false)
		plant.set_meta("blindbox_morph_done", true)
		var anim := plant.get("anim_sprite") as Node2D
		if anim != null and is_instance_valid(anim):
			var star_lv: int = int(plant.get("star_level"))
			var target_s := 1.06 + float(maxi(1, star_lv) - 1) * 0.04
			anim.scale = Vector2(target_s * 0.45, target_s * 0.45)
			var tw := plant.create_tween()
			tw.tween_property(anim, "scale", Vector2(target_s * 1.18, target_s * 1.18), 0.13).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(anim, "scale", Vector2(target_s, target_s), 0.11)
			var tc: Variant = plant.get("tint_comp")
			if tc is TintCompositor:
				var fcol := Color(2.0, 1.88, 1.35, 1.0) if is_miracle else Color(1.9, 1.78, 2.0, 1.0)
				(tc as TintCompositor).play_hit_flash(plant, anim, fcol, 0.16)
		if DisplayServer.get_name() != "headless":
			_spawn_smoke_data()

	func _spawn_smoke_data() -> void:
		_puffs.clear(); _sparks.clear()
		for i in range(PUFF_COUNT):
			var ang := float(i) * (TAU / float(PUFF_COUNT)) + randf_range(-0.22, 0.22)
			_puffs.append({
				"dir": Vector2(cos(ang), sin(ang) * 0.78),
				"dist": randf_range(26.0, 50.0),
				"r0": randf_range(12.0, 18.0),
				"r1": randf_range(24.0, 34.0),
				"lift": randf_range(12.0, 26.0),
				"tint": Color(0.98, 0.94, 0.86) if is_miracle else Color(0.95, 0.92, 0.99),
			})
		for i in range(SPARK_COUNT):
			var ang := float(i) * (TAU / float(SPARK_COUNT)) + randf_range(-0.2, 0.2)
			_sparks.append({
				"dir": Vector2(cos(ang), sin(ang)),
				"dist": randf_range(38.0, 66.0),
				"sz": randf_range(4.0, 7.0),
			})

	func _draw() -> void:
		if DisplayServer.get_name() == "headless":
			return
		if not _revealed:
			var u := clampf(_t / maxf(0.05, spin_dur), 0.0, 1.0)
			var halo_col := Color(1.0, 0.82, 0.34, 0.50 * (0.6 + 0.4 * u)) if is_miracle else Color(0.82, 0.52, 1.0, 0.50 * (0.6 + 0.4 * u))
			draw_arc(Vector2(0.0, 26.0), lerpf(24.0, 38.0, u), 0.0, TAU, 24, halo_col, 2.8)
			if u > 0.65:
				var cu := (u - 0.65) / 0.35
				draw_circle(Vector2(0.0, -4.0), lerpf(10.0, 34.0, cu), Color(1.0, 0.96, 1.0, 0.45 * cu))
			for k in range(4):
				var sa := _t * 9.0 + float(k) * (PI * 0.5)
				var sp := Vector2(cos(sa) * 30.0, sin(sa) * 18.0 - 4.0)
				draw_circle(sp, 3.2, Color(1.0, 0.92, 0.55, 0.85) if is_miracle else Color(0.92, 0.78, 1.0, 0.85))
		else:
			var p := clampf((_t - spin_dur) / SMOKE_DUR, 0.0, 1.0)
			var ease_p := 1.0 - pow(1.0 - p, 2.2)
			var alpha := clampf(1.0 - pow(p, 1.5), 0.0, 1.0)
			if p < 0.28:
				var fa := (1.0 - p / 0.28) * 0.75
				draw_circle(Vector2(0.0, -4.0), lerpf(22.0, 56.0, p / 0.28), Color(1.0, 0.97, 1.0, fa))
			for pf: Dictionary in _puffs:
				var d := pf["dir"] as Vector2
				var pos := d * (float(pf["dist"]) * ease_p) + Vector2(0.0, -float(pf["lift"]) * ease_p - 6.0)
				var rad := lerpf(float(pf["r0"]), float(pf["r1"]), ease_p)
				var tc := pf["tint"] as Color
				draw_circle(pos, rad + 2.0, Color(0.56, 0.46, 0.68, 0.24 * alpha))
				draw_circle(pos, rad, Color(tc.r, tc.g, tc.b, 0.84 * alpha))
			var sc := Color(1.0, 0.88, 0.36, alpha) if is_miracle else Color(0.94, 0.72, 1.0, alpha)
			for spk: Dictionary in _sparks:
				var pos := (spk["dir"] as Vector2) * (float(spk["dist"]) * ease_p) + Vector2(0.0, -8.0)
				var sz := float(spk["sz"]) * (1.0 - p * 0.5)
				draw_line(pos + Vector2(-sz, 0.0), pos + Vector2(sz, 0.0), sc, 2.0)
				draw_line(pos + Vector2(0.0, -sz), pos + Vector2(0.0, sz), sc, 2.0)
