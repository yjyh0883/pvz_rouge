extends Node2D
class_name BrainTraitRuntime

## 战斗内大脑倾向实时状态机（z_index=40，严守 <=300 行）

var game_manager: Node = null
var brain_id: String = ""

var ocd_stacks: int = 0
var ocd_tick_timer: float = 6.0
var ocd_tilt_timer: float = 0.0
var ocd_grace: Dictionary = {}
var ocd_wave_broken: bool = false

var miser_ache_timer: float = 0.0

var hyper_stacks: int = 0
var hyper_decay_timer: float = 0.0
var hyper_idle_timer: float = 0.0
var hyper_actions: int = 0

var maso_dmg_acc: float = 0.0
var maso_stacks: int = 0

var gambler_first_discount: bool = true
var gambler_wave_gold: int = 0
var gambler_wave_sun: int = 0

var bipolar_stance: String = "blue"
var bipolar_cd: float = 0.0
var bipolar_blue_dwell: float = 0.0
var _pulse: float = 0.0


func _ready() -> void:
	z_index = 40
	add_to_group("brain_trait_runtime")


func _unhandled_input(event: InputEvent) -> void:
	if brain_id != "bipolar" or game_manager == null or int(game_manager.get("game_state")) != GameManager.GameState.PLAYING:
		return
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_R:
		toggle_bipolar_stance(); get_viewport().set_input_as_handled()


func on_battle_start() -> void:
	brain_id = BrainTraitService.get_active_brain_id()
	ocd_stacks = 0; ocd_tick_timer = 6.0; ocd_tilt_timer = 0.0; ocd_grace.clear(); ocd_wave_broken = false
	miser_ache_timer = 0.0
	hyper_stacks = 0; hyper_decay_timer = 0.0; hyper_idle_timer = 0.0; hyper_actions = 0
	maso_dmg_acc = 0.0; maso_stacks = 0
	gambler_first_discount = true; gambler_wave_gold = 0; gambler_wave_sun = 0
	bipolar_stance = "blue"; bipolar_cd = 0.0; bipolar_blue_dwell = 0.0
	if brain_id == "warlord" and game_manager != null:
		game_manager.set("sky_sun_interval", 0.0)
	if brain_id == "gambler" and game_manager != null:
		BrainTraitRuntimeFx.grant_gambler_power_tile(game_manager.get("grid_manager") as Node)
	queue_redraw()


func _process(delta: float) -> void:
	if brain_id == "" or game_manager == null or int(game_manager.get("game_state")) != GameManager.GameState.PLAYING:
		return
	var real_dt := delta / maxf(0.05, Engine.time_scale)
	_pulse += real_dt * 4.0
	match brain_id:
		"ocd":
			_tick_ocd(delta)
		"miser":
			if miser_ache_timer > 0.0:
				miser_ache_timer = maxf(0.0, miser_ache_timer - delta)
		"hyperactive":
			hyper_idle_timer += delta
			if hyper_stacks > 0:
				hyper_decay_timer -= delta
				if hyper_decay_timer <= 0.0:
					hyper_stacks = 0
		"bipolar":
			if bipolar_cd > 0.0:
				bipolar_cd = maxf(0.0, bipolar_cd - real_dt)
			if bipolar_stance == "blue":
				bipolar_blue_dwell += delta
			queue_redraw()


func _tick_ocd(delta: float) -> void:
	var grid := game_manager.get("grid_manager") as Node
	if ocd_tilt_timer > 0.0:
		ocd_tilt_timer = maxf(0.0, ocd_tilt_timer - delta)
	var expired := false
	for gp_v in ocd_grace.keys():
		var gp: Vector2i = gp_v
		if grid == null or grid.call("get_plant_at", gp.y, gp.x) == null:
			ocd_grace.erase(gp)
			continue
		var t := float(ocd_grace[gp]) - delta
		if t <= 0.0:
			ocd_grace.erase(gp)
			if not _is_pair_matched(grid, gp.y, gp.x):
				expired = true
		else:
			ocd_grace[gp] = t
	if expired:
		_trigger_ocd_break("对称超时！秩序层数清零，焦躁 3s")
	elif ocd_grace.is_empty() and ocd_tilt_timer <= 0.0 and _is_lawn_symmetric(grid):
		ocd_tick_timer -= delta
		if ocd_tick_timer <= 0.0:
			ocd_tick_timer = 6.0
			if ocd_stacks < 8:
				ocd_stacks += 1
				_toast("强迫症【秩序执念】%d/8 层！" % ocd_stacks, Color(0.42, 0.90, 1.0))
	if not ocd_grace.is_empty():
		queue_redraw()


