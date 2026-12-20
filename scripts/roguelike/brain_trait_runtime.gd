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
var ocd_shield_used: bool = false
var warlord_frenzy_timer: float = 0.0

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
var _family_fx: FamilySynergyFx = FamilySynergyFx.new()


func _ready() -> void:
	z_index = 40
	add_to_group("brain_trait_runtime")
	_family_fx.attach(self)


func _exit_tree() -> void:
	_family_fx.dispose()


func _unhandled_input(event: InputEvent) -> void:
	if brain_id != "bipolar" or game_manager == null or int(game_manager.get("game_state")) != GameManager.GameState.PLAYING:
		return
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_R:
		toggle_bipolar_stance(); get_viewport().set_input_as_handled()


func on_battle_start() -> void:
	brain_id = BrainTraitService.get_active_brain_id()
	ocd_stacks = 0; ocd_tick_timer = 6.0; ocd_tilt_timer = 0.0; ocd_grace.clear(); ocd_wave_broken = false; ocd_shield_used = false
	miser_ache_timer = 0.0
	hyper_stacks = 0; hyper_decay_timer = 0.0; hyper_idle_timer = 0.0; hyper_actions = 0
	maso_dmg_acc = 0.0; maso_stacks = 0; warlord_frenzy_timer = 0.0
	WarlordEconomyHelper.reset_battle()
	gambler_first_discount = true; gambler_wave_gold = 0; gambler_wave_sun = 0
	bipolar_stance = "blue"; bipolar_cd = 0.0; bipolar_blue_dwell = 0.0
	if brain_id == "warlord" and game_manager != null:
		game_manager.set("sky_sun_interval", 0.0)
		game_manager.set("max_sun", WarlordEconomyHelper.get_max_sun_cap())
	if brain_id == "gambler" and game_manager != null:
		BrainTraitRuntimeFx.grant_gambler_power_tile(game_manager.get("grid_manager") as Node)
	_family_fx.reset_for_battle(self)
	queue_redraw()


func _process(delta: float) -> void:
	if brain_id == "" or game_manager == null or int(game_manager.get("game_state")) != GameManager.GameState.PLAYING:
		return
	var real_dt := delta / maxf(0.05, Engine.time_scale)
	_pulse += real_dt * 4.0
	if warlord_frenzy_timer > 0.0:
		warlord_frenzy_timer = maxf(0.0, warlord_frenzy_timer - delta)
	match brain_id:
		"ocd":
			BrainTraitOcdHelper.tick(self, delta)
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
		"monochrome":
			_family_fx.tick(self, real_dt)


func _is_pair_matched(grid: Node, row: int, col: int) -> bool:
	return BrainTraitOcdHelper.is_pair_matched(grid, row, col)


func on_plant_placed(plant: Node, gp: Vector2i, spent_sun: int) -> void:
	if plant != null:
		plant.set_meta("last_moved_ms", BattleClock.now_ms())
	match brain_id:
		"ocd":
			BrainTraitOcdHelper.on_plant_placed(self, gp)
		"miser":
			if spent_sun > 0:
				miser_ache_timer = 0.6 if BrainLevelTraitService.has_special(null, "miser_hoard_plus") else 1.2
		"hyperactive":
			_trigger_hyper_action(plant.position if plant is Node2D else Vector2(400, 300))
		"gambler":
			gambler_first_discount = false
		"monochrome":
			_family_fx.rebuild(self, true, plant, gp)


func on_plant_shoveled(_plant: Node, gp: Vector2i) -> void:
	if brain_id == "ocd":
		BrainTraitOcdHelper.on_plant_shoveled(self, gp)
	elif brain_id == "hyperactive":
		var pos: Vector2 = (game_manager.get("grid_manager") as Node).call("grid_to_world", gp.y, gp.x) if game_manager and game_manager.get("grid_manager") else Vector2(400, 300)
		_trigger_hyper_action(pos)
	elif brain_id == "monochrome":
		_family_fx.mark_dirty()


func on_ash_detonate(plant: Node) -> void:
	if plant != null and plant.get("grid_pos") is Vector2i:
		ocd_grace.erase(plant.get("grid_pos") as Vector2i)
	if brain_id == "hyperactive":
		_trigger_hyper_action(plant.position if plant is Node2D else Vector2(400, 300))
	elif brain_id == "monochrome":
		_family_fx.mark_dirty()


