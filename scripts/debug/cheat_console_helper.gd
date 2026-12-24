extends RefCounted
class_name CheatConsoleHelper

## 保留命令行调试接口供自动化测试与脚本调用（UI 控制台由 DebugPanelUI 承接）


static func execute_command(command: String, gm: GameManager) -> String:
	if not OS.is_debug_build():
		return "仅开发版本可用"
	var args: PackedStringArray = command.strip_edges().split(" ", false)
	if args.is_empty():
		return ""
	var cmd: String = args[0].to_lower()
	if cmd in ["unlock_all", "unlock_normal", "cards", "item", "items"]:
		return CheatLoadoutTools.execute(args, gm)
	match cmd:
		"help":
			return "spawn 僵尸ID [行1-5] [数量1-20]；boss 僵尸ID [行1-5]；list / list_extended；pool status / classic / all（reset 同 all）；unlock_all / unlock_normal；cards free / list / set / add / remove；item list / add / remove / status"
		"list", "list_extended":
			var ids: Array[String] = []
			for id_v in DataRegistry.get_all_zombie_ids():
				var id: String = str(id_v)
				if cmd == "list_extended" and ZombieNaturalPool.is_original(id):
					continue
				var data: ZombieData = DataRegistry.get_zombie(id)
				ids.append(id + " · " + data.zombie_name)
			ids.sort()
			return "\n".join(ids)
		"pool":
			if args.size() == 1 or args[1] == "status":
				return "当前自然刷怪：" + ("原版 + 扩展" if ZombieNaturalPool.expanded() else "仅原版；扩展僵尸只能控制台召唤")
			var mode: String = args[1].to_lower()
			if not mode in ["classic", "all", "reset"]:
				return "用法：pool classic 或 pool all"
			if not ZombieNaturalPool.set_expanded(mode != "classic"):
				return "保存刷怪池设置失败"
			if mode == "classic":
				ZombieNaturalPool.sanitize_run_map(RunData)
				if gm != null and gm.zombie_spawner != null:
					var sp: ZombieSpawner = gm.zombie_spawner
					sp.spawn_queue.assign(ZombieNaturalPool.sanitize_entries(sp.spawn_queue))
				return "已限制为原版，自然刷怪立即过滤；新开局仍保持该设置。已在场的僵尸不强制清除。"
			return "扩展刷怪池已手动恢复；新生成关卡或重新开局生效，已生成的阵容不重新抽签。"
		"spawn", "boss":
			if args.size() < 2:
				return "用法：spawn 僵尸ID [行1-5] [数量1-20]"
			var row_n: int = int(args[2]) if args.size() >= 3 and args[2].is_valid_int() else 3
			var cnt: int = int(args[3]) if args.size() >= 4 and args[3].is_valid_int() else 1
			return _spawn_debug(gm, args[1], row_n, cnt, cmd == "boss")
	return "未知指令，输入 help"


static func _spawn_debug(gm: GameManager, zid: String, row_number: int, count: int, boss: bool = false) -> String:
	if gm == null or gm.zombie_spawner == null:
		return "请先进入植物方战斗关卡"
	if DataRegistry.get_zombie(zid) == null:
		for candidate_v in DataRegistry.get_all_zombie_ids():
			var candidate: String = str(candidate_v)
			if DataRegistry.get_zombie(candidate).zombie_name == zid:
				zid = candidate
				break
	if DataRegistry.get_zombie(zid) == null or not gm.zombie_spawner.zombie_scenes.has(zid):
		return "未找到僵尸：" + zid
	var sp: ZombieSpawner = gm.zombie_spawner
	var row: int = clampi(row_number - 1, 0, GridManager.ROWS - 1)
	var eff_count: int = 1 if boss else clampi(count, 1, 20)
	var duck_pos: Variant = ZombieDuckTube.pool_spawn_position(gm.grid_manager,row,1130.0) if zid in ZombieDuckTube.IDS else null
	if zid in ZombieDuckTube.IDS and duck_pos == null: return "鸭子僵尸只能在泳道中召唤"
	if not sp.row_selector._initialized:
		sp.row_selector.configure_from_grid(gm.grid_manager, GridManager.ROWS)
	sp.total_spawn_count += eff_count
	for i in range(eff_count):
		var x: float = (duck_pos as Vector2).x - float(i)*18.0 if duck_pos != null else 1130.0 + float(i) * 18.0
		var y: float = RoofLayoutHelper.get_entity_ground_y(gm.grid_manager, row, x)
		sp._spawn_from_entry({"id": zid, "row": row, "debug_spawn": true, "boss": boss, "affix": "", "spawn_pos": Vector2(x, y)})
	return "已召唤 %s ×%d（第%d行）" % [zid, eff_count, row + 1]