func _is_pair_matched(grid: Node, row: int, col: int) -> bool:
	if row == 2:
		return true
	var p1 := grid.call("get_plant_at", row, col) as Node
	var p2 := grid.call("get_plant_at", 4 - row, col) as Node
	if p1 == null and p2 == null:
		return true
	if p1 == null or p2 == null or p1.get("plant_data") == null or p2.get("plant_data") == null:
		return false
	return (p1.get("plant_data") as PlantData).plant_id == (p2.get("plant_data") as PlantData).plant_id


func _is_lawn_symmetric(grid: Node) -> bool:
	if grid == null or (grid.call("get_all_plants") as Array).is_empty():
		return false
	for r in [0, 1]:
		for c in range(GridManager.COLS):
			if not _is_pair_matched(grid, r, c):
				return false
	return true


func _trigger_ocd_break(msg: String) -> void:
	ocd_stacks = 0
	ocd_tick_timer = 6.0
	ocd_tilt_timer = 3.0
	_toast(msg, Color(1.0, 0.52, 0.36))


func on_plant_placed(plant: Node, gp: Vector2i, spent_sun: int) -> void:
	if plant != null:
		plant.set_meta("last_moved_ms", Time.get_ticks_msec())
	match brain_id:
		"ocd":
			var grid := game_manager.get("grid_manager") as Node if game_manager else null
			if gp.y != 2 and grid != null:
				var mirror := Vector2i(gp.x, 4 - gp.y)
				if _is_pair_matched(grid, gp.y, gp.x):
					ocd_grace.erase(gp); ocd_grace.erase(mirror)
				else:
					ocd_grace[gp] = TravelRunService.get_ocd_grace_sec()
			queue_redraw()
		"miser":
			if spent_sun > 0:
				miser_ache_timer = 1.2
		"hyperactive":
			_trigger_hyper_action(plant.position if plant is Node2D else Vector2(400, 300))
		"gambler":
			gambler_first_discount = false


func on_plant_shoveled(_plant: Node, gp: Vector2i) -> void:
	if brain_id == "ocd":
		ocd_grace.erase(gp)
		var grid := game_manager.get("grid_manager") as Node if game_manager else null
		if gp.y != 2 and grid != null and grid.call("get_plant_at", 4 - gp.y, gp.x) != null:
			ocd_grace[Vector2i(gp.x, 4 - gp.y)] = TravelRunService.get_ocd_grace_sec()
		queue_redraw()
	elif brain_id == "hyperactive":
		var pos: Vector2 = (game_manager.get("grid_manager") as Node).call("grid_to_world", gp.y, gp.x) if game_manager and game_manager.get("grid_manager") else Vector2(400, 300)
		_trigger_hyper_action(pos)


func on_ash_detonate(plant: Node) -> void:
	if plant != null and plant.get("grid_pos") is Vector2i:
		ocd_grace.erase(plant.get("grid_pos") as Vector2i)
	if brain_id == "hyperactive":
		_trigger_hyper_action(plant.position if plant is Node2D else Vector2(400, 300))


func on_plant_died(plant: Node) -> void:
	if plant == null or (plant.get("plant_data") != null and (plant.get("plant_data") as PlantData).plant_type == "bomber"):
		return
	if brain_id == "ocd":
		ocd_wave_broken = true
		_trigger_ocd_break("植物阵亡！强迫症秩序清零，本波无法继承无伤")
	elif brain_id == "masochist": BrainTraitRuntimeFx.handle_masochist_plant_died(self, plant)


func on_plant_bitten(plant: Node, amount: float, attacker: Node) -> void:
	if brain_id == "masochist":
		BrainTraitRuntimeFx.handle_masochist_bitten(self, game_manager, plant, amount, attacker)


func on_zombie_killed(zombie: Node) -> void:
	if brain_id != "warlord" or zombie == null or zombie.get("zombie_data") == null:
		return
	var threat := int((zombie.get("zombie_data") as ZombieData).threat_cost)
	var amt := 5 if threat <= 16 else (12 if threat <= 30 else 22)
	EventBus.sun_collected.emit(amt)
	if zombie is Node2D and game_manager != null:
		FeedbackFX.spawn_floating_text(game_manager, (zombie as Node2D).position + Vector2(0, -48), "+%d☀ 战利品" % amt, Color(1.0, 0.90, 0.30), 14)


