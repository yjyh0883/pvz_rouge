extends Control
class_name PvzWaveMeter

const METER_TEX_PATH: = "res://assets/ui/flag_meter.png"
const PARTS_TEX_PATH: = "res://assets/ui/flag_meter_parts.png"
const LABEL_TEX_PATH: = "res://assets/ui/flag_meter_label.png"
const BAR_RIGHT_X: = 144.0
const BAR_LEFT_X: = 10.0

var _spawner: ZombieSpawner = null
var _director: NodeWaveDirector = null
var _wave_label: Label = null
var _bar_holder: Control = null
var _progress_bar: TextureProgressBar = null
var _meter_title_rect: TextureRect = null
var _zombie_head: TextureRect = null
var _flags: Array[Dictionary] = []
var _last_flag_version: int = -1
var _last_meter_version: int = -1
var _display_progress: float = 0.0
var _forced_clear: bool = false
var _skip_wait_btn: Button = null
var _mobile_top_mode: bool = false


func _init() -> void :
	name = "PvzWaveMeter"
	position = Vector2(908.0, 662.0)
	size = Vector2(360.0, 52.0)
	custom_minimum_size = Vector2(360.0, 52.0)
	clip_contents = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void :
	_build_ui()


func _build_ui() -> void :
	if _wave_label != null:
		return
	_wave_label = Label.new()
	_wave_label.position = Vector2(0.0, 4.0)
	_wave_label.size = Vector2(162.0, 30.0)
	_wave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _wave_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_wave_label.mouse_filter = Control.MOUSE_FILTER_IGNORE; FontStyles.apply_title(_wave_label)
	var wsb: = VisualAssets.make_wood_panel_style(Color(0.14, 0.09, 0.05, 0.90), Color(0.62, 0.44, 0.18, 0.92)); wsb.content_margin_left = 8; wsb.content_margin_right = 8
	_wave_label.add_theme_stylebox_override("normal", wsb)
	_wave_label.add_theme_font_size_override("font_size", 17)
	_wave_label.add_theme_color_override("font_color", Color(1.0, 0.93, 0.56))
	_wave_label.add_theme_color_override("font_outline_color", Color(0.14, 0.08, 0.03, 0.98))
	_wave_label.add_theme_constant_override("outline_size", 4)
	_wave_label.text = "第 1 / 7 波"
	_wave_label.visible = false
	add_child(_wave_label)

	_bar_holder = Control.new()
	_bar_holder.position = Vector2(170.0, 8.0)
	_bar_holder.size = Vector2(158.0, 27.0)
	_bar_holder.scale = Vector2(1.16, 1.16)
	_bar_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bar_holder)

	var meter_tex: = VisualAssets.get_texture(METER_TEX_PATH)
	_progress_bar = TextureProgressBar.new()
	_progress_bar.position = Vector2.ZERO
	_progress_bar.size = Vector2(158.0, 27.0)
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = 100.0
	_progress_bar.step = 0.1
	_progress_bar.value = 0.0
	_progress_bar.fill_mode = TextureProgressBar.FILL_RIGHT_TO_LEFT
	_progress_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if meter_tex:
		_progress_bar.texture_under = _make_atlas(meter_tex, Rect2(0, 0, 158, 27))
		_progress_bar.texture_progress = _make_atlas(meter_tex, Rect2(0, 27, 158, 27))
	_bar_holder.add_child(_progress_bar)

	var label_tex: = VisualAssets.get_texture(LABEL_TEX_PATH)
	_meter_title_rect = TextureRect.new()
	_meter_title_rect.name = "LevelProgressLabel"
	_meter_title_rect.texture = label_tex
	_meter_title_rect.position = Vector2(33.0, 22.0)
	_meter_title_rect.size = Vector2(92.0, 15.0)
	_meter_title_rect.modulate = Color(1.30, 1.28, 1.18, 1.0)
	_meter_title_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_holder.add_child(_meter_title_rect)

	var parts_tex: = VisualAssets.get_texture(PARTS_TEX_PATH)
	_zombie_head = TextureRect.new()
	_zombie_head.size = Vector2(25.0, 25.0)
	_zombie_head.position = Vector2(BAR_RIGHT_X - 12.5, 1.0)
	_zombie_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if parts_tex:
		_zombie_head.texture = _make_atlas(parts_tex, Rect2(0, 0, 25, 25))
	_bar_holder.add_child(_zombie_head); PvzWaveCountHelper.ensure_badge(_bar_holder)

	_skip_wait_btn = Button.new()
	_skip_wait_btn.name = "SkipWaitButton"
	_skip_wait_btn.position = Vector2(168.0, -40.0)
	_skip_wait_btn.size = Vector2(188.0, 36.0)
	_skip_wait_btn.visible = false
	_skip_wait_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_skip_wait_btn.add_theme_font_size_override("font_size", FontStyles.sz(16, 20, 24))
	VisualAssets.apply_cta_button_style(_skip_wait_btn)
	VisualAssets.add_hover_pop(_skip_wait_btn, 1.04)
	_skip_wait_btn.pressed.connect(_on_skip_wait_pressed)
	add_child(_skip_wait_btn)