func on_plant_died(plant: Node) -> void:
	if plant == null or (plant.get("plant_data") != null and (plant.get("plant_data") as PlantData).plant_type == "bomber"):
		return
	if brain_id == "ocd":
		ocd_wave_broken = true
		BrainTraitOcdHelper.trigger_break(self, "植物阵亡！强迫症秩序清零，本波无法继承无伤")
	elif brain_id == "masochist": BrainTraitRuntimeFx.handle_masochist_plant_died(self, plant)
	elif brain_id == "monochrome": _family_fx.mark_dirty()


func on_plant_bitten(plant: Node, amount: float, attacker: Node) -> void:
	if brain_id == "masochist":
		BrainTraitRuntimeFx.handle_masochist_bitten(self, game_manager, plant, amount, attacker)


func on_zombie_killed(zombie: Node) -> void:
	if brain_id != "warlord" or zombie == null or zombie.get("zombie_data") == null:
		return
	var rd_w := get_tree().root.get_node_or_null("RunData") if get_tree() else null
	var amt := WarlordEconomyHelper.calc_kill_drop_sun(zombie, rd_w)
	var is_hv := bool(zombie.get("is_boss")) or str(zombie.get("affix_id")) != ""
	if is_hv and BrainLevelTraitService.has_special(rd_w, "warlord_elite_bounty") and rd_w != null:
		rd_w.call("add_gold", 6)
	if BrainLevelTraitService.has_special(rd_w, "warlord_frenzy"):
		warlord_frenzy_timer = 3.0
	BrainTraitRuntimeFx.spawn_warlord_kill_sun(game_manager, zombie, amt)


func on_life_lost() -> void:
	var rd := get_tree().root.get_node_or_null("RunData") if get_tree() else null
	if rd == null:
		return
	var bs: Dictionary = rd.get("brain_state") if rd.get("brain_state") is Dictionary else {}
	if brain_id == "ocd":
		BrainTraitOcdHelper.apply_perm_penalty(self, rd, "防线失血！强迫症永久层数 -2")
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
		BrainTraitOcdHelper.apply_perm_penalty(self, rd, "小推车启动！强迫症永久层数 -2")


func on_crit_hit(_proj: Node, zombie: Node) -> void:
	if brain_id == "gambler":
		BrainTraitRuntimeFx.handle_crit_hit(self, game_manager, zombie)


func on_tactical_action(action: String, plant: Node = null) -> void:
	if brain_id == "hyperactive":
		hyper_idle_timer = 0.0
	if brain_id == "tactician":
		BrainTraitRuntimeFx.handle_tactician_action(get_tree(), game_manager, action, plant)
	if brain_id == "monochrome" and action == "glove_drop":
		var gpos: Vector2i = plant.get("grid_pos") as Vector2i if (plant != null and plant.get("grid_pos") is Vector2i) else Vector2i(-1, -1)
		_family_fx.rebuild(self, true, plant, gpos)


func _trigger_hyper_action(origin: Vector2) -> void:
	hyper_idle_timer = 0.0; hyper_decay_timer = 5.0
	var st_cap := 12 if BrainLevelTraitService.has_special(null, "hyper_stack_cap") else 8
	hyper_stacks = mini(st_cap, hyper_stacks + 1); hyper_actions += 1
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
	if BrainLevelTraitService.has_special(null, "bipolar_pulse"):
		BrainTraitRuntimeFx.apply_maso_pulse(get_tree(), 35.0, 30.0)
		BattleSunService.grant_refund(15)
	bipolar_cd = 2.8 if BrainLevelTraitService.has_special(null, "bipolar_fast_cd") else 4.0
	bipolar_blue_dwell = 0.0; queue_redraw()
	return true


func on_wave_finished() -> void:
	if brain_id == "ocd":
		BrainTraitOcdHelper.on_wave_finished(self)
	elif brain_id == "miser" and BrainLevelTraitService.has_special(null, "miser_interest_plus"):
		var rd := get_tree().root.get_node_or_null("RunData") if get_tree() else null
		if rd != null:
			var bonus := mini(15, int(floor(float(int(rd.get("gold"))) * 0.05)))
			if bonus > 0: rd.call("add_gold", bonus)
	elif brain_id == "gambler" and BrainLevelTraitService.has_special(null, "gambler_loaded_dice"):
		var rd := get_tree().root.get_node_or_null("RunData") if get_tree() else null
		if rd != null: rd.set("free_rerolls", int(rd.get("free_rerolls")) + 1)


func get_hud_summary() -> Dictionary:
	return BrainTraitRuntimeFx.build_hud_summary(self)


func _toast(msg: String, col: Color) -> void:
	var hud := game_manager.get("hud") as Node if game_manager else null
	if hud != null and hud.has_method("show_toast"):
		hud.call("show_toast", msg, col)


func _draw() -> void:
	BrainTraitRuntimeFx.draw_overlay(self, self, _pulse)
