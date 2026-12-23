extends Node
# 注意：本脚本已注册为 Autoload（全局名 CheatPanel），不能再声明 class_name CheatPanel

## 全局调试控制台单例（F9 面板 | F1 +1000☀ | F2 秒杀 | F3 暂停出怪 | F4 跳小波 | F5 暂停进度 | F6 重载）

var ui: DebugPanelUI = null
var brush_mode: String = ""
var brush_id: String = ""
var brush_star: int = 1
var brush_ignore_rules: bool = true
var brush_count: int = 1
var brush_affix: String = ""
var brush_boss: bool = false
var no_cooldown: bool = false
var pause_spawning: bool = false
var freeze_spawner: bool:
	get:
		return pause_spawning
	set(v):
		set_pause_spawning(v)
var pause_progress: bool = false
var freeze_zombies: bool = false
var god_mode: bool = false
var infinite_sun: bool = false
var auto_collect_sun: bool = false
var debug_time_scale: float = 1.0
var _cd_tick: float = 0.0
var _sun_tick: float = 0.0
var _status_tick: float = 0.0
var _was_freezing_zombies: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if is_panel_enabled() and DisplayServer.get_name() != "headless":
		call_deferred("_ensure_ui")


func is_panel_enabled() -> bool:
	return bool(ProjectSettings.get_setting("application/config/enable_debug_panel", true)) or OS.is_debug_build()


func _ensure_ui() -> void:
	if ui != null and is_instance_valid(ui):
		return
	ui = DebugPanelUI.new()
	ui.name = "DebugPanelUI"
	ui.setup(self)
	add_child(ui)


func open_panel() -> void:
	if not is_panel_enabled():
		return
	if DisplayServer.get_name() != "headless":
		_ensure_ui()
	if ui != null:
		ui.set_panel_open(true)
		ui.sync_quick_toggles()
		ui.refresh_status()


func toggle_panel() -> void:
	if not is_panel_enabled():
		return
	if DisplayServer.get_name() != "headless":
		_ensure_ui()
	if ui != null:
		var next_open := not ui.is_panel_open()
		ui.set_panel_open(next_open)
		if next_open:
			ui.sync_quick_toggles()
			ui.refresh_status()


func set_pause_spawning(enabled: bool) -> void:
	pause_spawning = enabled; _sync_flags_to_game(_get_game_manager()); _notify_ui_sync()

func set_pause_progress(enabled: bool) -> void:
	pause_progress = enabled; _sync_flags_to_game(_get_game_manager()); _notify_ui_sync()

func set_freeze_zombies(enabled: bool) -> void:
	freeze_zombies = enabled; _apply_zombie_freeze(); _notify_ui_sync()

func set_god_mode(enabled: bool) -> void:
	god_mode = enabled
	var gm := _get_game_manager()
	if gm != null: gm.set_meta("debug_god_mode", god_mode)
	_notify_ui_sync()

func set_infinite_sun(enabled: bool) -> void:
	infinite_sun = enabled; _notify_ui_sync()

func set_auto_collect_sun(enabled: bool) -> void:
	auto_collect_sun = enabled; _notify_ui_sync()

func set_debug_time_scale(mult: float) -> void:
	debug_time_scale = clampf(mult, 0.25, 4.0)
	if is_equal_approx(debug_time_scale, 1.0): FactorComposer.clear_time_scale_factor("debug_speed")
	else: FactorComposer.set_time_scale_factor("debug_speed", debug_time_scale)
	_notify_ui_sync()

func is_sandbox_mode() -> bool:
	return pause_spawning and pause_progress and god_mode

func toggle_sandbox_mode(on: bool) -> void:
	pause_spawning = on; pause_progress = on; god_mode = on
	_sync_flags_to_game(_get_game_manager()); _notify_ui_sync()

func get_active_toggle_count() -> int:
	var n := 0
	for flag in [pause_spawning, pause_progress, freeze_zombies, god_mode, infinite_sun, no_cooldown, auto_collect_sun]:
		if bool(flag): n += 1
	return n

func reset_debug_flags() -> void:
	no_cooldown = false; pause_spawning = false; pause_progress = false
	freeze_zombies = false; god_mode = false; infinite_sun = false; auto_collect_sun = false
	set_debug_time_scale(1.0); _sync_flags_to_game(_get_game_manager()); _apply_zombie_freeze(); _notify_ui_sync()

func _notify_ui_sync() -> void:
	if ui != null and is_instance_valid(ui):
		ui.sync_quick_toggles(); ui.refresh_status()

func _sync_flags_to_game(gm: GameManager) -> void:
	if gm == null: return
	gm.set_meta("debug_god_mode", god_mode)
	if gm.zombie_spawner != null:
		gm.zombie_spawner.debug_pause_spawning = pause_spawning
		gm.zombie_spawner.debug_pause_progress = pause_progress
	if gm.wave_director != null:
		gm.wave_director.debug_pause_spawning = pause_spawning
		gm.wave_director.debug_pause_progress = pause_progress

func _apply_zombie_freeze() -> void:
	if get_tree() == null: return
	var mult := 0.0 if freeze_zombies else 1.0
	for z_v in get_tree().get_nodes_in_group("zombies"):
		if z_v is ZombieBase and is_instance_valid(z_v):
			(z_v as ZombieBase).set_speed_factor("debug_freeze", mult)
	_was_freezing_zombies = freeze_zombies

func get_live_status_text() -> String:
	return DebugPanelQuickTab.format_live_status(self)