func _make_atlas(tex: Texture2D, region: Rect2) -> AtlasTexture:
	var at: = AtlasTexture.new(); at.atlas = tex; at.region = region; return at


func bind_spawner(spawner: ZombieSpawner, director: NodeWaveDirector = null) -> void :
	_spawner = spawner; _director = director
	_last_flag_version = -1; _last_meter_version = -1; _forced_clear = false
	_sync_from_spawner(true)


func set_wave_info(wave_num: int, max_waves: int) -> void :
	_forced_clear = false
	if _wave_label:
		_wave_label.text = "第 %d / %d 波" % [wave_num, maxi(1, max_waves)]; PvzWaveCountHelper.set_count(_bar_holder, wave_num, max_waves, false)


func mark_wave_cleared(wave_num: int, max_waves: int = 1) -> void :
	_forced_clear = true
	_display_progress = 1.0
	if _skip_wait_btn:
		_skip_wait_btn.visible = false
	if _wave_label:
		_wave_label.text = "第 %d / %d 波 击退!" % [wave_num, maxi(1, max_waves)]; PvzWaveCountHelper.set_count(_bar_holder, wave_num, max_waves, true)
	_apply_visual_progress(1.0)


func set_mobile_top_mode(enabled: bool) -> void :
	_mobile_top_mode = enabled
	if _wave_label != null:
		_wave_label.size = Vector2(184.0, 34.0) if enabled else Vector2(162.0, 30.0)
		_wave_label.add_theme_font_size_override("font_size", FontStyles.sz(18, 23, 26) if enabled else 17)
	if _meter_title_rect != null:
		_meter_title_rect.visible = not enabled
	if _skip_wait_btn != null:
		_skip_wait_btn.position = Vector2(0.0, 6.0) if enabled else Vector2(168.0, -40.0)
		_skip_wait_btn.size = Vector2(182.0, 38.0) if enabled else Vector2(188.0, 36.0)
		_skip_wait_btn.add_theme_font_size_override("font_size", FontStyles.sz(16, 20, 22))
	if _bar_holder != null:
		_bar_holder.position = Vector2(190.0, 12.0) if enabled else Vector2(170.0, 8.0)
		_bar_holder.scale = Vector2(1.12, 1.12) if enabled else Vector2(1.16, 1.16)
		PvzWaveCountHelper.apply_layout(_bar_holder, enabled)


func get_progress_ratio() -> float:
	return _display_progress


func get_flag_count() -> int:
	return _flags.size()


func _use_director_mode() -> bool:
	return _director != null and is_instance_valid(_director) and not _director.batches.is_empty() and _director.total_waves > 1


func _process(delta: float) -> void :
	if _spawner == null or not is_instance_valid(_spawner):
		return
	var dir_ver: = _director.meter_version if _use_director_mode() else -1
	if _use_director_mode():
		if dir_ver != _last_meter_version:
			_sync_from_spawner(true)
	elif _spawner.flag_version != _last_flag_version:
		_sync_from_spawner(true)
	var target: = 1.0 if _forced_clear else (_director.get_level_progress(_spawner) if _use_director_mode() else _spawner.get_wave_progress())
	_display_progress = lerpf(_display_progress, target, clampf(delta * 7.5, 0.0, 1.0))
	if absf(_display_progress - target) < 0.002:
		_display_progress = target
	_apply_visual_progress(_display_progress)
	_sync_skip_button()


func _get_wait_state() -> Dictionary:
	if _forced_clear or _spawner == null or not is_instance_valid(_spawner):
		return {"active": false, "kind": "", "remaining": 0.0}
	if _director != null and is_instance_valid(_director):
		return _director.get_wait_state(_spawner)
	if _spawner.wave_active and _spawner.is_spawning and _spawner.is_waiting_for_wave and _spawner.wave_delay_timer > 0.05:
		return {"active": true, "kind": "prepare", "remaining": _spawner.wave_delay_timer}
	return {"active": false, "kind": "", "remaining": 0.0}


