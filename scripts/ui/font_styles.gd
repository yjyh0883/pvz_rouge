extends RefCounted
class_name FontStyles

## 全局 OFL 开源字体层级管理器（无 Autoload 直接引用，严守 <=300 行）
## 标题/数字/暴击 -> 荆南波波黑 (title_bobohei)
## 正文/词条/说明 -> LINE Seed Sans (ui_lineseed)
## 手写风味/图鉴/事件日志 -> 小赖粗体 (handwriting_xiaolai)
## 回退链自动挂载 pvz_zh.ttf，避免 ☀/♥/★/⚡/→ 等游戏符号缺字

const TITLE_FONT_PATH := "res://assets/fonts/title_bobohei.ttf"
const BODY_FONT_PATH := "res://assets/fonts/ui_lineseed.ttf"
const FLAVOR_FONT_PATH := "res://assets/fonts/handwriting_xiaolai.ttf"
const FALLBACK_FONT_PATH := "res://assets/fonts/pvz_zh.ttf"

static var _cache: Dictionary = {}


static func _load_raw_font(path: String) -> FontFile:
	if not ResourceLoader.exists(path):
		return null
	var res := load(path) as FontFile
	return res


static func _ensure_fonts() -> void:
	if _cache.has("title") and _cache.has("body") and _cache.has("flavor"):
		return
	var raw_fallback := _load_raw_font(FALLBACK_FONT_PATH)
	var raw_title := _load_raw_font(TITLE_FONT_PATH)
	var raw_body := _load_raw_font(BODY_FONT_PATH)
	var raw_flavor := _load_raw_font(FLAVOR_FONT_PATH)

	var f_fb: Font = raw_fallback
	var f_title: Font = _wrap_with_fallbacks(raw_title, [raw_body, f_fb]) if raw_title != null else f_fb
	var f_body: Font = _wrap_with_fallbacks(raw_body, [f_fb]) if raw_body != null else f_fb
	var f_flavor: Font = _wrap_with_fallbacks(raw_flavor, [f_fb]) if raw_flavor != null else f_fb

	_cache["title"] = f_title
	_cache["body"] = f_body
	_cache["flavor"] = f_flavor


static func _wrap_with_fallbacks(base: FontFile, cands: Array) -> Font:
	var fv := FontVariation.new()
	fv.base_font = base
	var fbs: Array[Font] = []
	for c_v in cands:
		var f := c_v as Font
		if f != null and f != base and not (f in fbs):
			fbs.append(f)
	fv.fallbacks = fbs
	return fv


static func get_title_font() -> Font:
	_ensure_fonts()
	return _cache.get("title", null) as Font


static func get_body_font() -> Font:
	_ensure_fonts()
	return _cache.get("body", null) as Font


static func get_flavor_font() -> Font:
	_ensure_fonts()
	return _cache.get("flavor", null) as Font


static func apply_title(ctrl: Control, size: int = -1) -> void:
	if ctrl == null:
		return
	var f := get_title_font()
	if f != null:
		ctrl.add_theme_font_override("font", f)
	if size > 0:
		ctrl.add_theme_font_size_override("font_size", size)


static func apply_body(ctrl: Control, size: int = -1) -> void:
	if ctrl == null:
		return
	var f := get_body_font()
	if f != null:
		ctrl.add_theme_font_override("font", f)
	if size > 0:
		ctrl.add_theme_font_size_override("font_size", size)


static func apply_flavor(ctrl: Control, size: int = -1) -> void:
	if ctrl == null:
		return
	var f := get_flavor_font()
	if f != null:
		ctrl.add_theme_font_override("font", f)
	if size > 0:
		ctrl.add_theme_font_size_override("font_size", size)


static func apply_richtext(rtl: RichTextLabel, body_size: int = 14, bold_size: int = 15) -> void:
	if rtl == null:
		return
	var bf := get_body_font()
	var tf := get_title_font()
	if bf != null:
		rtl.add_theme_font_override("normal_font", bf)
	if tf != null:
		rtl.add_theme_font_override("bold_font", tf)
	if body_size > 0:
		rtl.add_theme_font_size_override("normal_font_size", body_size)
	if bold_size > 0:
		rtl.add_theme_font_size_override("bold_font_size", bold_size)


static func apply_clean_ink(lbl: Label, col: Color, size: int = -1, use_title: bool = false) -> void:
	if lbl == null:
		return
	if use_title:
		apply_title(lbl, size)
	else:
		apply_body(lbl, size)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0))
	lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	lbl.add_theme_constant_override("outline_size", 0)
	lbl.add_theme_constant_override("shadow_offset_x", 0)
	lbl.add_theme_constant_override("shadow_offset_y", 0)


static func apply_hud_fonts(hud: Node) -> void:
	if hud == null:
		return
	for key: String in ["sun_label", "lives_label", "brain_label", "_gold_label", "_toast_label"]:
		var lbl := hud.get(key) as Control
		if lbl != null:
			apply_title(lbl)
