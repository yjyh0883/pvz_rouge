extends Camera2D
class_name BattleCamera




const DEFAULT_CENTER: = Vector2(640.0, 360.0)

var _base_center: Vector2 = DEFAULT_CENTER
var _base_zoom: Vector2 = Vector2.ONE
var _base_offset: Vector2 = Vector2.ZERO
var _amplitude: Vector2 = Vector2.ZERO
var _duration: float = 0.0
var _elapsed: float = 0.0
var _frequency: float = 22.0
var _trauma_dir: Vector2 = Vector2.ZERO
var _pan_tween: Tween = null
var _zoom_tween: Tween = null
var last_zoom_peak: float = 1.0


func _ready() -> void :
	position = DEFAULT_CENTER
	anchor_mode = Camera2D.ANCHOR_MODE_DRAG_CENTER
	enabled = true
	add_to_group("battle_camera")
	make_current()
	set_process(false)


func _exit_tree() -> void :
	stop_shake()
	if _pan_tween != null and _pan_tween.is_valid():
		_pan_tween.kill()
	if _zoom_tween != null and _zoom_tween.is_valid():
		_zoom_tween.kill()
	zoom = Vector2.ONE


func shake(amplitude: Vector2, duration: float = 0.22, frequency: float = 22.0) -> void :
	if not amplitude.is_finite() or amplitude.is_zero_approx()\
	or not is_finite(duration) or duration <= 0.0\
	or not is_finite(frequency) or frequency <= 0.0:
		return
	if PlatformProfile.is_mobile(): amplitude = amplitude.limit_length(12.0)
	if _duration <= 0.0:
		_base_offset = offset
		_amplitude = amplitude.abs()
		_frequency = frequency
	else:
		_amplitude = Vector2(maxf(_amplitude.x, absf(amplitude.x)), maxf(_amplitude.y, absf(amplitude.y)))
		_frequency = maxf(_frequency, frequency)
	_duration = maxf(_duration - _elapsed, duration)
	_elapsed = 0.0
	if get_tree() != null and not get_tree().paused:
		offset = _base_offset + Vector2(0.0, _amplitude.y)
	set_process(true)


func shake_scalar(intensity: float, duration: float = 0.22, frequency: float = 22.0) -> void :
	if intensity <= 0.0:
		return
	shake(Vector2(intensity * 0.85, intensity), duration, frequency)


func shake_heavy(intensity: float, duration: float = 0.30, dir: Vector2 = Vector2.ZERO, frequency: float = 28.0) -> void :
	if intensity <= 0.0:
		return
	if dir.length_squared() > 0.001:
		_trauma_dir = dir.normalized()
		var amp := Vector2(intensity * (1.15 if absf(_trauma_dir.x) > absf(_trauma_dir.y) else 0.90), intensity * (1.15 if absf(_trauma_dir.y) >= absf(_trauma_dir.x) else 0.90))
		shake(amp, duration, frequency)
	else:
		_trauma_dir = Vector2.ZERO
		shake(Vector2(intensity * 0.92, intensity), duration, frequency)


func punch_zoom(focus_world_pos: Vector2, zoom_peak: float = 1.06, hold_sec: float = 0.09, recover_sec: float = 0.24) -> void :
	var peak := clampf(zoom_peak, 1.0, 1.12)
	last_zoom_peak = peak
	if peak <= 1.001 or not is_inside_tree() or PlatformProfile.is_mobile():
		return
	var pull := (focus_world_pos - _base_center) * 0.22
	pull.x = clampf(pull.x, -64.0, 64.0)
	pull.y = clampf(pull.y, -36.0, 36.0)
	var target_pos := _base_center + pull
	if _zoom_tween != null and _zoom_tween.is_valid():
		_zoom_tween.kill()
	_zoom_tween = create_tween().set_ignore_time_scale(true)
	_zoom_tween.set_parallel(true)
	_zoom_tween.tween_property(self, "zoom", Vector2(peak, peak), 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_zoom_tween.tween_property(self, "position", target_pos, 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_zoom_tween.chain().tween_interval(maxf(0.02, hold_sec))
	_zoom_tween.chain().set_parallel(true)
	_zoom_tween.tween_property(self, "zoom", Vector2.ONE, maxf(0.08, recover_sec)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_zoom_tween.tween_property(self, "position", _base_center, maxf(0.08, recover_sec)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void :
	if get_tree() == null or get_tree().paused:
		return
	var real_dt: = delta / maxf(0.05, Engine.time_scale)
	_elapsed += real_dt
	if _elapsed >= _duration:
		stop_shake()
		return
	var decay: = 1.0 - _elapsed / _duration
	var nl: = decay * decay
	var phase: = TAU * _frequency * _elapsed
	var kick: = (_trauma_dir * _amplitude.length() * 0.35 * decay) if (_elapsed < _duration * 0.32) else Vector2.ZERO
	offset = _base_offset + Vector2(sin(phase * 0.78) * _amplitude.x, cos(phase) * _amplitude.y) * nl + kick


func stop_shake() -> void :
	if _duration > 0.0:
		offset = _base_offset
	_duration = 0.0
	_elapsed = 0.0
	_amplitude = Vector2.ZERO
	_trauma_dir = Vector2.ZERO
	set_process(false)


func pan_to(target_pos: Vector2, duration: float = 0.6) -> Signal:
	if _pan_tween != null and _pan_tween.is_valid():
		_pan_tween.kill()
	_pan_tween = create_tween()
	_pan_tween.tween_property(self, "position", target_pos, maxf(0.02, duration)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return _pan_tween.finished


func apply_mobile_framing(vp: Viewport, tool_px: float = 66.0, dock_w: float = 118.0) -> void :
	var gm := get_parent() as GameManager
	var mobile := PlatformProfile.is_mobile() and vp != null
	if mobile:
		var roof := gm != null and gm.grid_manager != null and gm.grid_manager.is_roof_layout
		var f := MobileBattleFraming.frame(vp.get_visible_rect().size, PlatformProfile.get_safe_margins_viewport(vp), roof, tool_px, dock_w)
		_base_center = f["center"]
		_base_zoom = Vector2.ONE * float(f["zoom"])
	else:
		_base_center = DEFAULT_CENTER
		_base_zoom = Vector2.ONE
	if _zoom_tween != null and _zoom_tween.is_valid(): _zoom_tween.kill()
	zoom = _base_zoom
	if gm != null:
		var visible_world := Rect2()
		if mobile:
			var world_size := vp.get_visible_rect().size / _base_zoom
			visible_world = Rect2(_base_center - world_size * 0.5, world_size)
		MobileBattleFraming.sync_background(gm.background, mobile, visible_world)
	if _pan_tween == null or not _pan_tween.is_valid():
		position = _base_center
	force_update_scroll()
	UnitLevelPlate.refresh_mobile_crest_scales(get_tree())


func reset_view() -> void :
	if _pan_tween != null and _pan_tween.is_valid():
		_pan_tween.kill()
	if _zoom_tween != null and _zoom_tween.is_valid():
		_zoom_tween.kill()
	zoom = _base_zoom
	last_zoom_peak = 1.0
	position = _base_center
	stop_shake()
