extends Camera2D
class_name BattleCamera




const DEFAULT_CENTER: = Vector2(640.0, 360.0)

var _base_center: Vector2 = DEFAULT_CENTER
var _base_offset: Vector2 = Vector2.ZERO
var _amplitude: Vector2 = Vector2.ZERO
var _duration: float = 0.0
var _elapsed: float = 0.0
var _frequency: float = 22.0
var _pan_tween: Tween = null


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


func shake(amplitude: Vector2, duration: float = 0.22, frequency: float = 22.0) -> void :
	if not amplitude.is_finite() or amplitude.is_zero_approx()\
	or not is_finite(duration) or duration <= 0.0\
	or not is_finite(frequency) or frequency <= 0.0:
		return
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


func _process(delta: float) -> void :
	if get_tree() == null or get_tree().paused:
		return
	_elapsed += delta
	if _elapsed >= _duration:
		stop_shake()
		return
	var decay: = 1.0 - _elapsed / _duration
	var phase: = TAU * _frequency * _elapsed
	offset = _base_offset + Vector2(sin(phase * 0.78) * _amplitude.x, cos(phase) * _amplitude.y) * decay


func stop_shake() -> void :
	if _duration > 0.0:
		offset = _base_offset
	_duration = 0.0
	_elapsed = 0.0
	_amplitude = Vector2.ZERO
	set_process(false)


func pan_to(target_pos: Vector2, duration: float = 0.6) -> Signal:
	if _pan_tween != null and _pan_tween.is_valid():
		_pan_tween.kill()
	_pan_tween = create_tween()
	_pan_tween.tween_property(self, "position", target_pos, maxf(0.02, duration)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return _pan_tween.finished


func apply_mobile_framing(vp: Viewport) -> void :
	if PlatformProfile.is_mobile() and vp != null:
		var vw: = maxf(1280.0, vp.get_visible_rect().size.x)
		var shift_x: = clampf((1440.0 - vw) * 0.3, 0.0, 48.0)
		_base_center = Vector2(DEFAULT_CENTER.x - shift_x, DEFAULT_CENTER.y)
	else:
		_base_center = DEFAULT_CENTER
	if _pan_tween == null or not _pan_tween.is_valid():
		position = _base_center


func reset_view() -> void :
	if _pan_tween != null and _pan_tween.is_valid():
		_pan_tween.kill()
	position = _base_center
	stop_shake()
