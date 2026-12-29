extends RefCounted
class_name UnitLevelPlate

## 三级血条精简挂件（零 Autoload 静态引用）
## - Boss：取消头顶血条/皇冠盾标/大字数值，统一使用屏幕单轨细血槽（头顶仅留瞬时机制微标）
## - 普通植物：满血隐形，受伤时在脚底阴影下沿显示 54×5 极细条（#58A642 → <=33.3% #D95A36），停伤 2.8s 淡至 0.28
## - 常规/精英僵尸：满血隐形，受伤时显示 48×5 极细条，停伤 2.8s 淡至 0.28

const PLANT_CREST_SIZE := Vector2(16.0, 17.0)
const PLANT_CREST_FULL_POS := Vector2(-8.0, -49.0)
const PLANT_CREST_BAR_POS := PLANT_CREST_FULL_POS
const PLANT_BAR_POS := Vector2(-27.0, 34.0)
const PLANT_BAR_SIZE := Vector2(54.0, 5.0)

const ZOMBIE_BAR_POS := Vector2(-24.0, -68.0)
const ZOMBIE_BAR_SIZE := Vector2(48.0, 5.0)
const ZOMBIE_BADGE_SIZE := 16.0
const ZOMBIE_BADGE_FULL_POS := Vector2(-8.0, -73.0)
const ZOMBIE_BADGE_BAR_POS := Vector2(-31.0, -73.0)

const BAR_IDLE_FADE_DELAY := 2.8
const BAR_IDLE_ALPHA := 0.28
const PLANT_HP_OK_COLOR := Color("#58A642")
const PLANT_HP_LOW_COLOR := Color("#D95A36")

static var _plant_bg_sb: StyleBoxFlat = null
static var _plant_ok_sb: StyleBoxFlat = null
static var _plant_low_sb: StyleBoxFlat = null


static func _ensure_plant_styles() -> void:
	if _plant_bg_sb != null:
		return
	_plant_bg_sb = StyleBoxFlat.new()
	_plant_bg_sb.bg_color = Color(0.10, 0.12, 0.10, 0.80)
	_plant_bg_sb.border_color = Color(0.05, 0.06, 0.05, 0.92)
	_plant_bg_sb.set_border_width_all(1)
	_plant_bg_sb.set_corner_radius_all(2)
	_plant_ok_sb = StyleBoxFlat.new()
	_plant_ok_sb.bg_color = PLANT_HP_OK_COLOR
	_plant_ok_sb.set_corner_radius_all(2)
	_plant_low_sb = StyleBoxFlat.new()
	_plant_low_sb.bg_color = PLANT_HP_LOW_COLOR
	_plant_low_sb.set_corner_radius_all(2)


static func mark_damaged(unit: Node) -> void:
	if unit == null or not is_instance_valid(unit):
		return
	unit.set_meta("_hp_bar_idle_t", 0.0)
	var hb := unit.get("health_bar") as ProgressBar
	if hb != null and is_instance_valid(hb):
		hb.modulate.a = 1.0


static func tick_bar_fade(unit: Node, delta: float) -> void:
	if unit == null or not is_instance_valid(unit) or delta <= 0.0:
		return
	var hb := unit.get("health_bar") as ProgressBar
	if hb == null or not is_instance_valid(hb) or not hb.visible:
		return
	var idle_t: float = float(unit.get_meta("_hp_bar_idle_t", 0.0)) + delta
	unit.set_meta("_hp_bar_idle_t", idle_t)
	var target_a: float = (0.70 if PlatformProfile.is_mobile() else BAR_IDLE_ALPHA) if idle_t >= BAR_IDLE_FADE_DELAY else 1.0
	if absf(hb.modulate.a - target_a) > 0.005:
		hb.modulate.a = move_toward(hb.modulate.a, target_a, delta * 2.2)


static func ensure_plant_crest(plant: Node2D) -> Control:
	if plant == null:
		return null
	var existing := plant.get_node_or_null("LevelCrest") as Control
	if existing != null:
		return existing
	var crest := LevelCrest.new()
	crest.name = "LevelCrest"
	crest.position = PLANT_CREST_FULL_POS
	crest.size = PLANT_CREST_SIZE
	crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crest.z_index = 10
	crest.visible = false
	plant.add_child(crest)
	return crest


