extends RefCounted
class_name SecretSeedBowling

## 彩蛋⑥：坚果滚木保龄球（BOWLING，零 Autoload 静态引用）
## 坚果系降费35%/冷却-40%、左3列种下直接滚球、3格滚球储备栏(开战2球/15s补1球)、
## 怪量+40%血-20%、普通坚果每次连撞+15%(强化+25%)、最高档连击单次赏金(上限40G/60G)。

const NUT_IDS: Array[String] = ["wallnut", "explode_o_nut", "giant_wallnut"]
const MAX_LAUNCH_COL := 2
const COST_MULT := 0.65
const CD_MULT := 0.60
const REFILL_SEC_BASE := 15.0
const REFILL_SEC_UPG := 10.0
const COMBO_GOLD_CAP_BASE := 40
const COMBO_GOLD_CAP_UPG := 60

static var _wave_combo_gold: int = 0


static func reset_wave_counters() -> void:
	_wave_combo_gold = 0


static func is_bowling_nut(pid: String) -> bool:
	return pid in NUT_IDS


static func get_cost_mult(pid: String) -> float:
	return COST_MULT if (SecretSeedService.has_rule("bowling_nuts") and is_bowling_nut(pid)) else 1.0


static func get_cd_mult(pid: String) -> float:
	return CD_MULT if (SecretSeedService.has_rule("bowling_nuts") and is_bowling_nut(pid)) else 1.0


static func get_refill_sec() -> float:
	return REFILL_SEC_UPG if SecretSeedService.has_upgrade("bowling_combo_master") else REFILL_SEC_BASE


static func get_explode_radius_mult() -> float:
	return 1.35 if (SecretSeedService.has_rule("bowling_nuts") and SecretSeedService.has_upgrade("bowling_blast_roll")) else 1.0


static func try_intercept_placement(gm: Node, pid: String, grid_pos: Vector2i) -> bool:
	if gm == null or not SecretSeedService.has_rule("bowling_nuts"):
		return false
	if not is_bowling_nut(pid) or grid_pos.x > MAX_LAUNCH_COL:
		return false
	return BowlingMinigameHelper.try_launch_bowling_nut(gm as GameManager, pid, grid_pos)


static func draw_foul_line(gm: Node) -> void:
	if gm == null or not SecretSeedService.has_rule("bowling_nuts"):
		return
	if gm.get_node_or_null("BowlingFoulLine") != null:
		return
	var grid := gm.get("grid_manager") as GridManager
	if grid == null:
		return
	var line_x := grid.grid_to_world(0, MAX_LAUNCH_COL).x + GridManager.CELL_SIZE.x * 0.5
	var top_y := GridManager.GRID_START_Y
	var bot_y := GridManager.GRID_START_Y + float(GridManager.ROWS) * GridManager.CELL_SIZE.y
	var line := ColorRect.new()
	line.name = "BowlingFoulLine"
	line.position = Vector2(line_x - 3.0, top_y)
	line.size = Vector2(6.0, bot_y - top_y)
	line.color = Color(0.95, 0.22, 0.20, 0.78)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.z_index = 2
	gm.add_child(line)


static func on_nut_hit(nut: Node, _zombie: Node) -> float:
	if nut == null or not is_instance_valid(nut) or not SecretSeedService.has_rule("bowling_nuts"):
		return 1.0
	var hits := int(nut.get_meta("secret_bowl_hits", 0)) + 1
	nut.set_meta("secret_bowl_hits", hits)
	_reduce_tray_refill(nut, 1.2)
	var pd := nut.get("plant_data") as PlantData
	var pid := pd.plant_id if pd != null else ""
	if pid == "wallnut" and not bool(nut.get_meta("secret_mini_split", false)):
		if hits == 3 and SecretSeedService.has_upgrade("bowling_split_bounce"):
			_spawn_mini_split(nut)
		var step := 0.25 if SecretSeedService.has_upgrade("bowling_blast_roll") else 0.15
		return 1.0 + float(hits - 1) * step
	return 1.0