func set_brush(mode: String, item_id: String, star: int = 1, ignore_rules: bool = true, count: int = 1, affix: String = "", is_boss: bool = false) -> void:
	brush_mode = mode
	brush_id = item_id
	brush_star = clampi(star, 1, 4)
	brush_ignore_rules = ignore_rules
	brush_count = maxi(1, count)
	brush_affix = affix
	brush_boss = is_boss
	if ui == null:
		return
	if mode == "plant":
		var pd := DataRegistry.get_plant(item_id)
		var nm := pd.plant_name if pd != null else item_id
		ui.update_brush_banner("🌱 种植笔刷：%s (%d阶) — 左键连点放置 · 右键/ESC取消" % [nm, brush_star])
		ui.set_collapsed(true)
	elif mode == "eraser":
		ui.update_brush_banner("🧹 橡皮擦笔刷 — 左键清空该格植物 · 右键/ESC取消")
		ui.set_collapsed(true)
	elif mode == "zombie":
		var zd := DataRegistry.get_zombie(item_id)
		var nm := zd.zombie_name if zd != null else item_id
		var tag := (" [Boss]" if is_boss else "") + ((" [" + affix + "]") if affix != "" else "")
		ui.update_brush_banner("🧟 僵尸笔刷：%s ×%d%s — 左键连点放置 · 右键/ESC取消" % [nm, brush_count, tag])
		ui.set_collapsed(true)
	else:
		ui.update_brush_banner("")


func clear_brush() -> void:
	set_brush("", "")


func _process(delta: float) -> void:
	var gm := _get_game_manager()
	if gm != null:
		_sync_flags_to_game(gm)
		if infinite_sun and gm.current_sun < 5000:
			var diff := 5000 - gm.current_sun
			gm.current_sun = mini(gm.max_sun, 5000)
			EventBus.sun_changed.emit(gm.current_sun, diff)
		if auto_collect_sun:
			_sun_tick += delta
			if _sun_tick >= 0.22:
				_sun_tick = 0.0
				for ch in gm.get_children():
					if ch is Sun and is_instance_valid(ch):
						(ch as Sun).collect()
		if freeze_zombies or _was_freezing_zombies:
			_apply_zombie_freeze()
		if no_cooldown and gm.hud != null:
			_cd_tick += delta
			if _cd_tick >= 0.15:
				_cd_tick = 0.0
				var cards: Variant = gm.hud.get("plant_cards")
				if cards is Array:
					for c_v in (cards as Array):
						var c := c_v as Node
						if c != null and is_instance_valid(c) and bool(c.get("is_on_cooldown")):
							c.set("cooldown_remaining", 0.0)
	if ui != null and is_instance_valid(ui) and ui.is_panel_open():
		_status_tick += delta
		if _status_tick >= 0.25:
			_status_tick = 0.0
			ui.refresh_status()


func _input(event: InputEvent) -> void:
	if not is_panel_enabled():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kc: int = (event as InputEventKey).keycode
		match kc:
			KEY_F9:
				toggle_panel(); get_viewport().set_input_as_handled(); return
			KEY_ESCAPE:
				if brush_mode != "":
					clear_brush(); get_viewport().set_input_as_handled(); return
			KEY_F1:
				DebugActions.add_sun(get_tree(), 1000); get_viewport().set_input_as_handled(); return
			KEY_F2:
				kill_all_zombies(); get_viewport().set_input_as_handled(); return
			KEY_F3:
				set_pause_spawning(not pause_spawning); get_viewport().set_input_as_handled(); return
			KEY_F4:
				skip_sub_wave(); get_viewport().set_input_as_handled(); return
			KEY_F5:
				set_pause_progress(not pause_progress); get_viewport().set_input_as_handled(); return
			KEY_F6:
				_reload_scene(); get_viewport().set_input_as_handled(); return
	if brush_mode == "":
		return
	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			clear_brush(); get_viewport().set_input_as_handled(); return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if ui != null and ui.is_point_over_ui(mb.position):
				return
			var gm := _get_game_manager()
			if gm == null or gm.grid_manager == null:
				return
			var lawn_rect := Rect2(GridManager.GRID_START_X, GridManager.GRID_START_Y, GridManager.COLS * GridManager.CELL_SIZE.x, GridManager.ROWS * GridManager.CELL_SIZE.y)
			if not lawn_rect.has_point(mb.position):
				return
			var gp := gm.grid_manager.world_to_grid(mb.position)
			if brush_mode == "plant":
				DebugActions.place_plant_at(gm, gp, brush_id, brush_star, brush_ignore_rules)
			elif brush_mode == "eraser":
				DebugActions.clear_cell_plants(gm, gp)
			elif brush_mode == "zombie":
				DebugActions.spawn_zombie_at(gm, mb.position, gp.y, brush_id, brush_count, brush_affix, brush_boss)
			get_viewport().set_input_as_handled()


func _get_game_manager() -> GameManager:
	return DebugActions.get_game_manager(get_tree())


func _toggle_console() -> void:
	toggle_panel()


func execute_command(command: String) -> String:
	return CheatConsoleHelper.execute_command(command, _get_game_manager())


func kill_all_zombies() -> void:
	var n := DebugActions.kill_all_zombies(get_tree())
	print("[Cheat] 秒杀僵尸 %d 只" % n)


func skip_sub_wave() -> void:
	DebugActions.skip_sub_wave(get_tree())
	print("[Cheat] 跳过当前小波")


func instant_win() -> void:
	DebugActions.instant_win(get_tree())
	print("[Cheat] 一键直接过关")


func _reload_scene() -> void:
	FactorComposer.clear_all_time_scale_factors()
	FactorComposer.clear_all_pause_factors(get_tree())
	debug_time_scale = 1.0
	if get_tree().current_scene != null:
		get_tree().reload_current_scene()