static func sync_plant_plate(plant: Node, show_bar: bool, show_crest: bool) -> void:
	if plant == null or not is_instance_valid(plant):
		return
	var hb := plant.get("health_bar") as ProgressBar
	var pd := plant.get("plant_data") as PlantData
	var tier := clampi(int(plant.get("star_level")), 1, 9)
	var bar_vis := show_bar and PvzOptionsStyleHelper.is_plant_hp_bar_visible()
	if hb != null and pd != null:
		_ensure_plant_styles()
		var max_hp := maxf(1.0, float(plant.get("max_effective_health")))
		var cur_hp := clampf(float(plant.get("current_health")), 0.0, max_hp)
		var is_low := (cur_hp / max_hp) <= (1.0 / 3.0 + 0.001)
		hb.position = Vector2(-34.0, 32.0) if PlatformProfile.is_mobile() else PLANT_BAR_POS
		hb.size = Vector2(68.0, 8.0) if PlatformProfile.is_mobile() else PLANT_BAR_SIZE
		hb.max_value = max_hp
		hb.value = cur_hp
		hb.add_theme_stylebox_override("background", _plant_bg_sb)
		hb.add_theme_stylebox_override("fill", _plant_low_sb if is_low else _plant_ok_sb)
		hb.z_index = 8
		hb.visible = bar_vis
		if bar_vis and float(plant.get_meta("_hp_bar_idle_t", 0.0)) < BAR_IDLE_FADE_DELAY:
			hb.modulate.a = 1.0
	var crest := ensure_plant_crest(plant as Node2D)
	if crest != null:
		crest.size = Vector2(25.0, 26.0) if PlatformProfile.is_mobile() else PLANT_CREST_SIZE
		crest.position = Vector2(-12.5, -58.0) if PlatformProfile.is_mobile() else PLANT_CREST_BAR_POS
		crest.queue_redraw()
		crest.call("setup_level", tier, StatPipeline.get_star_color(tier), tier >= 4, false)
		crest.visible = show_crest


static func sync_zombie_plate(zb: ZombieBase, show_bar: bool, total_cur: float, total_max: float) -> void:
	if zb == null or not is_instance_valid(zb):
		return
	var hb := zb.health_bar
	if zb.is_boss:
		# Boss 单血槽制：隐藏头顶血条、皇冠盾牌与悬浮数值，仅留屏幕单轨细血槽
		if hb != null:
			hb.visible = false
		for old_name: String in ["BossCrest", "BossHpLabel", "AffixBadge"]:
			var old_n := zb.get_node_or_null(old_name) as Control
			if old_n != null:
				old_n.visible = false
		return

	var allow_z := PvzOptionsStyleHelper.is_zombie_hp_bar_visible()
	var bar_vis := show_bar and allow_z
	if hb != null:
		var extra_y := -24.0 if (zb.zombie_data != null and zb.zombie_data.zombie_id in ["frontyard_tackle_captain", "frontyard_bucket_breaker", "frost_rime_guard"]) else 0.0
		hb.position = (Vector2(-30.0, -71.0) if PlatformProfile.is_mobile() else ZOMBIE_BAR_POS) + Vector2(0.0, float(zb.get_meta("_duck_render_y", 0.0)) + extra_y)
		hb.size = Vector2(60.0, 8.0) if PlatformProfile.is_mobile() else ZOMBIE_BAR_SIZE
		hb.max_value = maxf(1.0, total_max)
		hb.value = clampf(total_cur, 0.0, hb.max_value)
		hb.visible = bar_vis
		if bar_vis and float(zb.get_meta("_hp_bar_idle_t", 0.0)) < BAR_IDLE_FADE_DELAY:
			hb.modulate.a = 1.0
	var affix := zb.get_node_or_null("AffixBadge") as Control
	if affix != null:
		affix.visible = false


static func style_boss_health_bar(hb: ProgressBar) -> void:
	if hb == null:
		return
	hb.visible = false


class LevelCrest extends Control:
	var level_num: int = 1
	var fill_color: Color = Color(0.32, 0.56, 0.88)
	var has_crown: bool = false
	var is_boss_style: bool = false

	func setup_level(lv: int, col: Color, crown: bool, boss_mode: bool) -> void:
		if level_num == lv and fill_color == col and has_crown == crown and is_boss_style == boss_mode:
			return
		level_num = lv
		fill_color = col
		has_crown = crown
		is_boss_style = boss_mode
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var outline := Color(0.10, 0.07, 0.05, 1.0)
		var top_y := h * (0.28 if has_crown else 0.10)
		var pts := PackedVector2Array([
			Vector2(w * 0.12, top_y),
			Vector2(w * 0.28, h * (0.04 if has_crown else 0.10)),
			Vector2(w * 0.43, h * (0.24 if has_crown else 0.10)),
			Vector2(w * 0.50, h * (0.02 if has_crown else 0.10)),
			Vector2(w * 0.57, h * (0.24 if has_crown else 0.10)),
			Vector2(w * 0.72, h * (0.04 if has_crown else 0.10)),
			Vector2(w * 0.88, top_y),
			Vector2(w * 0.90, h * (0.76 if not is_boss_style else 0.68)),
			Vector2(w * 0.50, h * 0.96),
			Vector2(w * 0.10, h * (0.76 if not is_boss_style else 0.68)),
		])
		draw_colored_polygon(pts, fill_color)
		var closed := pts.duplicate()
		closed.append(pts[0])
		draw_polyline(closed, outline, 2.0 if is_boss_style else 1.6, true)
		var font := ThemeDB.fallback_font
		if font == null:
			return
		var fs := (18 if level_num < 10 else 15) if PlatformProfile.is_mobile() else (12 if is_boss_style else (10 if level_num < 10 else 8))
		var txt := str(level_num)
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var tx := (w - tw) * 0.5
		var ty := h * (0.60 if has_crown else 0.52) + (font.get_ascent(fs) - font.get_descent(fs)) * 0.5
		draw_string_outline(font, Vector2(tx, ty), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, outline)
		draw_string(font, Vector2(tx, ty), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 0.99, 0.92))
