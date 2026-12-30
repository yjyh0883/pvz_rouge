extends RefCounted
class_name FontStyles

## 全局 OFL 开源字体层级管理器（无 Autoload 直接引用，严守 <=300 行）
## 标题/数字/暴击 -> 荆南波波黑 (title_bobohei)
## 正文/词条/说明 -> 思源黑体 SC (noto_sans_cjk_sc，轻度加粗提对比)
## 手写风味/图鉴/事件日志 -> 小赖粗体 (handwriting_xiaolai)
## 回退链自动挂载 pvz_zh.ttf，避免 ☀/♥/★/⚡/→ 等游戏符号缺字

const TITLE_FONT_PATH := "res://assets/fonts/title_bobohei.ttf"
const BODY_FONT_PATH := "res://assets/fonts/noto_sans_cjk_sc.otf"
const FLAVOR_FONT_PATH := "res://assets/fonts/handwriting_xiaolai.ttf"
const FALLBACK_FONT_PATH := "res://assets/fonts/pvz_zh.ttf"
const BODY_EMBOLDEN := 0.22

const INK_PARCHMENT_PRIMARY := Color(0.09, 0.05, 0.02, 1.0)
const INK_PARCHMENT_MUTED := Color(0.24, 0.14, 0.055, 1.0)
const INK_DARK_PRIMARY := Color(0.99, 0.97, 0.91, 1.0)
const INK_DARK_SECONDARY := Color(0.88, 0.83, 0.73, 1.0)

static var _cache: Dictionary = {}


static func sz(desktop_px: int, mobile_floor: int = 0, max_px: int = 44) -> int:
	var sc := DisplayAdaptService.get_font_scale()
	var out := int(round(float(desktop_px) * sc))
	if PlatformProfile.is_mobile():
		var floor_px := maxi(18, mobile_floor)
		out = maxi(out, floor_px)
	return mini(out, maxi(desktop_px, max_px))


static func outline_for_size(font_px: int, dark_bg: bool = true) -> int:
	if not dark_bg:
		return 0
	if font_px >= 22:
		return 3
	if font_px >= 16:
		return 2
	return 1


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
	var f_title: Font = _wrap_with_fallbacks(raw_title, [raw_body, f_fb], 0.0) if raw_title != null else f_fb
	var f_body: Font = _wrap_with_fallbacks(raw_body, [raw_title, f_fb], BODY_EMBOLDEN) if raw_body != null else f_fb
	var f_flavor: Font = _wrap_with_fallbacks(raw_flavor, [raw_body, f_fb], 0.0) if raw_flavor != null else f_fb

	_cache["title"] = f_title
	_cache["body"] = f_body
	_cache["flavor"] = f_flavor


static func _wrap_with_fallbacks(base: FontFile, cands: Array, embolden: float = 0.0) -> Font:
	var fv := FontVariation.new()
	fv.base_font = base
	if embolden > 0.0:
		fv.variation_embolden = embolden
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
		ctrl.add_theme_font_size_override("font_size", sz(size, 16))


static func apply_body(ctrl: Control, size: int = -1) -> void:
	if ctrl == null:
		return
	var f := get_body_font()
	if f != null:
		ctrl.add_theme_font_override("font", f)
	if size > 0:
		ctrl.add_theme_font_size_override("font_size", sz(size, 14))


static func apply_flavor(ctrl: Control, size: int = -1) -> void:
	if ctrl == null:
		return
	var f := get_flavor_font()
	if f != null:
		ctrl.add_theme_font_override("font", f)
	if size > 0:
		ctrl.add_theme_font_size_override("font_size", sz(size, 15))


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
		rtl.add_theme_font_size_override("normal_font_size", sz(body_size, 16))
	if bold_size > 0:
		rtl.add_theme_font_size_override("bold_font_size", sz(bold_size, 17))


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
	lbl.add_theme_constant_override("shadow_outline_size", 0)


static func apply_hud_fonts(hud: Node) -> void:
	if hud == null:
		return
	for key: String in ["sun_label", "lives_label", "brain_label", "_gold_label", "_toast_label"]:
		var lbl := hud.get(key) as Control
		if lbl != null:
			apply_title(lbl)


static func build_font_preset_row(vbox: VBoxContainer, on_pick: Callable) -> Dictionary:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0.0, 42.0 if PlatformProfile.is_mobile() else 40.0)
	row.add_theme_constant_override("separation", 8)
	vbox.add_child(row)

	var lbl := Label.new()
	lbl.text = "文字大小"
	lbl.custom_minimum_size = Vector2(96.0, 0.0)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", sz(15, 16))
	lbl.add_theme_color_override("font_color", INK_DARK_PRIMARY)
	row.add_child(lbl)

	var btns := {}
	for pid: String in DisplayAdaptService.VALID_FONT_PRESETS:
		var btn := Button.new()
		btn.name = "FontPresetBtn_" + pid
		btn.text = str(DisplayAdaptService.FONT_PRESET_LABELS[pid])
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 42.0 if PlatformProfile.is_mobile() else 38.0)
		btn.add_theme_font_size_override("font_size", sz(14, 15))
		btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(on_pick.bind(pid))
		row.add_child(btn)
		btns[pid] = btn
	return btns


static func refresh_font_preset_buttons(btns: Dictionary, active_id: String) -> void:
	for pid in btns.keys():
		var btn := btns[pid] as Button
		if btn == null:
			continue
		if str(pid) == active_id:
			VisualAssets.apply_cta_button_style(btn)
		else:
			VisualAssets.apply_stone_button_style(btn)

## Keep dense card captions legible without allowing the label to grow outside its card.
static func compact_label(lbl: Label, desktop_px: int, mobile_floor: int, max_px: int = 20) -> void:
	lbl.add_theme_font_size_override("font_size", sz(desktop_px, mobile_floor, max_px))
	lbl.clip_text = true
	lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

## Fixed viewport for full prose; vertical text can grow and be read by touch scrolling.
static func reading_scroll(parent: Control, lbl: Label, pos: Vector2, area: Vector2) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.name = "ReadingScroll"
	scroll.position = pos; scroll.size = area
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	lbl.position = Vector2.ZERO; lbl.custom_minimum_size = Vector2.ZERO
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	parent.add_child(scroll)
	scroll.add_child(lbl)
	TouchScrollGestureController.attach(scroll, "vertical", true)
	return scroll