static func _spawn_mini_split(nut: Node) -> void:
	var p := nut.get_parent()
	if p == null or not (nut is Node2D):
		return
	var sc := load("res://scenes/plants/wallnut.tscn") as PackedScene
	var ml := Engine.get_main_loop() as SceneTree
	var dr := ml.root.get_node_or_null("DataRegistry") if ml != null else null
	var pd := dr.call("get_plant", "wallnut") as PlantData if dr != null else null
	if sc == null or pd == null:
		return
	var mini_nut := sc.instantiate() as PlantBase
	mini_nut.set_meta("bowling_mode", true)
	mini_nut.set_meta("secret_mini_split", true)
	mini_nut.scale = Vector2(0.72, 0.72)
	mini_nut.grid_pos = nut.get("grid_pos") as Vector2i
	mini_nut.position = (nut as Node2D).position + Vector2(14.0, -18.0)
	mini_nut.setup(pd, 1, TerrainRule.TerrainType.GRASS, 0)
	p.add_child(mini_nut)
	if mini_nut.has_method("start_rolling"):
		mini_nut.call("start_rolling")


static func _reduce_tray_refill(nut: Node, sec: float) -> void:
	var tree := nut.get_tree() if nut.is_inside_tree() else null
	var gm := tree.get_first_node_in_group("game_manager") if tree != null else null
	var hud := gm.get("hud") as Node if gm != null else null
	var tray := hud.get_node_or_null("SecretSeedBattleTray") if hud != null else null
	if tray != null and tray.has_method("reduce_bowl_refill"):
		tray.call("reduce_bowl_refill", sec)


static func compute_combo_reward(hits: int) -> Dictionary:
	if hits >= 12:
		return {"label": "LEGENDARY!", "gold": 20, "sun": 75, "bonus_ball": "explode_o_nut"}
	if hits >= 8:
		return {"label": "PERFECT!", "gold": 15, "sun": 50, "bonus_ball": "wallnut"}
	if hits >= 5:
		return {"label": "SUPER STRIKE!", "gold": 10, "sun": 50, "bonus_ball": ""}
	if hits >= 3:
		return {"label": "STRIKE!", "gold": 5, "sun": 25, "bonus_ball": ""}
	return {}


static func on_nut_finish(nut: Node) -> Dictionary:
	if nut == null or not is_instance_valid(nut) or not SecretSeedService.has_rule("bowling_nuts"):
		return {}
	if bool(nut.get_meta("secret_combo_settled", false)):
		return {}
	nut.set_meta("secret_combo_settled", true)
	var hits := int(nut.get_meta("secret_bowl_hits", 0))
	var rew := compute_combo_reward(hits)
	if rew.is_empty():
		return {}
	var cap := COMBO_GOLD_CAP_UPG if SecretSeedService.has_upgrade("bowling_combo_master") else COMBO_GOLD_CAP_BASE
	var raw_gold := int(rew["gold"])
	var gain_g := mini(raw_gold, maxi(0, cap - _wave_combo_gold))
	_wave_combo_gold += gain_g
	var ml := Engine.get_main_loop() as SceneTree
	var rd := ml.root.get_node_or_null("RunData") if ml != null else null
	var eb := ml.root.get_node_or_null("EventBus") if ml != null else null
	if gain_g > 0 and rd != null and rd.has_method("add_gold"):
		rd.call("add_gold", gain_g)
	if eb != null and int(rew["sun"]) > 0:
		eb.emit_signal("sun_collected", int(rew["sun"]))
	var bonus_ball := str(rew["bonus_ball"])
	if bonus_ball != "" and nut.is_inside_tree():
		var gm := nut.get_tree().get_first_node_in_group("game_manager")
		var hud := gm.get("hud") as Node if gm != null else null
		var tray := hud.get_node_or_null("SecretSeedBattleTray") if hud != null else null
		if tray != null and tray.has_method("push_bowl_ball"):
			tray.call("push_bowl_ball", bonus_ball)
	if nut.get_parent() != null and DisplayServer.get_name() != "headless":
		FeedbackFX.spawn_floating_text(nut.get_parent(), Vector2(640.0, 220.0), "%s +%dG +%d☀" % [str(rew["label"]), gain_g, int(rew["sun"])], Color(1.0, 0.88, 0.28), 22)
	return {"label": str(rew["label"]), "gold": gain_g, "sun": int(rew["sun"]), "bonus_ball": bonus_ball}
