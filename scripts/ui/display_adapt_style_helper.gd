extends RefCounted
class_name DisplayAdaptStyleHelper

## 画面与 UI 适配弹窗的 PvZ1 风格与亮绿安全框绘制助手（1280x720 基准）


static func draw_safe_guide(ctrl: Control) -> void:
	var vp := ctrl.get_viewport()
	if vp == null:
		return
	var vsz := vp.get_visible_rect().size
	var sm := PlatformProfile.get_safe_margins_viewport(vp)
	var l := float(sm["left"])
	var t := float(sm["top"])
	var r := maxf(l + 40.0, vsz.x - float(sm["right"]))
	var b := maxf(t + 40.0, vsz.y - float(sm["bottom"]))
	var col := Color(0.36, 1.0, 0.42, 0.95)
	var dim_col := Color(0.36, 1.0, 0.42, 0.48)
	ctrl.draw_dashed_line(Vector2(l, t), Vector2(r, t), dim_col, 2.5, 10.0)
	ctrl.draw_dashed_line(Vector2(r, t), Vector2(r, b), dim_col, 2.5, 10.0)
	ctrl.draw_dashed_line(Vector2(r, b), Vector2(l, b), dim_col, 2.5, 10.0)
	ctrl.draw_dashed_line(Vector2(l, b), Vector2(l, t), dim_col, 2.5, 10.0)
	var arm := 30.0
	var w := 5.0
	ctrl.draw_line(Vector2(l, t), Vector2(l + arm, t), col, w)
	ctrl.draw_line(Vector2(l, t), Vector2(l, t + arm), col, w)
	ctrl.draw_line(Vector2(r, t), Vector2(r - arm, t), col, w)
	ctrl.draw_line(Vector2(r, t), Vector2(r, t + arm), col, w)
	ctrl.draw_line(Vector2(l, b), Vector2(l + arm, b), col, w)
	ctrl.draw_line(Vector2(l, b), Vector2(l, b - arm), col, w)
	ctrl.draw_line(Vector2(r, b), Vector2(r - arm, b), col, w)
	ctrl.draw_line(Vector2(r, b), Vector2(r, b - arm), col, w)


static func style_stepper_button(btn: Button) -> void:
	btn.custom_minimum_size = Vector2(46.0, 42.0) if PlatformProfile.is_mobile() else Vector2(38.0, 38.0)
	btn.focus_mode = Control.FOCUS_NONE
	VisualAssets.apply_small_button_style(btn)
	btn.add_theme_font_size_override("font_size", FontStyles.sz(20, 22))
	var dark_ink := Color(0.23, 0.13, 0.04, 1.0)
	btn.add_theme_color_override("font_color", dark_ink)
	btn.add_theme_color_override("font_hover_color", Color(0.14, 0.07, 0.01, 1.0))
	btn.add_theme_color_override("font_pressed_color", dark_ink)
	btn.add_theme_constant_override("outline_size", 0)
	FontStyles.apply_title(btn)


static func format_info_text(mode: String, mlabel: String, vsz: Vector2, win_sz: Vector2i) -> String:
	if PlatformProfile.is_mobile():
		var hint := "拖动下方边距可实时预览亮绿安全框" if mode != "custom" else "手动拉伸模式：可微调横纵比例"
		return "当前模式：%s  ·  %s" % [mlabel, hint]
	return "模式:%s  |  逻辑视口:%d×%d  |  窗口:%d×%d" % [mlabel, int(round(vsz.x)), int(round(vsz.y)), win_sz.x, win_sz.y]
