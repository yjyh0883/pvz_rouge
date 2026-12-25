extends RefCounted
class_name DisplayAdaptService



const CONFIG_PATH: = "user://pvz_brotato_save.cfg"
const DESIGN_W: = 1280.0
const DESIGN_H: = 720.0
const VALID_MODES: = ["expand", "stretch", "keep", "custom"]
const MODE_LABELS: = {
	"expand": "全面屏扩展",
	"stretch": "铺满拉伸",
	"keep": "等比原画",
	"custom": "手动拉伸",
}
const VALID_FONT_PRESETS: Array[String] = ["auto", "standard", "large", "xlarge"]
const FONT_PRESET_LABELS: = {
	"auto": "自动",
	"standard": "标准",
	"large": "大字",
	"xlarge": "超大",
}
const DEFAULTS: = {
	"fit_mode": "expand",
	"stretch_x": 1.0,
	"stretch_y": 1.0,
	"safe_margin_x": 0.0,
	"safe_margin_y": 0.0,
	"hud_scale": 1.0,
	"font_preset": "auto",
}

static var _loaded: bool = false
static var _cfg: Dictionary = DEFAULTS.duplicate()


static func reload_cache() -> void :
	_loaded = false


static func _sanitize(raw: Dictionary) -> Dictionary:
	var mode: = str(raw.get("fit_mode", "expand"))
	if not (mode in VALID_MODES):
		mode = "expand"
	var fp: = str(raw.get("font_preset", "auto"))
	if not (fp in VALID_FONT_PRESETS):
		fp = "auto"
	return {
		"fit_mode": mode,
		"stretch_x": clampf(float(raw.get("stretch_x", 1.0)), 0.75, 1.25),
		"stretch_y": clampf(float(raw.get("stretch_y", 1.0)), 0.75, 1.25),
		"safe_margin_x": clampf(float(raw.get("safe_margin_x", 0.0)), 0.0, 120.0),
		"safe_margin_y": clampf(float(raw.get("safe_margin_y", 0.0)), 0.0, 60.0),
		"hud_scale": clampf(float(raw.get("hud_scale", 1.0)), 0.85, 1.15),
		"font_preset": fp,
	}


static func _ensure_loaded() -> void :
	if _loaded:
		return
	_loaded = true
	var cf: = ConfigFile.new()
	if cf.load(CONFIG_PATH) == OK:
		_cfg = _sanitize({
			"fit_mode": cf.get_value("display", "fit_mode", DEFAULTS["fit_mode"]),
			"stretch_x": cf.get_value("display", "stretch_x", DEFAULTS["stretch_x"]),
			"stretch_y": cf.get_value("display", "stretch_y", DEFAULTS["stretch_y"]),
			"safe_margin_x": cf.get_value("display", "safe_margin_x", DEFAULTS["safe_margin_x"]),
			"safe_margin_y": cf.get_value("display", "safe_margin_y", DEFAULTS["safe_margin_y"]),
			"hud_scale": cf.get_value("display", "hud_scale", DEFAULTS["hud_scale"]),
			"font_preset": cf.get_value("display", "font_preset", DEFAULTS["font_preset"]),
		})
	else:
		_cfg = DEFAULTS.duplicate()


static func get_settings() -> Dictionary:
	_ensure_loaded()
	return _cfg.duplicate()


static func get_fit_mode() -> String:
	_ensure_loaded()
	return str(_cfg["fit_mode"])


static func get_stretch_x() -> float:
	_ensure_loaded()
	return float(_cfg["stretch_x"])


static func get_stretch_y() -> float:
	_ensure_loaded()
	return float(_cfg["stretch_y"])


static func get_safe_margin_x() -> float:
	_ensure_loaded()
	return float(_cfg["safe_margin_x"])


static func get_safe_margin_y() -> float:
	_ensure_loaded()
	return float(_cfg["safe_margin_y"])


static func get_hud_scale() -> float:
	_ensure_loaded()
	return float(_cfg["hud_scale"])


static func get_font_preset() -> String:
	_ensure_loaded()
	return str(_cfg["font_preset"])


static func get_auto_font_scale() -> float:
	if not PlatformProfile.is_mobile():
		return 1.0
	if DisplayServer.get_name() == "headless":
		return 1.15
	var dpi: int = DisplayServer.screen_get_dpi()
	var win_sz: Vector2i = DisplayServer.window_get_size()
	if dpi >= 120 and win_sz.x > 0 and win_sz.y > 0:
		var phys_h_in: float = float(mini(win_sz.x, win_sz.y)) / float(dpi)
		if phys_h_in < 2.9:
			return 1.20
		if phys_h_in < 3.6:
			return 1.15
		if phys_h_in < 4.5:
			return 1.06
		return 1.00
	return 1.15


static func get_font_scale() -> float:
	match get_font_preset():
		"standard":
			return 1.00
		"large":
			return 1.15
		"xlarge":
			return 1.28
		_:
			return get_auto_font_scale()


static func compute_content_scale(fit_mode: String, sx: float, sy: float) -> Dictionary:
	match fit_mode:
		"stretch":
			return {"aspect": Window.CONTENT_SCALE_ASPECT_IGNORE, "size": Vector2i(1280, 720)}
		"keep":
			return {"aspect": Window.CONTENT_SCALE_ASPECT_KEEP, "size": Vector2i(1280, 720)}
		"custom":
			var cx: = clampf(sx, 0.75, 1.25)
			var cy: = clampf(sy, 0.75, 1.25)
			var k: = maxf(1.0, maxf(cx, cy))
			var vw: = maxi(1280, int(round(DESIGN_W * k / cx)))
			var vh: = maxi(720, int(round(DESIGN_H * k / cy)))
			return {"aspect": Window.CONTENT_SCALE_ASPECT_IGNORE, "size": Vector2i(vw, vh)}
		_:
			return {"aspect": Window.CONTENT_SCALE_ASPECT_EXPAND, "size": Vector2i(1280, 720)}


static func apply_to_tree(tree: SceneTree, allow_headless: bool = false) -> void :
	_ensure_loaded()
	if tree == null or tree.root == null:
		return
	if DisplayServer.get_name() != "headless" or allow_headless:
		var cs: = compute_content_scale(str(_cfg["fit_mode"]), float(_cfg["stretch_x"]), float(_cfg["stretch_y"]))
		tree.root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		tree.root.content_scale_aspect = int(cs["aspect"])
		tree.root.content_scale_size = cs["size"] as Vector2i
	var mvh: = load("res://scripts/ui/mobile_viewport_helper.gd") as Script
	if mvh != null:
		mvh.call("refresh_active_layouts", tree)


static func save_and_apply(patch: Dictionary, tree: SceneTree = null, allow_headless: bool = false) -> Dictionary:
	_ensure_loaded()
	var merged: = _cfg.duplicate()
	for k in patch.keys():
		if merged.has(k):
			merged[k] = patch[k]
	_cfg = _sanitize(merged)
	var cf: = ConfigFile.new()
	cf.load(CONFIG_PATH)
	for k in _cfg.keys():
		cf.set_value("display", str(k), _cfg[k])
	cf.save(CONFIG_PATH)
	if tree != null:
		apply_to_tree(tree, allow_headless)
	return _cfg.duplicate()


static func reset_to_defaults(tree: SceneTree = null, allow_headless: bool = false) -> Dictionary:
	return save_and_apply(DEFAULTS, tree, allow_headless)