func on_life_lost() -> void:
	var rd := get_tree().root.get_node_or_null("RunData") if get_tree() else null
	if rd == null:
		return
	var bs: Dictionary = rd.get("brain_state") if rd.get("brain_state") is Dictionary else {}
	if brain_id == "ocd":
		ocd_wave_broken = true
		bs["ocd_perm"] = maxi(0, int(bs.get("ocd_perm", 0)) - 2)
		rd.set("brain_state", bs)
		_trigger_ocd_break("防线失血！强迫症永久层数 -2")
	elif brain_id == "masochist":
		var procs := int(bs.get("maso_life_procs", 0))
		if procs < 3:
			bs["maso_life_procs"] = procs + 1
			rd.set("brain_state", bs)
			rd.call("apply_stat_deltas", {"damage_pct": 0.08, "plant_hp_pct": 0.10})
		BrainTraitRuntimeFx.apply_maso_pulse(get_tree())
		_toast("痛觉爆发！全屏击退且永久伤+8%/血+10%", Color(1.0, 0.45, 0.32))


func on_mower_triggered() -> void:
	var rd := get_tree().root.get_node_or_null("RunData") if get_tree() else null
	if brain_id == "ocd" and rd != null:
		ocd_wave_broken = true
		var bs: Dictionary = rd.get("brain_state") if rd.get("brain_state") is Dictionary else {}
		bs["ocd_perm"] = maxi(0, int(bs.get("ocd_perm", 0)) - 2)
		rd.set("brain_state", bs)
		_trigger_ocd_break("小推车启动！强迫症永久层数 -2")


func on_crit_hit(_proj: Node, zombie: Node) -> void:
	if brain_id == "gambler":
		BrainTraitRuntimeFx.handle_crit_hit(self, game_manager, zombie)


func on_tactical_action(action: String, plant: Node = null) -> void:
	if brain_id == "hyperactive":
		hyper_idle_timer = 0.0
	if brain_id == "tactician":
		BrainTraitRuntimeFx.handle_tactician_action(get_tree(), game_manager, action, plant)


func _trigger_hyper_action(origin: Vector2) -> void:
	hyper_idle_timer = 0.0; hyper_decay_timer = 5.0
	hyper_stacks = mini(8, hyper_stacks + 1); hyper_actions += 1
	if hyper_actions % 4 == 0:
		BrainTraitRuntimeFx.fire_hyper_spore(game_manager, origin)


func toggle_bipolar_stance() -> bool:
	if brain_id != "bipolar" or bipolar_cd > 0.05:
		return false
	if bipolar_stance == "blue":
		bipolar_stance = "red"
		if bipolar_blue_dwell >= 4.0:
			EventBus.sun_collected.emit(25)
			_toast("切入【红态·爆发】伤+32% 速+15% · 出蓝态迸发 +25☀！", Color(1.0, 0.45, 0.36))
		else:
			_toast("切入【红态·爆发】伤+32% 速+15%（停产阳 · 僵尸强化）", Color(1.0, 0.45, 0.36))
	else:
		bipolar_stance = "blue"
		_toast("切入【蓝态·蓄能】产阳+35% 冷却-20%（满4s切出+25☀）", Color(0.48, 0.86, 1.0))
	bipolar_cd = 4.0; bipolar_blue_dwell = 0.0; queue_redraw()
	return true


func on_wave_finished() -> void:
	if brain_id != "ocd" or ocd_wave_broken:
		return
	var rd := get_tree().root.get_node_or_null("RunData") if get_tree() else null
	if rd != null and int(game_manager.get("lives")) >= int(rd.get("wave_start_lives")) and int(rd.get("wave_mowers_used")) == 0:
		var bs: Dictionary = rd.get("brain_state") if rd.get("brain_state") is Dictionary else {}
		bs["ocd_perm"] = mini(10, int(bs.get("ocd_perm", 0)) + 1)
		rd.set("brain_state", bs)


func get_hud_summary() -> Dictionary:
	return BrainTraitRuntimeFx.build_hud_summary(self)


func _toast(msg: String, col: Color) -> void:
	var hud := game_manager.get("hud") as Node if game_manager else null
	if hud != null and hud.has_method("show_toast"):
		hud.call("show_toast", msg, col)


func _draw() -> void:
	BrainTraitRuntimeFx.draw_overlay(self, self, _pulse)
