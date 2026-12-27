extends CanvasLayer
class_name StartBannerOverlay

## 原版 PvZ 开局三段提示动画（准备...安放...植物！）
## 使用 _process(clamped dt) 驱动，避免场景加载首帧卡顿导致 Tween(ignore_time_scale) 瞬间快进跳过整段动画

const TEX_READY := "res://assets/ui/start_ready.png"
const TEX_SET := "res://assets/ui/start_set.png"
const TEX_PLANT := "res://assets/ui/start_plant.png"
const MAX_STEP_DT := 0.05
const FADE_IN_SEC := 0.10
const POP_UP_SEC := 0.18
const SETTLE_SEC := 0.08
const FADE_OUT_SEC := 0.18

var _pic: TextureRect = null
var _steps: Array[Dictionary] = []
var _step_idx: int = -1
var _step_t: float = 0.0
var _fading_out: bool = false
var _fade_out_t: float = 0.0
var _playing: bool = false


static func play(host: Node) -> StartBannerOverlay:
	if host == null or not is_instance_valid(host) or not host.is_inside_tree():
		return null
	if DisplayServer.get_name() == "headless":
		return null
	var ov := StartBannerOverlay.new()
	ov.name = "StartBannerOverlay"
	ov.layer = 60
	host.add_child(ov)
	ov.start_sequence()
	return ov


func start_sequence() -> void:
	if _pic == null:
		var root_box := Control.new()
		root_box.set_anchors_preset(Control.PRESET_FULL_RECT)
		root_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(root_box)

		_pic = TextureRect.new()
		_pic.name = "StartBannerTex"
		_pic.set_anchors_preset(Control.PRESET_CENTER)
		_pic.offset_left = -280.0
		_pic.offset_top = -100.0
		_pic.offset_right = 280.0
		_pic.offset_bottom = 100.0
		_pic.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_pic.grow_vertical = Control.GROW_DIRECTION_BOTH
		_pic.custom_minimum_size = Vector2(560.0, 200.0)
		_pic.size = Vector2(560.0, 200.0)
		_pic.pivot_offset = _pic.size * 0.5
		_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pic.modulate.a = 0.0
		root_box.add_child(_pic)

	_steps.clear()
	for cfg in [
		{"path": TEX_READY, "hold": 0.36, "sc": 1.06},
		{"path": TEX_SET, "hold": 0.36, "sc": 1.08},
		{"path": TEX_PLANT, "hold": 0.62, "sc": 1.18},
	]:
		var p := str(cfg["path"])
		var tx := load(p) as Texture2D if ResourceLoader.exists(p) else null
		if tx != null:
			_steps.append({"tex": tx, "hold": float(cfg["hold"]), "sc": float(cfg["sc"])})
	if _steps.is_empty():
		queue_free()
		return

	Sfx.play("ready_set_plant", 0.0, -1.0)
	_step_idx = -1
	_fading_out = false
	_fade_out_t = 0.0
	_playing = true
	_advance_step()


func _advance_step() -> void:
	_step_idx += 1
	_step_t = 0.0
	if _step_idx >= _steps.size():
		_fading_out = true
		_fade_out_t = 0.0
		return
	var st := _steps[_step_idx]
	if is_instance_valid(_pic):
		_pic.texture = st["tex"] as Texture2D
		_pic.scale = Vector2(0.45, 0.45)
		_pic.modulate.a = 0.0


func _process(delta: float) -> void:
	if not _playing or not is_instance_valid(_pic):
		return
	var dt := minf(delta / maxf(0.1, Engine.time_scale), MAX_STEP_DT)
	if _fading_out:
		_fade_out_t += dt
		_pic.modulate.a = maxf(0.0, 1.0 - _fade_out_t / FADE_OUT_SEC)
		if _fade_out_t >= FADE_OUT_SEC:
			_playing = false
			queue_free()
		return
	var st := _steps[_step_idx]
	var target_sc := float(st["sc"])
	var hold := float(st["hold"])
	var total := POP_UP_SEC + SETTLE_SEC + hold
	_step_t += dt
	_pic.modulate.a = clampf(_step_t / FADE_IN_SEC, 0.0, 1.0)
	if _step_t <= POP_UP_SEC:
		var u := _step_t / POP_UP_SEC
		var back := 1.0 + 2.70158 * pow(u - 1.0, 3.0) + 1.70158 * pow(u - 1.0, 2.0)
		var sc := lerpf(0.45, target_sc, back)
		_pic.scale = Vector2(sc, sc)
	elif _step_t <= POP_UP_SEC + SETTLE_SEC:
		var u2 := (_step_t - POP_UP_SEC) / SETTLE_SEC
		var sc2 := lerpf(target_sc, 1.0, u2)
		_pic.scale = Vector2(sc2, sc2)
	else:
		_pic.scale = Vector2.ONE
	if _step_t >= total:
		_advance_step()
