extends RefCounted
class_name TintCompositor

## 多因颜色乘数合成器（受击闪白 / 冰冻减速 / 黄油定身 / 损伤分级 / 阶段强化互不覆盖）

var base_color: Color = Color.WHITE
var _factors: Dictionary = {}
var _flash_tween: Tween = null


func set_base(col: Color, target: CanvasItem = null) -> Color:
	base_color = col
	return apply_to(target)


func set_factor(key: String, col: Color, target: CanvasItem = null) -> Color:
	if col.is_equal_approx(Color.WHITE):
		_factors.erase(key)
	else:
		_factors[key] = col
	return apply_to(target)


func clear_factor(key: String, target: CanvasItem = null) -> Color:
	_factors.erase(key)
	return apply_to(target)


func has_factor(key: String) -> bool:
	return _factors.has(key)


func get_factor(key: String) -> Color:
	return _factors.get(key, Color.WHITE) as Color


func compute() -> Color:
	var out := base_color
	for v in _factors.values():
		var c := v as Color
		out.r *= c.r
		out.g *= c.g
		out.b *= c.b
		out.a *= c.a
	out.a = clampf(out.a, 0.0, 1.0)
	return out


func apply_to(target: CanvasItem) -> Color:
	var col := compute()
	if target != null and is_instance_valid(target):
		target.modulate = col
	return col


func play_hit_flash(host: Node, target: CanvasItem, peak: Color = Color(1.75, 1.75, 1.75, 1.0), fade_sec: float = 0.14) -> void:
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
		_flash_tween = null
	set_factor("hit", peak, target)
	if host == null or not is_instance_valid(host) or not host.is_inside_tree():
		return
	var tw := host.create_tween()
	_flash_tween = tw
	tw.tween_method(func(c: Color) -> void:
		if is_instance_valid(target):
			set_factor("hit", c, target)
	, peak, Color.WHITE, maxf(0.02, fade_sec))
	tw.tween_callback(func() -> void:
		clear_factor("hit", target if is_instance_valid(target) else null)
	)


func reset(target: CanvasItem = null) -> void:
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash_tween = null
	_factors.clear()
	apply_to(target)
