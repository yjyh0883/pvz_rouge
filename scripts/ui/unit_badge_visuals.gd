extends RefCounted
class_name UnitBadgeVisuals

## 单位头顶状态徽章统一绘制器（PvZ1 粗描边 + PvZ2 圆形色底白图标）
## 用「颜色 + 图标」替代头顶汉字/方括号文字；全部由 _draw 实时绘制，不生成节点文字。

const ICON_DIR := "res://assets/ui/unit_badges/"

const ECO_META := {
	"waterlogged": {"icon": "eco_waterlogged", "color": Color(0.13, 0.34, 0.74), "tip": "水涝：积水沤根"},
	"submerged": {"icon": "eco_waterlogged", "color": Color(0.10, 0.25, 0.58), "tip": "深水淹没：沤根并无法行动"},
	"scorched": {"icon": "eco_scorched", "color": Color(0.88, 0.36, 0.16), "tip": "灼烧：酷热烧根"},
	"chilled": {"icon": "eco_chilled", "color": Color(0.26, 0.82, 0.92), "tip": "受寒：低温冻伤减速"},
	"buffed": {"icon": "eco_buffed", "color": Color(0.30, 0.76, 0.34), "tip": "强化：暖意滋养增益"},
	"dehydrated": {"icon": "eco_dehydrated", "color": Color(0.86, 0.64, 0.16), "tip": "干旱：缺水枯萎"},
}

const AFFIX_META := {
	"frenzied": {"icon": "affix_frenzied", "color": Color(0.84, 0.25, 0.23), "tip": "狂暴疾行：移速+25%，啃食速度+38%"},
	"armored_plus": {"icon": "affix_armored", "color": Color(0.36, 0.54, 0.74), "tip": "重装强化：额外+45%护甲"},
	"frost_immune": {"icon": "affix_frost_immune", "color": Color(0.18, 0.66, 0.66), "tip": "抗寒护体：减速抗性+40%"},
	"giant": {"icon": "affix_giant", "color": Color(0.82, 0.56, 0.14), "tip": "巨化体魄：生命与护甲+35%，体型与啃食伤害+40%"},
	"tenacious": {"icon": "affix_frost_immune", "color": Color(0.56, 0.34, 0.78), "tip": "韧性体魄：减速与定身持续时间 -45%"},
	"vanguard": {"icon": "affix_armored", "color": Color(0.28, 0.44, 0.62), "tip": "重盾先锋：额外+25%护甲，穿透后续伤害与溅射副伤减免 35%"},
}

const INSCRIPTION_META := {
	"vanguard": {"icon": "ins_vanguard", "color": Color(0.90, 0.40, 0.14), "tip": "前哨刻印：部署在 5–9 列时伤害与攻速提升"},
	"sniper": {"icon": "ins_sniper", "color": Color(0.16, 0.58, 0.86), "tip": "狙击刻印：部署在 1–2 列时暴击与穿透提升"},
	"martyr": {"icon": "ins_martyr", "color": Color(0.86, 0.22, 0.24), "tip": "殉爆刻印：被啃死时自爆灼烧并击退周围敌人"},
}

static var _tex_cache: Dictionary = {}


static func get_icon(icon_name: String) -> Texture2D:
	if icon_name == "":
		return null
	if _tex_cache.has(icon_name):
		return _tex_cache[icon_name] as Texture2D
	var tex: Texture2D = null
	var path := ICON_DIR + icon_name + ".png"
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	_tex_cache[icon_name] = tex
	return tex


static func make_badge(icon_name: String, diameter: float, accent: Color, tooltip_text: String = "", count: int = 0) -> Control:
	var eff_d := maxf(diameter, 22.0) if PlatformProfile.is_touch_ui() else diameter
	var badge := BadgeIcon.new()
	badge.custom_minimum_size = Vector2(eff_d, eff_d)
	badge.size = Vector2(eff_d, eff_d)
	# 用 PASS 允许悬停触发 tooltip_text，同时不调用 accept_event，点击照常透传至棋盘
	badge.mouse_filter = Control.MOUSE_FILTER_PASS
	badge.z_as_relative = false
	badge.z_index = 8
	apply_badge(badge, icon_name, accent, tooltip_text, count)
	return badge


static func apply_badge(badge: Control, icon_name: String, accent: Color, tooltip_text: String = "", count: int = 0) -> void:
	if badge == null:
		return
	if badge.has_method("setup_visual"):
		badge.call("setup_visual", get_icon(icon_name), accent, tooltip_text, count)
	badge.tooltip_text = tooltip_text
	badge.queue_redraw()


class BadgeIcon extends Control:
	var icon_tex: Texture2D = null
	var accent: Color = Color.WHITE
	var count: int = 0

	func setup_visual(tex: Texture2D, color: Color, tip: String, count_value: int) -> void:
		icon_tex = tex
		accent = color
		tooltip_text = tip
		count = count_value
		queue_redraw()

	func _draw() -> void:
		var d := minf(size.x, size.y)
		if d <= 0.0:
			return
		var c := Vector2(d * 0.5, d * 0.5)
		var r := d * 0.46
		# 落地小投影 + 深色粗描边（PvZ1 手绘轮廓感）
		draw_circle(c + Vector2(0.0, d * 0.07), r, Color(0.05, 0.04, 0.03, 0.62))
		draw_circle(c, r, Color(0.12, 0.10, 0.08, 1.0))
		var inner := r - maxf(1.4, d * 0.105)
		draw_circle(c, inner, accent)
		# 下缘暗面 + 左上高光，形成 PvZ2 圆形徽章的体积感
		draw_circle(c + Vector2(0.0, inner * 0.10), inner * 0.86, accent.darkened(0.10))
		draw_circle(c - Vector2(inner * 0.04, inner * 0.06), inner * 0.84, accent)
		draw_arc(c, inner - maxf(1.0, d * 0.05), PI * 1.02, PI * 1.72, 14, Color(1.0, 1.0, 1.0, 0.46), maxf(1.0, d * 0.055), true)
		if icon_tex != null:
			var isz := d * 0.74
			draw_texture_rect(icon_tex, Rect2(c - Vector2(isz * 0.5, isz * 0.5), Vector2(isz, isz)), false, Color(1.0, 1.0, 1.0, 1.0))
		if count > 1:
			_draw_count(d, c)

	func _draw_count(d: float, c: Vector2) -> void:
		var font := ThemeDB.fallback_font
		if font == null:
			return
		var fs := maxi(11 if PlatformProfile.is_touch_ui() else 9, int(round(d * 0.48)))
		var text := str(count)
		var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var br := maxf(4.8, d * 0.27)
		var bc := c + Vector2(d * 0.25, d * 0.25)
		draw_circle(bc, br + maxf(1.0, d * 0.035), Color(0.10, 0.08, 0.06, 1.0))
		draw_circle(bc, br, Color(0.82, 0.30, 0.16, 1.0))
		var ty := bc.y + (font.get_ascent(fs) - font.get_descent(fs)) * 0.5
		draw_string(font, Vector2(bc.x - tw * 0.5, ty), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 0.96, 0.86, 1.0))