func _sync_skip_button() -> void :
	if _skip_wait_btn == null: return
	var st: = _get_wait_state()
	var active: = bool(st.get("active", false))
	_skip_wait_btn.visible = active
	if not active: return
	var kind: = str(st.get("kind", "prepare"))
	var rem: = ceilf(float(st.get("remaining", 0.0)))
	_skip_wait_btn.disabled = (kind == "boss_lock")
	if kind == "early_call": _skip_wait_btn.text = "呼波 +%d☀" % int(st.get("reward_sun", 15))
	elif kind == "surge_call": _skip_wait_btn.text = "乘胜追击 +%dG/+%d☀" % [int(st.get("reward_gold", 20)), int(st.get("reward_sun", 30))]
	elif kind == "boss_call" or kind == "boss_lock": _skip_wait_btn.text = ("迎战首领 (%.0fs)" if kind == "boss_call" else "首领将至 (%.0fs)") % rem
	else: _skip_wait_btn.text = ("立即开战 (%.0fs)" if kind == "prepare" else "跳过休整 (%.0fs)") % rem
	if _mobile_top_mode:
		var bw := maxf(182.0, _skip_wait_btn.get_combined_minimum_size().x + 18.0)
		_skip_wait_btn.size = Vector2(bw, 38.0); _skip_wait_btn.position = Vector2(184.0 - bw, 6.0)


func _on_skip_wait_pressed() -> void :
	if _spawner == null or not is_instance_valid(_spawner):
		return
	var gm: = _spawner.get_parent()
	if gm != null and gm.get("game_state") != null and int(gm.get("game_state")) != GameManager.GameState.PLAYING:
		return
	var skipped: = false
	if _director != null and is_instance_valid(_director):
		skipped = _director.skip_wait(_spawner, str(_get_wait_state().get("kind", "")) == "surge_call")
	elif _spawner.wave_active and _spawner.is_spawning and _spawner.is_waiting_for_wave and _spawner.wave_delay_timer > 0.0:
		BattleMetricsService.record_wait_skipped(_spawner.wave_delay_timer)
		_spawner.wave_delay_timer = 0.0
		skipped = true
	if skipped:
		Sfx.play("ui_click", 0.04)
		if _skip_wait_btn:
			_skip_wait_btn.visible = false


func _sync_from_spawner(immediate: bool = false) -> void :
	if _spawner == null or not is_instance_valid(_spawner):
		return
	_last_flag_version = _spawner.flag_version
	if _use_director_mode():
		_last_meter_version = _director.meter_version
		var wave_cnt: = maxi(1, _director.total_waves)
		var ratios: Array[float] = []
		for i in range(wave_cnt):
			ratios.append(clampf(float(i + 1) / float(wave_cnt), 0.08, 0.95))
		_rebuild_flags(ratios)
	else:
		_last_meter_version = -1
		_rebuild_flags(_spawner.get_flag_ratios())
	var target: = 1.0 if _forced_clear else (_director.get_level_progress(_spawner) if _use_director_mode() else _spawner.get_wave_progress())
	if immediate:
		_display_progress = target
	_apply_visual_progress(_display_progress)


func _rebuild_flags(ratios: Array[float]) -> void :
	for f in _flags:
		var pole: Node = f.get("pole") as Node
		var flag: Node = f.get("flag") as Node
		if pole and is_instance_valid(pole): pole.queue_free()
		if flag and is_instance_valid(flag): flag.queue_free()
	_flags.clear()
	if _bar_holder == null:
		return
	var parts_tex: = VisualAssets.get_texture(PARTS_TEX_PATH)
	for r in ratios:
		var cr: = clampf(r, 0.05, 0.98)
		var fx: = lerpf(BAR_RIGHT_X, BAR_LEFT_X, cr)
		var pole: = TextureRect.new()
		pole.size = Vector2(25.0, 25.0)
		pole.position = Vector2(fx - 12.0, -9.0)
		pole.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if parts_tex: pole.texture = _make_atlas(parts_tex, Rect2(25, 0, 25, 25))
		_bar_holder.add_child(pole)

		var flag: = TextureRect.new()
		flag.size = Vector2(25.0, 25.0)
		var base_y: = -6.0
		flag.position = Vector2(fx - 12.0, base_y)
		flag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if parts_tex: flag.texture = _make_atlas(parts_tex, Rect2(50, 0, 25, 25))
		_bar_holder.add_child(flag)
		_flags.append({"ratio": cr, "pole": pole, "flag": flag, "base_y": base_y, "raised": false})
	if _zombie_head and is_instance_valid(_zombie_head):
		_bar_holder.move_child(_zombie_head, _bar_holder.get_child_count() - 1)
	BossHpBarStyle.decorate_boss_meter_flag(_bar_holder, _flags, _director, _spawner)


func _apply_visual_progress(prog: float) -> void :
	var p: = clampf(prog, 0.0, 1.0)
	if _progress_bar:
		_progress_bar.value = p * 100.0
	if _zombie_head:
		_zombie_head.position = Vector2(lerpf(BAR_RIGHT_X, BAR_LEFT_X, p) - 12.5, 1.0)
	for f in _flags:
		var r: = float(f["ratio"])
		var reached: = p >= r - 0.01
		if reached != bool(f["raised"]):
			f["raised"] = reached
			var flag: TextureRect = f["flag"] as TextureRect
			if flag and is_instance_valid(flag):
				flag.position.y = float(f["base_y"]) - (6.0 if reached else 0.0)
