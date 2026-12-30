extends RefCounted
class_name AlmanacStyleHelper

## 图鉴共享拟物样式：木质滚动滑轨、筛选栏暖金/深石双态、连体书签与锁筛选计数章（零 Autoload 静态引用）

const SCROLL_WIDTH := 10.0
const FILTER_ACTIVE_BG := Color("#F2D27A")
const FILTER_ACTIVE_BD := Color("#8A5012")
const FILTER_ACTIVE_INK := Color("#261306")
const FILTER_IDLE_BG := Color("#485366")
const FILTER_IDLE_BD := Color("#76849B")
const FILTER_IDLE_INK := Color("#F5F3EA")
const LOCK_ICON_TINT := Color("#FFE8A0")

static var _sb_track: StyleBoxFlat = null
static var _sb_grab: StyleBoxFlat = null
static var _sb_grab_hi: StyleBoxFlat = null
static var _sb_grab_pr: StyleBoxFlat = null
static var _sb_empty: StyleBoxEmpty = null


static func _ensure_scroll_styles() -> void:
	if _sb_track != null:
		return
	_sb_track = StyleBoxFlat.new()
	_sb_track.bg_color = Color("#24150A")
	_sb_track.border_color = Color(0.42, 0.28, 0.14, 0.72)
	_sb_track.set_border_width_all(1)
	_sb_track.set_corner_radius_all(5)
	_sb_track.content_margin_left = 4; _sb_track.content_margin_right = 4
	_sb_grab = StyleBoxFlat.new()
	_sb_grab.bg_color = Color("#B87D36")
	_sb_grab.border_color = Color("#E6B866")
	_sb_grab.set_border_width_all(1)
	_sb_grab.set_corner_radius_all(4)
	_sb_grab_hi = _sb_grab.duplicate() as StyleBoxFlat
	_sb_grab_hi.bg_color = Color("#D99E4A")
	_sb_grab_pr = _sb_grab.duplicate() as StyleBoxFlat
	_sb_grab_pr.bg_color = Color("#9A6526")
	_sb_empty = StyleBoxEmpty.new()


static func style_wood_scrollbar(ctrl: Control) -> void:
	if ctrl == null:
		return
	var vbar: VScrollBar = null
	if ctrl is ScrollContainer:
		vbar = (ctrl as ScrollContainer).get_v_scroll_bar()
	elif ctrl is RichTextLabel:
		vbar = (ctrl as RichTextLabel).get_v_scroll_bar()
	if vbar == null:
		return
	_ensure_scroll_styles()
	vbar.custom_minimum_size = Vector2(SCROLL_WIDTH, 0.0)
	vbar.add_theme_stylebox_override("scroll", _sb_track)
	vbar.add_theme_stylebox_override("grabber", _sb_grab)
	vbar.add_theme_stylebox_override("grabber_highlight", _sb_grab_hi)
	vbar.add_theme_stylebox_override("grabber_pressed", _sb_grab_pr)
	vbar.add_theme_stylebox_override("decrement", _sb_empty)
	vbar.add_theme_stylebox_override("increment", _sb_empty)


static func apply_filter_btn_style(btn: Button, active: bool, disabled_muted: bool = false) -> void:
	if btn == null:
		return
	btn.modulate = Color(1.0, 1.0, 1.0, 0.56 if disabled_muted else 1.0)
	btn.disabled = disabled_muted
	if active:
		var n := _make_sb(FILTER_ACTIVE_BG, FILTER_ACTIVE_BD, 2, 3, 7)
		var h := _make_sb(FILTER_ACTIVE_BG.lightened(0.10), Color("#FFF2B2"), 2, 3, 7)
		var p := _make_sb(FILTER_ACTIVE_BG.darkened(0.10), FILTER_ACTIVE_BD, 2, 2, 7)
		for st: Array in [["normal", n], ["hover", h], ["pressed", p], ["focus", h], ["disabled", n]]:
			btn.add_theme_stylebox_override(str(st[0]), st[1] as StyleBox)
		btn.add_theme_color_override("font_color", FILTER_ACTIVE_INK)
		btn.add_theme_color_override("font_hover_color", FILTER_ACTIVE_INK)
		btn.add_theme_color_override("font_pressed_color", FILTER_ACTIVE_INK)
		btn.add_theme_color_override("font_focus_color", FILTER_ACTIVE_INK)
		btn.add_theme_color_override("font_disabled_color", FILTER_ACTIVE_INK)
		btn.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0))
		btn.add_theme_constant_override("outline_size", 0)
	else:
		var n := _make_sb(FILTER_IDLE_BG, FILTER_IDLE_BD, 2, 4, 7)
		var h := _make_sb(FILTER_IDLE_BG.lightened(0.14), Color("#98A7BE"), 2, 4, 7)
		var p := _make_sb(FILTER_IDLE_BG.darkened(0.14), FILTER_IDLE_BD, 2, 2, 7)
		var d := _make_sb(Color("#3C4452"), Color("#626C7D"), 2, 3, 7)
		for st: Array in [["normal", n], ["hover", h], ["pressed", p], ["focus", h], ["disabled", d]]:
			btn.add_theme_stylebox_override(str(st[0]), st[1] as StyleBox)
		btn.add_theme_color_override("font_color", FILTER_IDLE_INK)
		btn.add_theme_color_override("font_hover_color", Color.WHITE)
		btn.add_theme_color_override("font_pressed_color", FILTER_IDLE_INK)
		btn.add_theme_color_override("font_focus_color", Color.WHITE)
		btn.add_theme_color_override("font_disabled_color", Color("#C9D1DD"))
		btn.add_theme_color_override("font_outline_color", Color(0.08, 0.10, 0.14, 0.90))
		btn.add_theme_constant_override("outline_size", 2)
	FontStyles.apply_title(btn)


