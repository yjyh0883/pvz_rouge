extends CanvasLayer
class_name BossHpBar

## 战斗中底部居中专属首领血条（头像 / 首领名 / 阶段 P1-P3 徽章 / 阶段刻度线）

var boss: ZombieBase = null
var config: BossSkillConfig = null
var _panel: Panel = null
var _portrait: TextureRect = null
var _name_lbl: Label = null
var _phase_lbl: Label = null
var _hp_bar: ProgressBar = null
var _hp_lbl: Label = null
var _last_phase: int = -1
var _max_total_hp: float = 1.0


static func attach_to_boss(ctrl: Node, zb: ZombieBase, cfg: BossSkillConfig) -> BossHpBar:
	if ctrl == null or zb == null or not is_instance_valid(zb):
		return null
	var existing := ctrl.get_node_or_null("BossHpBar") as BossHpBar
	if existing != null:
		existing.setup(zb, cfg)
		return existing
	var bar := BossHpBar.new()
	bar.name = "BossHpBar"
	bar.setup(zb, cfg)
	ctrl.add_child(bar)
	return bar


func setup(p_boss: ZombieBase, p_cfg: BossSkillConfig) -> void:
	boss = p_boss
	config = p_cfg
	layer = 28
	if _panel == null:
		_build_ui()
	_refresh_static()
	_refresh_hp(1)


func _ready() -> void:
	if _panel == null:
		_build_ui()
	_refresh_static()


func _build_ui() -> void:
	var accent := config.accent_color if config != null else Color(1.0, 0.84, 0.24, 1.0)
	_panel = Panel.new()
	_panel.position = Vector2(348.0, 656.0)
	_panel.size = Vector2(528.0, 56.0)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.14, 0.08, 0.08, 0.92), accent))
	add_child(_panel)

	_portrait = TextureRect.new()
	_portrait.position = Vector2(8.0, 4.0)
	_portrait.size = Vector2(48.0, 48.0)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_portrait)

	_name_lbl = Label.new()
	_name_lbl.position = Vector2(64.0, 4.0)
	_name_lbl.size = Vector2(280.0, 22.0)
	_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	FontStyles.apply_title(_name_lbl, 15)
	_name_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.72))
	_panel.add_child(_name_lbl)

	_phase_lbl = Label.new()
	_phase_lbl.position = Vector2(452.0, 5.0)
	_phase_lbl.size = Vector2(64.0, 20.0)
	_phase_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_phase_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	FontStyles.apply_title(_phase_lbl, 13)
	_panel.add_child(_phase_lbl)

	_hp_bar = ProgressBar.new()
	_hp_bar.position = Vector2(64.0, 29.0)
	_hp_bar.size = Vector2(450.0, 18.0)
	_hp_bar.show_percentage = false
	_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var styles := VisualAssets.make_health_bar_styles(accent)
	_hp_bar.add_theme_stylebox_override("background", styles["background"])
	_hp_bar.add_theme_stylebox_override("fill", styles["fill"])
	_panel.add_child(_hp_bar)

	var p2_r := config.phase2_hp_ratio if config != null else 0.65
	var p3_r := config.phase3_hp_ratio if config != null else 0.30
	for r_val: float in [p3_r, p2_r]:
		var tick := ColorRect.new()
		tick.position = Vector2(_hp_bar.size.x * clampf(r_val, 0.05, 0.95), 0.0)
		tick.size = Vector2(2.0, _hp_bar.size.y)
		tick.color = Color(0.08, 0.04, 0.04, 0.92)
		tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hp_bar.add_child(tick)

	_hp_lbl = Label.new()
	_hp_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	FontStyles.apply_body(_hp_lbl, 11)
	_hp_lbl.add_theme_color_override("font_color", Color.WHITE)
	_hp_lbl.add_theme_constant_override("outline_size", 2)
	_hp_bar.add_child(_hp_lbl)


func _refresh_static() -> void:
	if _panel == null:
		return
	var zid := boss.zombie_data.zombie_id if (boss != null and boss.zombie_data != null) else ""
	var title := config.boss_title if (config != null and config.boss_title != "") else (boss.zombie_data.zombie_name if (boss != null and boss.zombie_data != null) else "阶段首领")
	_name_lbl.text = title
	var p_path := config.boss_portrait_path if (config != null and config.boss_portrait_path != "") else ""
	var tex: Texture2D = VisualAssets.get_texture(p_path) if p_path != "" else null
	if tex == null:
		tex = VisualAssets.get_boss_portrait(zid)
	_portrait.texture = tex


func sync_state(cur_phase: int, max_total: float) -> void:
	_max_total_hp = maxf(1.0, max_total)
	_refresh_hp(cur_phase)


func _refresh_hp(cur_phase: int) -> void:
	if _panel == null or boss == null or not is_instance_valid(boss) or not boss.is_active:
		if _panel != null:
			_panel.visible = false
		return
	_panel.visible = true
	var cur := maxf(0.0, boss.current_health + boss.current_armor_health)
	_max_total_hp = maxf(_max_total_hp, cur)
	_hp_bar.max_value = _max_total_hp
	_hp_bar.value = cur
	_hp_lbl.text = "%d / %d" % [int(round(cur)), int(round(_max_total_hp))]
	if cur_phase != _last_phase:
		_last_phase = cur_phase
		var p_col := Color(1.0, 0.30, 0.24) if cur_phase >= 3 else (Color(1.0, 0.66, 0.24) if cur_phase == 2 else Color(1.0, 0.90, 0.42))
		_phase_lbl.text = "P%d" % cur_phase
		_phase_lbl.add_theme_color_override("font_color", p_col)
