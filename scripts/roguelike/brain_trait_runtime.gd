extends Node2D
class_name BrainTraitRuntime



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
var maso_overdrive_stacks: int = 0

var chaos_morph_count: int = 0
var chaos_total_placed: int = 0

var bipolar_stance: String = "blue"
var bipolar_cd: float = 0.0
var bipolar_blue_dwell: float = 0.0
var tactician_state: Dictionary = {}
var _pulse: float = 0.0
var _family_fx: FamilySynergyFx = FamilySynergyFx.new()


func _ready() -> void :
	z_index = 40
	add_to_group("brain_trait_runtime")
	_family_fx.attach(self)


func _exit_tree() -> void :
	_family_fx.dispose()


func _unhandled_input(event: InputEvent) -> void :
	if brain_id != "bipolar" or game_manager == null or int(game_manager.get("game_state")) != GameManager.GameState.PLAYING:
		return
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_R:
		toggle_bipolar_stance();get_viewport().set_input_as_handled()


func on_battle_start() -> void :
	brain_id = BrainTraitService.get_active_brain_id()
	ocd_stacks = 0;ocd_tick_timer = 6.0;ocd_tilt_timer = 0.0;ocd_grace.clear();ocd_wave_broken = false;ocd_shield_used = false
	miser_ache_timer = 0.0
	hyper_stacks = 0;hyper_decay_timer = 0.0;hyper_idle_timer = 0.0;hyper_actions = 0
	maso_dmg_acc = 0.0;maso_stacks = 0;maso_overdrive_stacks = 0;warlord_frenzy_timer = 0.0
	MasochistBloodHelper.on_battle_start(self, get_tree().root.get_node_or_null("RunData") if get_tree() else null)
	WarlordEconomyHelper.reset_battle();TacticianCommandHelper.reset_battle(self)
	chaos_morph_count = 0;chaos_total_placed = 0
	if brain_id == "chaos_seed":
		BlindboxMorphFX.start_prewarm(game_manager)
	bipolar_stance = "blue";bipolar_cd = 0.0;bipolar_blue_dwell = 0.0
	if brain_id == "warlord" and game_manager != null:
		game_manager.set("sky_sun_interval", 0.0)
		game_manager.set("max_sun", WarlordEconomyHelper.get_max_sun_cap())
	_family_fx.reset_for_battle(self)
	queue_redraw()


func _process(delta: float) -> void :
	if brain_id == "" or game_manager == null or int(game_manager.get("game_state")) != GameManager.GameState.PLAYING:
		return
	var real_dt: = delta / maxf(0.05, Engine.time_scale)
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
				while hyper_stacks > 0 and hyper_decay_timer <= 0.0:
					hyper_stacks -= 1
					hyper_decay_timer += 2.0
				if hyper_stacks <= 0:
					hyper_decay_timer = 0.0
		"bipolar":
			if bipolar_cd > 0.0:
				bipolar_cd = maxf(0.0, bipolar_cd - real_dt)
			queue_redraw()
		"monochrome":
			_family_fx.tick(self, real_dt)
		"tactician":
			queue_redraw()


func _is_pair_matched(grid: Node, row: int, col: int) -> bool:
	return BrainTraitOcdHelper.is_pair_matched(grid, row, col)


func on_plant_placed(plant: Node, gp: Vector2i, spent_sun: int, card_cd: float = 0.0) -> void :
	if plant != null:
		plant.set_meta("last_moved_ms", BattleClock.now_ms())
	match brain_id:
		"ocd":
			BrainTraitOcdHelper.on_plant_placed(self, gp, card_cd)
		"miser":
			if spent_sun > 0:
				miser_ache_timer = 0.4 if BrainLevelTraitService.has_special(null, "miser_hoard_plus") else 0.8
		"hyperactive":
			_trigger_hyper_action(plant.position if plant is Node2D else Vector2(400, 300))
		"monochrome":
			_family_fx.rebuild(self, true, plant, gp)


func on_plant_shoveled(plant: Node, gp: Vector2i) -> void :
	if brain_id == "ocd":
		BrainTraitOcdHelper.on_plant_shoveled(self, gp, plant)
	elif brain_id == "hyperactive":
		var pos: Vector2 = (game_manager.get("grid_manager") as Node).call("grid_to_world", gp.y, gp.x) if game_manager and game_manager.get("grid_manager") else Vector2(400, 300)
		_trigger_hyper_action(pos)
	elif brain_id == "monochrome":
		_family_fx.mark_dirty()


func on_ash_detonate(plant: Node) -> void :
	if plant != null and plant.get("grid_pos") is Vector2i:
		ocd_grace.erase(plant.get("grid_pos") as Vector2i)
	if brain_id == "hyperactive":
		_trigger_hyper_action(plant.position if plant is Node2D else Vector2(400, 300))
	elif brain_id == "monochrome":
		_family_fx.mark_dirty()


func on_plant_died(plant: Node) -> void :
	if plant == null or (plant.get("plant_data") != null and (plant.get("plant_data") as PlantData).plant_type == "bomber"):
		return
	if brain_id == "ocd":
		BrainTraitOcdHelper.on_plant_died(self, plant)
	elif brain_id == "masochist": BrainTraitRuntimeFx.handle_masochist_plant_died(self, plant)
	elif brain_id == "monochrome": _family_fx.mark_dirty()