static func setup_locked_filter_btn(btn: Button, locked_count: int, active: bool) -> void:
	if btn == null:
		return
	UiLockIconHelper.apply_button_lock_icon(btn, 20, "")
	btn.add_theme_color_override("icon_normal_color", LOCK_ICON_TINT if not active else FILTER_ACTIVE_INK)
	btn.add_theme_color_override("icon_hover_color", Color.WHITE if not active else FILTER_ACTIVE_INK)
	btn.add_theme_color_override("icon_pressed_color", LOCK_ICON_TINT)
	btn.add_theme_color_override("icon_disabled_color", Color(0.84, 0.80, 0.68, 0.85))
	apply_filter_btn_style(btn, active and locked_count > 0, locked_count <= 0)
	var badge := btn.get_node_or_null("LockCountBadge") as Panel
	if badge == null:
		badge = Panel.new()
		badge.name = "LockCountBadge"
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var lbl := Label.new()
		lbl.name = "CountLbl"
		lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_color_override("font_color", Color.WHITE)
		lbl.add_theme_color_override("font_outline_color", Color(0.18, 0.08, 0.02))
		lbl.add_theme_constant_override("outline_size", 2)
		FontStyles.apply_title(lbl)
		badge.add_child(lbl)
		btn.add_child(badge)
	var bsz := Vector2(22.0, 20.0) if locked_count < 10 else Vector2(28.0, 20.0)
	badge.size = bsz
	badge.position = Vector2(maxf(btn.custom_minimum_size.x, btn.size.x) - bsz.x + 4.0, -5.0)
	badge.add_theme_stylebox_override("panel", _make_sb(Color("#A83B24") if locked_count > 0 else Color("#5A606A"), Color("#F5D88C") if locked_count > 0 else Color("#8B929E"), 1, 1, 8))
	var clbl := badge.get_node("CountLbl") as Label
	clbl.text = str(locked_count)
	clbl.add_theme_font_size_override("font_size", 13)


static func apply_connected_tab_style(btn: Button, bg: Color, bd: Color, active: bool) -> void:
	if btn == null:
		return
	var base_bg := bg.lightened(0.14) if active else bg.darkened(0.28)
	var base_bd := Color("#FFEB70") if active else bd.darkened(0.22)
	var n := StyleBoxFlat.new()
	n.bg_color = base_bg
	n.border_color = base_bd
	n.border_width_left = 3 if active else 2
	n.border_width_top = 3 if active else 2
	n.border_width_right = 3 if active else 2
	n.border_width_bottom = 0 if active else 2
	n.corner_radius_top_left = 8; n.corner_radius_top_right = 8
	n.corner_radius_bottom_left = 0 if active else 6
	n.corner_radius_bottom_right = 0 if active else 6
	n.content_margin_left = 6; n.content_margin_right = 6
	n.content_margin_top = 3; n.content_margin_bottom = 4
	var h := n.duplicate() as StyleBoxFlat
	h.bg_color = bg.lightened(0.22)
	h.border_color = Color(1.0, 0.95, 0.62, 1.0)
	var p := n.duplicate() as StyleBoxFlat
	p.bg_color = bg.darkened(0.12)
	btn.add_theme_stylebox_override("normal", n)
	btn.add_theme_stylebox_override("hover", h)
	btn.add_theme_stylebox_override("pressed", p)
	btn.add_theme_stylebox_override("focus", h)
	btn.add_theme_color_override("font_color", Color(1.0, 0.99, 0.88) if active else Color(0.92, 0.90, 0.84))
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_outline_color", Color(0.10, 0.06, 0.02, 0.95))
	btn.add_theme_constant_override("outline_size", 2)
	FontStyles.apply_title(btn)


static func _make_sb(bg: Color, bd: Color, bw: int, bw_bot: int, rad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = bd
	sb.set_border_width_all(bw)
	sb.border_width_bottom = bw_bot
	sb.set_corner_radius_all(rad)
	sb.content_margin_left = 6; sb.content_margin_right = 6
	sb.content_margin_top = 3; sb.content_margin_bottom = 4
	return sb
