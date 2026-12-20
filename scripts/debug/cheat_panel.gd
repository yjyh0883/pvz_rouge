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
