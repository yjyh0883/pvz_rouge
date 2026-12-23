extends Node
# 注意：本脚本已注册为 Autoload（全局名 CheatPanel），不能再声明 class_name CheatPanel，
# 否则 Godot 会报 "Class hides an autoload singleton" 并导致单例创建失败。

## =============================================================================
## 调试面板 (CheatPanel) - 自动加载单例
## 仅开发调试用，导出时应排除此文件。
##
## 快捷键：
##   F1 - 加 100 阳光
##   F2 - 秒杀场上所有僵尸
##   F4 - 跳到下一波（立即清空当前波）
##   F6 - 重载当前场景
## =============================================================================

var _console_layer: CanvasLayer
var _console_log: RichTextLabel
var _console_input: LineEdit


func _input(event: InputEvent) -> void:
	if not OS.is_debug_build():
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F8:
		_toggle_console()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not OS.is_debug_build():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_F1:
				_add_sun(100)
			KEY_F2:
				_kill_all_zombies()
			KEY_F4:
				_skip_wave()
			KEY_F6:
				_reload_scene()


func _get_game_manager() -> GameManager:
	return get_tree().get_first_node_in_group("game_manager") as GameManager


## F1: 加阳光
func _add_sun(amount: int) -> void:
	var gm := _get_game_manager()
	if gm:
		gm.current_sun = min(gm.current_sun + amount, gm.max_sun)
		EventBus.sun_changed.emit(gm.current_sun, amount)
		print("[Cheat] F1 加阳光 +%d → %d" % [amount, gm.current_sun])


## F2: 秒杀所有僵尸
func _kill_all_zombies() -> void:
	var count := 0
	for zombie in get_tree().get_nodes_in_group("zombies"):
		if zombie and is_instance_valid(zombie) and zombie.has_method("die"):
			zombie.die()
			count += 1
	print("[Cheat] F2 秒杀僵尸 %d 只" % count)


## F4: 跳波（强制触发 all_zombies_defeated）
func _skip_wave() -> void:
	# 先清场，再触发事件
	_kill_all_zombies()
	EventBus.all_zombies_defeated.emit()
	print("[Cheat] F4 跳波")


## F6: 重载场景
func _reload_scene() -> void:
	var current := get_tree().current_scene
	if current:
		get_tree().reload_current_scene()
		print("[Cheat] F6 重载场景")


## F8: development console. This is deliberately unavailable in release builds.
func _toggle_console() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if _console_layer != null and is_instance_valid(_console_layer):
		_console_layer.visible = not _console_layer.visible
		if _console_layer.visible: _console_input.grab_focus()
		else: _console_input.release_focus()
		return
	_console_layer = CanvasLayer.new()
	_console_layer.layer = 110
	add_child(_console_layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(24.0, 90.0)
	panel.custom_minimum_size = Vector2(620.0, 360.0)
	_console_layer.add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	var title := Label.new()
	title.text = "F8 开发控制台 | 原版自然刷怪 / 扩展僵尸调试"
	box.add_child(title)
	_console_log = RichTextLabel.new()
	_console_log.custom_minimum_size = Vector2(600.0, 270.0)
	_console_log.scroll_following = true
	box.add_child(_console_log)
	_console_input = LineEdit.new()
	_console_input.placeholder_text = "spawn canal_diver 3 1 / pool all / list"
	_console_input.text_submitted.connect(_on_console_submit)
	box.add_child(_console_input)
	_console_log.add_text(execute_command("help") + "\n" + execute_command("pool status") + "\n")
	_console_input.grab_focus()


func _on_console_submit(command: String) -> void:
	_console_log.add_text("> " + command.strip_edges() + "\n" + execute_command(command) + "\n")
	_console_input.clear()


func execute_command(command: String) -> String:
	if not OS.is_debug_build():
		return "仅开发版本可用"
	var args := command.strip_edges().split(" ", false)
	if args.is_empty():
		return ""
	if args[0].to_lower() in ["unlock_all", "unlock_normal", "cards", "item", "items"]:
		return CheatLoadoutTools.execute(args, _get_game_manager())
	match args[0].to_lower():
		"help":
			return "spawn 僵尸ID [行1-5] [数量1-20]；boss 僵尸ID [行1-5]；list / list_extended；pool status / classic / all（reset 同 all）；unlock_all / unlock_normal；cards free / list / set / add / remove；item list / add / remove / status"
		"list", "list_extended":
			var ids: Array[String] = []
			for id in DataRegistry.get_all_zombie_ids():
				if args[0] == "list_extended" and ZombieNaturalPool.is_original(id): continue
				var data := DataRegistry.get_zombie(id)
				ids.append(id + " · " + data.zombie_name)
			ids.sort()
			return "\n".join(ids)
		"pool":
			if args.size() == 1 or args[1] == "status":
				return "当前自然刷怪：" + ("原版 + 扩展" if ZombieNaturalPool.expanded() else "仅原版；扩展僵尸只能控制台召唤")
			var mode := args[1].to_lower()
			if not mode in ["classic", "all", "reset"]:
				return "用法：pool classic 或 pool all"
			if not ZombieNaturalPool.set_expanded(mode != "classic"):
				return "保存刷怪池设置失败"
			if mode == "classic":
				ZombieNaturalPool.sanitize_run_map(RunData)
				var gm := _get_game_manager()
				if gm != null and gm.zombie_spawner != null:
					var sp := gm.zombie_spawner
					sp.spawn_queue.assign(ZombieNaturalPool.sanitize_entries(sp.spawn_queue))
				return "已限制为原版，自然刷怪立即过滤；新开局仍保持该设置。已在场的僵尸不强制清除。"
			return "扩展刷怪池已手动恢复；新生成关卡或重新开局生效，已生成的阵容不重新抽签。"
		"spawn", "boss":
			if args.size() < 2:
				return "用法：spawn 僵尸ID [行1-5] [数量1-20]"
			return _spawn_debug(args[1], int(args[2]) if args.size() >= 3 and args[2].is_valid_int() else 3, int(args[3]) if args.size() >= 4 and args[3].is_valid_int() else 1, args[0] == "boss")
	return "未知指令，输入 help"


func _spawn_debug(zid: String, row_number: int, count: int, boss: bool = false) -> String:
	var gm := _get_game_manager()
	if gm == null or gm.zombie_spawner == null:
		return "请先进入植物方战斗关卡"
	var dr := DataRegistry
	if dr.get_zombie(zid) == null:
		for candidate in dr.get_all_zombie_ids():
			if dr.get_zombie(candidate).zombie_name == zid:
				zid = candidate; break
	if dr.get_zombie(zid) == null or not gm.zombie_spawner.zombie_scenes.has(zid):
		return "未找到僵尸：" + zid
	var sp: ZombieSpawner = gm.zombie_spawner
	var row := clampi(row_number - 1, 0, GridManager.ROWS - 1)
	count = 1 if boss else clampi(count, 1, 20)
	if not sp.row_selector._initialized:
		sp.row_selector.configure_from_grid(gm.grid_manager, GridManager.ROWS)
	# Direct debug calls remain outside the natural queue whitelist; preserve the chosen row and ID.
	sp.total_spawn_count += count
	for i in range(count):
		var x := 1130.0 + float(i) * 18.0
		var y := gm.grid_manager.grid_to_world(row, 0).y
		sp._spawn_from_entry({"id": zid, "row": row, "debug_spawn": true, "boss": boss, "affix": "", "spawn_pos": Vector2(x, y)})
	return "已召唤 %s ×%d（第%d行）" % [zid, count, row + 1]
