extends RefCounted
class_name DebugThemeHelper

## 调试控制台统一暗色扁平开发 HUD 主题与 4 语义色控件工厂（彻底切断全局 pvz_theme 贴图继承）

const BG_PANEL := Color(0.075, 0.094, 0.129, 0.95)
const BG_HEADER := Color(0.106, 0.133, 0.188, 0.98)
const BG_INPUT := Color(0.098, 0.122, 0.165, 1.0)
const BG_CARD := Color(0.118, 0.141, 0.184, 0.90)
const BORDER_SUBTLE := Color(0.22, 0.27, 0.35, 0.95)
const BORDER_ACCENT := Color(0.32, 0.56, 0.88, 0.92)

# 严格 4 语义色
const COL_NEUTRAL := Color(0.149, 0.169, 0.212, 1.0)    # #262B36 常规动作 / 关态开关
const COL_ACTIVE := Color(0.145, 0.388, 0.922, 1.0)     # #2563EB 开启态开关 / 当前页签 / 选中倍速
const COL_ACTIVE_OK := Color(0.180, 0.490, 0.196, 1.0)  # #2E7D32 沙盒模式高亮
const COL_DANGER := Color(0.620, 0.165, 0.169, 1.0)     # #9E2A2B 破坏性战局操作
const COL_AMBER := Color(0.851, 0.608, 0.149, 1.0)      # #D99B26 场景提示 / 告警 / 回执

const TXT_MAIN := Color(0.90, 0.93, 0.97, 1.0)
const TXT_MUTED := Color(0.58, 0.64, 0.72, 1.0)
const TXT_ON := Color(0.98, 0.99, 1.0, 1.0)

static var _cached_theme: Theme = null