func on_plant_bitten(plant: Node, amount: float, attacker: Node) -> void :
	if brain_id == "masochist":
		BrainTraitRuntimeFx.handle_masochist_bitten(self, game_manager, plant, amount, attacker)


func on_zombie_killed(zombie: Node) -> void :
	if brain_id == "minimalist":
		MinimalistCombatHelper.on_zombie_killed(self, game_manager, zombie); return
	if brain_id == "tactician":
		TacticianCommandHelper.on_zombie_died_under_focus(self, game_manager, zombie);return
	if brain_id != "warlord" or zombie == null or zombie.get("zombie_data") == null:
		return
	var rd_w: = get_tree().root.get_node_or_null("RunData") if get_tree() else null
	var amt: = WarlordEconomyHelper.calc_kill_drop_sun(zombie, rd_w)
	var is_hv: = bool(zombie.get("is_boss")) or str(zombie.get("affix_id")) != ""
	if is_hv and not BossControlService.is_non_farm_summon(zombie) and BrainLevelTraitService.has_special(rd_w, "warlord_elite_bounty") and rd_w != null:
		rd_w.call("add_gold", 6)
	if BrainLevelTraitService.has_special(rd_w, "warlord_frenzy"):
		warlord_frenzy_timer = 3.0
	BrainTraitRuntimeFx.spawn_warlord_kill_sun(game_manager, zombie, amt)


func on_life_lost() -> void :
	var rd: = get_tree().root.get_node_or_null("RunData") if get_tree() else null
	if rd == null:
		return
	var bs: Dictionary = rd.get("brain_state") if rd.get("brain_state") is Dictionary else {}
	if brain_id == "ocd":
		BrainTraitOcdHelper.apply_perm_penalty(self, rd, "防线失血！强迫症永久层数 -1")
	elif brain_id == "masochist":
		var m_res: Dictionary = MasochistBloodHelper.on_combat_breach_life_lost(self, rd, 1)
		BrainTraitRuntimeFx.apply_maso_pulse(get_tree(), 65.0, 60.0)
		var od_n: int = int(m_res.get("overdrive", 0))
		_toast(("铁头反震！战意+2（血怒过载 %d/4）" % od_n) if od_n > 0 else "铁头反震！全屏击退且硬汉战意+2", Color(1.0, 0.48, 0.3))


func on_mower_triggered() -> void :
	var rd: = get_tree().root.get_node_or_null("RunData") if get_tree() else null
	if brain_id == "ocd" and rd != null:
		BrainTraitOcdHelper.apply_perm_penalty(self, rd, "小推车启动！强迫症永久层数 -1")


func on_crit_hit(proj: Node, zombie: Node) -> void :
	if brain_id == "minimalist":
		MinimalistCombatHelper.on_crit_hit(self, proj, zombie)


func on_tactical_action(action: String, plant: Node = null) -> void :
	if brain_id == "hyperactive":
		hyper_idle_timer = 0.0
	if brain_id == "tactician":
		TacticianCommandHelper.handle_action(self, game_manager, action, plant)
	if brain_id == "monochrome" and action == "glove_drop":
		var gpos: Vector2i = plant.get("grid_pos") as Vector2i if (plant != null and plant.get("grid_pos") is Vector2i) else Vector2i(-1, -1)
		_family_fx.rebuild(self, true, plant, gpos)


func _trigger_hyper_action(origin: Vector2) -> void :
	hyper_idle_timer = 0.0;hyper_decay_timer = 6.0
	var st_cap: = 12 if BrainLevelTraitService.has_special(null, "hyper_stack_cap") else 8
	hyper_stacks = mini(st_cap, hyper_stacks + 1);hyper_actions += 1
	if hyper_actions % 4 == 0:
		BrainTraitRuntimeFx.fire_hyper_spore(game_manager, origin)


func toggle_bipolar_stance() -> bool:
	if brain_id != "bipolar" or bipolar_cd > 0.05:
		return false
	var fast_cd: = BrainLevelTraitService.has_special(null, "bipolar_fast_cd")
	var enh_melt: = BrainLevelTraitService.has_special(null, "bipolar_pulse")
	if bipolar_stance == "blue":
		bipolar_stance = "red"
		var melted: = BrainTraitRuntimeFx.trigger_bipolar_melt(get_tree(), enh_melt)
		_toast("切入烈焰态" + (" · 融爆%d只" % melted if melted > 0 else ""), Color(1.0, 0.45, 0.32))
	else:
		bipolar_stance = "blue"
		_toast("切入寒冰态 · 减速与减冷", Color(0.45, 0.84, 1.0))
	if fast_cd:
		BattleSunService.grant_refund(15)
	bipolar_cd = 2.5 if fast_cd else 3.5
	bipolar_blue_dwell = 0.0;queue_redraw()
	return true


func on_wave_finished() -> void :
	if brain_id == "ocd":
		BrainTraitOcdHelper.on_wave_finished(self)


func get_hud_summary() -> Dictionary:
	return BrainTraitRuntimeFx.build_hud_summary(self)


func _toast(msg: String, col: Color) -> void :
	var hud: = game_manager.get("hud") as Node if game_manager else null
	if hud != null and hud.has_method("show_toast"):
		hud.call("show_toast", msg, col)


func _draw() -> void :
	BrainTraitRuntimeFx.draw_overlay(self, self, _pulse)
