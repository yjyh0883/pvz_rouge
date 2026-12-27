extends RefCounted
class_name UnitLevelPlate

## 皇室战争风格单位等级牌与血条一体挂件（零 Autoload 静态引用）
## - Boss（图 1）：大号金冠盾标 + 粗玫红血条 + 血条正上方粗黑描边实时血量数字
## - 普通植物 / 僵尸（图 2）：满血仅显示精简小号等级牌/词缀标；受伤时右侧展开紧凑细血条（无数字）

const PLANT_CREST_SIZE := Vector2(16.0, 17.0)
const PLANT_CREST_FULL_POS := Vector2(-8.0, -56.0)
const PLANT_CREST_BAR_POS := Vector2(-30.0, -55.0)
const PLANT_BAR_POS := Vector2(-16.0, -49.0)
const PLANT_BAR_SIZE := Vector2(40.0, 6.0)

const ZOMBIE_BAR_POS := Vector2(-16.0, -68.0)
const ZOMBIE_BAR_SIZE := Vector2(40.0, 6.0)
const ZOMBIE_BADGE_SIZE := 16.0
const ZOMBIE_BADGE_FULL_POS := Vector2(-8.0, -73.0)
const ZOMBIE_BADGE_BAR_POS := Vector2(-31.0, -73.0)

const BOSS_BAR_POS := Vector2(-28.0, -82.0)
const BOSS_BAR_SIZE := Vector2(68.0, 10.0)
const BOSS_CREST_SIZE := Vector2(22.0, 22.0)
const BOSS_CREST_POS := Vector2(-49.0, -89.0)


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
		hb.position = PLANT_BAR_POS
		hb.size = PLANT_BAR_SIZE
		hb.max_value = maxf(1.0, float(plant.get("max_effective_health")))
		hb.value = clampf(float(plant.get("current_health")), 0.0, hb.max_value)
		hb.visible = bar_vis
	var crest := ensure_plant_crest(plant as Node2D)
	if crest != null:
		crest.size = PLANT_CREST_SIZE
		crest.position = PLANT_CREST_BAR_POS if bar_vis else PLANT_CREST_FULL_POS
		crest.call("setup_level", tier, StatPipeline.get_star_color(tier), tier >= 4, false)
		crest.visible = show_crest


static func sync_zombie_plate(zb: ZombieBase, show_bar: bool, total_cur: float, total_max: float) -> void:
	if zb == null or not is_instance_valid(zb):
		return
	var inv_s := clampf(1.0 / maxf(0.1, absf(zb.scale.x)), 0.65, 1.0)
	var allow_z := PvzOptionsStyleHelper.is_zombie_hp_bar_visible()
	var hb := zb.health_bar
	if zb.is_boss:
		# Independent humanoid early bosses have tall baked helmets above the default plate.
		var offset:=Vector2(0.0,-43.0) if zb.zombie_data!=null and zb.zombie_data.zombie_id=="frontyard_tackle_captain" else (Vector2(0.0,-44.0) if zb.zombie_data!=null and zb.zombie_data.zombie_id in ZombieEarlyBossVisuals.IDS else Vector2.ZERO)
		if hb != null:
			hb.position = BOSS_BAR_POS+offset
			hb.size = BOSS_BAR_SIZE
			hb.max_value = maxf(1.0, total_max)
			hb.value = clampf(total_cur, 0.0, hb.max_value)
			hb.visible = (not zb._fog_hide_hp_bar) and allow_z
		_sync_boss_widgets(zb, total_cur, inv_s, allow_z, offset)
		var old_affix := zb.get_node_or_null("AffixBadge") as Control
		if old_affix != null:
			old_affix.visible = false
		return

	if hb != null:
		var extra_y := -24.0 if (zb.zombie_data != null and zb.zombie_data.zombie_id in ["frontyard_tackle_captain", "frontyard_bucket_breaker", "frost_rime_guard"]) else 0.0
		hb.position = ZOMBIE_BAR_POS + Vector2(0.0, float(zb.get_meta("_duck_render_y", 0.0)) + extra_y)
		hb.size = ZOMBIE_BAR_SIZE
		hb.max_value = maxf(1.0, total_max)
		hb.value = clampf(total_cur, 0.0, hb.max_value)
		hb.visible = show_bar and allow_z
	var affix := zb.get_node_or_null("AffixBadge") as Control
	if affix != null:
		affix.visible = false


static func _sync_boss_widgets(zb: ZombieBase, total_cur: float, _inv_s: float, allow_hp_bar: bool = true, offset: Vector2 = Vector2.ZERO) -> void:
	var crest := zb.get_node_or_null("BossCrest") as Control
	if crest == null:
		crest = LevelCrest.new()
		crest.name = "BossCrest"
		crest.position = BOSS_CREST_POS
		crest.size = BOSS_CREST_SIZE
		crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
		crest.z_index = 12
		zb.add_child(crest)
	var act_lv := maxi(1, int(zb.get_meta("boss_level", 1)))
	crest.position = BOSS_CREST_POS+offset
	crest.size = BOSS_CREST_SIZE
	crest.call("setup_level", act_lv, Color(0.96, 0.78, 0.22), true, true)
	crest.visible = not zb._fog_hide_hp_bar

	var hp_lbl := zb.get_node_or_null("BossHpLabel") as Label
	if hp_lbl == null:
		hp_lbl = Label.new()
		hp_lbl.name = "BossHpLabel"
		hp_lbl.position = Vector2(BOSS_BAR_POS.x + 1.0, BOSS_BAR_POS.y - 18.0)
		hp_lbl.size = Vector2(BOSS_BAR_SIZE.x + 12.0, 20.0)
		hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		hp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		hp_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hp_lbl.z_index = 12
		hp_lbl.add_theme_font_size_override("font_size", 14)
		hp_lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
		hp_lbl.add_theme_color_override("font_outline_color", Color(0.10, 0.06, 0.05))
		hp_lbl.add_theme_constant_override("outline_size", 4)
		FontStyles.apply_title(hp_lbl)
		zb.add_child(hp_lbl)
	hp_lbl.position = Vector2(BOSS_BAR_POS.x + 1.0, BOSS_BAR_POS.y - 18.0)+offset
	hp_lbl.text = str(maxi(0, int(round(total_cur))))
	hp_lbl.visible = (not zb._fog_hide_hp_bar) and allow_hp_bar


static func style_boss_health_bar(hb: ProgressBar) -> void:
	if hb == null:
		return
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.18, 0.07, 0.11, 0.92)
	bg.border_color = Color(0.08, 0.05, 0.05, 1.0)
	bg.set_border_width_all(2)
	bg.set_corner_radius_all(3)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.95, 0.24, 0.44, 1.0)
	fill.set_corner_radius_all(2)
	hb.add_theme_stylebox_override("background", bg)
	hb.add_theme_stylebox_override("fill", fill)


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
		var fs := 12 if is_boss_style else (10 if level_num < 10 else 8)
		var txt := str(level_num)
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var tx := (w - tw) * 0.5
		var ty := h * (0.60 if has_crown else 0.52) + (font.get_ascent(fs) - font.get_descent(fs)) * 0.5
		draw_string_outline(font, Vector2(tx, ty), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, outline)
		draw_string(font, Vector2(tx, ty), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 0.99, 0.92))
