extends RefCounted
class_name FactorComposer

## 多因倍率与全局暂停/时间倍率合成器
## 让不同来源（减速/定身/狂暴/地形/菜单/结算/子弹时间）各自独立登记，解除某一项绝不覆盖其他原因

var _factors: Dictionary = {}

static var _pause_factors: Dictionary = {}
static var _time_scale_factors: Dictionary = {}


func set_factor(key: String, mult: float) -> float:
	if not is_finite(mult) or mult < 0.0:
		return get_product()
	if is_equal_approx(mult, 1.0):
		_factors.erase(key)
	else:
		_factors[key] = mult
	return get_product()


func clear_factor(key: String) -> float:
	_factors.erase(key)
	return get_product()


func get_factor(key: String, default_val: float = 1.0) -> float:
	return float(_factors.get(key, default_val))


func has_factor(key: String) -> bool:
	return _factors.has(key)


func get_product() -> float:
	var prod := 1.0
	for v in _factors.values():
		var m := float(v)
		if m <= 0.0:
			return 0.0
		prod *= m
	return prod


func reset() -> void:
	_factors.clear()


static func set_pause_factor(tree: SceneTree, reason: String, active: bool) -> bool:
	if active:
		_pause_factors[reason] = true
	else:
		_pause_factors.erase(reason)
	var paused_now := is_any_pause_active()
	if tree != null:
		tree.paused = paused_now
	return paused_now


static func is_pause_active(reason: String) -> bool:
	return bool(_pause_factors.get(reason, false))


static func is_any_pause_active() -> bool:
	for v in _pause_factors.values():
		if bool(v):
			return true
	return false


static func get_active_pause_reasons() -> Array[String]:
	var reasons: Array[String] = []
	for k in _pause_factors:
		if bool(_pause_factors[k]):
			reasons.append(str(k))
	return reasons


static func clear_all_pause_factors(tree: SceneTree = null) -> void:
	_pause_factors.clear()
	if tree != null:
		tree.paused = false


static func set_time_scale_factor(reason: String, scale_val: float) -> float:
	if not is_finite(scale_val) or scale_val <= 0.0:
		return get_effective_time_scale()
	if is_equal_approx(scale_val, 1.0):
		_time_scale_factors.erase(reason)
	else:
		_time_scale_factors[reason] = clampf(scale_val, 0.05, 8.0)
	var eff := get_effective_time_scale()
	Engine.time_scale = eff
	return eff


static func clear_time_scale_factor(reason: String) -> float:
	_time_scale_factors.erase(reason)
	var eff := get_effective_time_scale()
	Engine.time_scale = eff
	return eff


static func clear_all_time_scale_factors() -> void:
	_time_scale_factors.clear()
	Engine.time_scale = 1.0


static func get_effective_time_scale() -> float:
	if _time_scale_factors.is_empty():
		return 1.0
	var min_slow := 1.0
	var boost_prod := 1.0
	for v in _time_scale_factors.values():
		var s := float(v)
		if s < 1.0:
			min_slow = minf(min_slow, s)
		elif s > 1.0:
			boost_prod *= s
	return clampf(min_slow * boost_prod, 0.05, 8.0)
