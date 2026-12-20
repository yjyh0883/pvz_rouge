extends RefCounted
class_name PlatformProfile

## 跨平台运行时特征抽象（桌面/移动端共码，无静态 Autoload 引用，兼容 --script 校验）

static var _preview_override: int = -1
static var _safe_override: Dictionary = {}


static func is_mobile() -> bool:
	if _preview_override >= 0:
		return _preview_override == 1
	return OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile")


static func set_mobile_preview(enabled: bool) -> void:
	_preview_override = 1 if enabled else 0


static func reset_override() -> void:
	_preview_override = -1
	_safe_override.clear()


static func set_safe_margins_override(left: float, top: float, right: float, bottom: float) -> void:
	_safe_override = {
		"left": maxf(0.0, left),
		"top": maxf(0.0, top),
		"right": maxf(0.0, right),
		"bottom": maxf(0.0, bottom),
	}


static func is_touch_ui() -> bool:
	return is_mobile()


static func should_show_hotkeys() -> bool:
	return not is_mobile()


static func should_use_lite_bt_overlay() -> bool:
	return is_mobile()


static func get_drag_finger_offset() -> Vector2:
	return Vector2(0.0, -44.0) if is_mobile() else Vector2.ZERO


static func get_pickup_radius(base_px: float = 72.0) -> float:
	return maxf(base_px, 94.0) if is_mobile() else base_px


static func get_safe_margins_viewport(vp: Viewport) -> Dictionary:
	if not _safe_override.is_empty():
		return _safe_override.duplicate()
	var zero := {"left": 0.0, "top": 0.0, "right": 0.0, "bottom": 0.0}
	if DisplayServer.get_name() == "headless" or vp == null:
		return zero
	var win_sz := Vector2(DisplayServer.window_get_size())
	var vp_sz := vp.get_visible_rect().size
	if win_sz.x <= 1.0 or win_sz.y <= 1.0 or vp_sz.x <= 1.0 or vp_sz.y <= 1.0:
		return zero
	var safe := DisplayServer.get_display_safe_area()
	if safe.size.x <= 0 or safe.size.y <= 0:
		return zero
	var sx := vp_sz.x / win_sz.x
	var sy := vp_sz.y / win_sz.y
	return {
		"left": maxf(0.0, float(safe.position.x) * sx),
		"top": maxf(0.0, float(safe.position.y) * sy),
		"right": maxf(0.0, maxf(0.0, win_sz.x - float(safe.end.x)) * sx),
		"bottom": maxf(0.0, maxf(0.0, win_sz.y - float(safe.end.y)) * sy),
	}