static func make_flat_box(bg: Color, border: Color = BORDER_SUBTLE, border_w: int = 1, radius: int = 4, pad_h: float = 6.0, pad_v: float = 3.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


static func build_theme() -> Theme:
	if _cached_theme != null:
		return _cached_theme
	var t := Theme.new()
	t.default_font_size = 11

	var btn_n := make_flat_box(COL_NEUTRAL, BORDER_SUBTLE, 1, 4, 6.0, 2.0)
	var btn_h := make_flat_box(COL_NEUTRAL.lightened(0.10), BORDER_SUBTLE.lightened(0.20), 1, 4, 6.0, 2.0)
	var btn_p := make_flat_box(COL_ACTIVE, COL_ACTIVE.lightened(0.32), 1, 4, 6.0, 2.0)
	var btn_d := make_flat_box(Color(0.11, 0.13, 0.16, 0.85), Color(0.18, 0.21, 0.26, 0.7), 1, 4, 6.0, 2.0)
	var empty_sb := StyleBoxEmpty.new()

	for cls in ["Button", "OptionButton", "CheckBox", "CheckButton"]:
		t.set_stylebox("normal", cls, btn_n)
		t.set_stylebox("hover", cls, btn_h)
		t.set_stylebox("pressed", cls, btn_p)
		t.set_stylebox("hover_pressed", cls, btn_p.duplicate())
		t.set_stylebox("focus", cls, empty_sb)
		t.set_stylebox("disabled", cls, btn_d)
		t.set_color("font_color", cls, TXT_MAIN)
		t.set_color("font_hover_color", cls, TXT_ON)
		t.set_color("font_pressed_color", cls, TXT_ON)
		t.set_color("font_hover_pressed_color", cls, TXT_ON)
		t.set_color("font_disabled_color", cls, Color(0.42, 0.46, 0.52, 0.8))
		t.set_color("font_outline_color", cls, Color(0, 0, 0, 0))
		t.set_constant("outline_size", cls, 0)
		t.set_font_size("font_size", cls, 11)

	# Keep OptionButton arrow subtle and compact
	t.set_color("arrow_color", "OptionButton", TXT_MUTED)
	t.set_constant("arrow_margin", "OptionButton", 4)
	t.set_stylebox("normal", "CheckBox", empty_sb)
	t.set_stylebox("hover", "CheckBox", empty_sb)
	t.set_stylebox("pressed", "CheckBox", empty_sb)
	t.set_stylebox("hover_pressed", "CheckBox", empty_sb)
	t.set_stylebox("disabled", "CheckBox", empty_sb)

	# PopupMenu (OptionButton dropdown)
	t.set_stylebox("panel", "PopupMenu", make_flat_box(BG_HEADER, BORDER_ACCENT, 1, 4, 4.0, 4.0))
	t.set_stylebox("hover", "PopupMenu", make_flat_box(COL_ACTIVE, COL_ACTIVE.lightened(0.2), 0, 3, 6.0, 2.0))
	t.set_color("font_color", "PopupMenu", TXT_MAIN)
	t.set_color("font_hover_color", "PopupMenu", TXT_ON)
	t.set_font_size("font_size", "PopupMenu", 11)

	# LineEdit
	t.set_stylebox("normal", "LineEdit", make_flat_box(BG_INPUT, BORDER_SUBTLE, 1, 4, 6.0, 3.0))
	t.set_stylebox("focus", "LineEdit", make_flat_box(BG_INPUT, BORDER_ACCENT, 1, 4, 6.0, 3.0))
	t.set_stylebox("read_only", "LineEdit", make_flat_box(BG_INPUT.darkened(0.1), BORDER_SUBTLE, 1, 4, 6.0, 3.0))
	t.set_color("font_color", "LineEdit", TXT_MAIN)
	t.set_color("font_placeholder_color", "LineEdit", TXT_MUTED)
	t.set_color("caret_color", "LineEdit", TXT_ON)
	t.set_font_size("font_size", "LineEdit", 11)

	# Label
	t.set_color("font_color", "Label", TXT_MAIN)
	t.set_color("font_outline_color", "Label", Color(0, 0, 0, 0))
	t.set_constant("outline_size", "Label", 0)
	t.set_font_size("font_size", "Label", 11)

	# Slim dark scrollbar
	t.set_stylebox("scroll", "VScrollBar", make_flat_box(Color(0.08, 0.10, 0.13, 0.6), Color(0, 0, 0, 0), 0, 3, 0.0, 0.0))
	t.set_stylebox("grabber", "VScrollBar", make_flat_box(Color(0.28, 0.34, 0.44, 0.9), Color(0, 0, 0, 0), 0, 3, 0.0, 0.0))
	t.set_stylebox("grabber_highlight", "VScrollBar", make_flat_box(Color(0.38, 0.46, 0.58, 1.0), Color(0, 0, 0, 0), 0, 3, 0.0, 0.0))
	t.set_stylebox("grabber_pressed", "VScrollBar", make_flat_box(COL_ACTIVE, Color(0, 0, 0, 0), 0, 3, 0.0, 0.0))

	_cached_theme = t
	return t


static func style_button(btn: Button, bg: Color, text_col: Color = TXT_MAIN, border_col: Color = Color(0, 0, 0, 0), border_w: int = 1, pad_h: float = 6.0) -> void:
	if btn == null:
		return
	var bcol := border_col if border_col.a > 0.0 else bg.lightened(0.22)
	var n := make_flat_box(bg, bcol, border_w, 4, pad_h, 2.0)
	var h := make_flat_box(bg.lightened(0.11), bcol.lightened(0.18), border_w, 4, pad_h, 2.0)
	var p := make_flat_box(bg.darkened(0.08), bcol.lightened(0.25), border_w, 4, pad_h, 2.0)
	var d := make_flat_box(Color(0.10, 0.12, 0.15, 0.78), Color(0.17, 0.20, 0.25, 0.65), 1, 4, pad_h, 2.0)
	btn.add_theme_stylebox_override("normal", n)
	btn.add_theme_stylebox_override("hover", h)
	btn.add_theme_stylebox_override("pressed", p)
	btn.add_theme_stylebox_override("disabled", d)
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", TXT_ON)
	btn.add_theme_color_override("font_pressed_color", TXT_ON)
	btn.add_theme_color_override("font_disabled_color", Color(0.42, 0.46, 0.52, 0.8))


static func style_toggle(btn: Button, active: bool, active_col: Color = COL_ACTIVE) -> void:
	if btn == null:
		return
	var bg := active_col if active else COL_NEUTRAL
	var bcol := active_col.lightened(0.38) if active else BORDER_SUBTLE
	style_button(btn, bg, TXT_ON if active else TXT_MAIN, bcol, 1, 6.0)
	if btn.has_meta("_base_label"):
		var base_txt := str(btn.get_meta("_base_label"))
		btn.text = ("● " if active else "○ ") + base_txt


static func flash_button(btn: Button) -> void:
	if btn == null or not is_instance_valid(btn) or not btn.is_inside_tree():
		return
	var orig := btn.get_theme_stylebox("normal")
	if not (orig is StyleBoxFlat):
		return
	var flash := (orig as StyleBoxFlat).duplicate() as StyleBoxFlat
	flash.border_color = Color(0.88, 0.94, 1.0, 1.0)
	flash.bg_color = flash.bg_color.lightened(0.18)
	btn.add_theme_stylebox_override("normal", flash)
	var tw := btn.create_tween()
	tw.tween_interval(0.15)
	tw.tween_callback(func() -> void:
		if is_instance_valid(btn):
			btn.add_theme_stylebox_override("normal", orig)
	)


static func make_flat_btn(text: String, bg: Color, on_press: Callable, min_h: float = 25.0, font_sz: int = 11) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(0.0, min_h)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size", font_sz)
	btn.focus_mode = Control.FOCUS_NONE
	style_button(btn, bg, TXT_MAIN)
	btn.pressed.connect(func() -> void:
		flash_button(btn)
		if on_press.is_valid():
			on_press.call()
	)
	return btn


static func make_toggle_btn(base_label: String, active_col: Color, on_toggle: Callable, min_h: float = 25.0) -> Button:
	var btn := Button.new()
	btn.set_meta("_base_label", base_label)
	btn.toggle_mode = true
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.custom_minimum_size = Vector2(0.0, min_h)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size", 11)
	btn.focus_mode = Control.FOCUS_NONE
	btn.clip_text = true
	style_toggle(btn, false, active_col)
	btn.toggled.connect(on_toggle)
	return btn


static func make_label(txt: String, col: Color = TXT_MUTED, sz: int = 10) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	return l


static func make_card() -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", make_flat_box(BG_CARD, Color(0.18, 0.22, 0.29, 0.85), 1, 5, 6.0, 5.0))
	return pc
