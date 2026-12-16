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

	var f_fb: FontFile = raw_fallback.duplicate() as FontFile if raw_fallback != null else null
	var f_title: FontFile = raw_title.duplicate() as FontFile if raw_title != null else f_fb
	var f_body: FontFile = raw_body.duplicate() as FontFile if raw_body != null else f_fb
	var f_flavor: FontFile = raw_flavor.duplicate() as FontFile if raw_flavor != null else f_fb

	if f_title != null:
		var fbs: Array[Font] = []
		if f_body != null and f_body != f_title: fbs.append(f_body)
		if f_fb != null and f_fb != f_title: fbs.append(f_fb)
		f_title.fallbacks = fbs
	if f_body != null and f_fb != null and f_fb != f_body:
		f_body.fallbacks = [f_fb]
	if f_flavor != null and f_fb != null and f_fb != f_flavor:
		f_flavor.fallbacks = [f_fb]

	_cache["title"] = f_title
	_cache["body"] = f_body
	_cache["flavor"] = f_flavor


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


static func apply_hud_fonts(hud: Node) -> void:
	if hud == null:
		return
	for key: String in ["sun_label", "lives_label", "brain_label", "_gold_label", "_toast_label"]:
		var lbl := hud.get(key) as Control
		if lbl != null:
			apply_title(lbl)
