extends RefCounted
class_name Phase2SynergyInscriptionSuite

class SunHost extends Node2D:
	var current_sun: int = 0
	var max_sun: int = 9999

class Enemy extends Node2D:
	var is_active: bool = true
	var is_boss: bool = false
	var current_health: float = 10000.0
	var current_armor_health: float = 0.0
	var row: int = 2
	var total_damage: float = 0.0
	var slow_seconds: float = 0.0
	var recurse_projectile: Node = null
	func take_damage(amount: float, _type: String) -> void:
		total_damage += amount
		current_health -= amount
		if recurse_projectile != null:
			DuoSynergyService.on_projectile_hit(recurse_projectile, self, 100.0, true)
	func apply_slow(_amount: float, duration: float) -> void:
		slow_seconds = duration
	func get_row() -> int:
		return row

class InscribedPlant extends Node2D:
	var inscription: String = ""
	var grid_pos: Vector2i = Vector2i.ZERO
	var plant_data: PlantData = PlantData.new()
	var max_effective_health: float = 100.0


static func run(r: Node) -> void:
	print("\n---------- Phase 2 Batch A 共振与铭文 ----------")
	var rd: Node = r.get_node("/root/RunData")
	_test_catalog(r, rd)
	_test_volley_and_ember(r, rd)
	await _test_deaths_and_inscriptions(r, rd)
	await _test_live_plant_deaths(r, rd)
	await _test_picker(r, rd)
	DuoSynergyEffects.reset_wave_counters()
	ZombieSpatialCache.invalidate()
	rd.call("reset_run")


static func _fresh(rd: Node) -> void:
	rd.call("start_brain_run", "ocd", ["peashooter"], "day_frontyard", "normal", 81001)
	BuildCombatEngine.reset_wave_counters()
	ZombieSpatialCache.invalidate()


static func _enemy(host: Node, pos: Vector2) -> Enemy:
	var enemy: Enemy = Enemy.new()
	enemy.position = pos
	host.add_child(enemy)
	enemy.add_to_group("zombies")
	ZombieSpatialCache.invalidate()
	return enemy


static func _test_catalog(r: Node, rd: Node) -> void:
	_fresh(rd)
	var all: Array[Dictionary] = DuoSynergyService.get_all_duos()
	var ids: Dictionary = {}
	for duo: Dictionary in all:
		ids[str(duo["id"])] = true
	r.call("_ok", all.size() == 10 and ids.size() == 10 and CardInscriptionService.get_all_ids().size() == 6, "Batch A: 10组共振与6条铭文注册且无重复")
	var ok: bool = true
	for case: Array in [
		["duo_solar_volley", ["peashooter", "repeater", "sunflower", "sun_shroom"]],
		["duo_ember_barrage", ["peashooter", "repeater", "cherry_bomb", "jalapeno"]],
		["duo_solar_mycelium", ["sunflower", "sun_shroom", "puff_shroom", "fume_shroom"]]
	]:
		rd.call("start_brain_run", "ocd", case[1], "day_frontyard", "normal", 81002)
		ok = ok and DuoSynergyService.is_duo_eligible(rd, str(case[0]))
		var catalog: Array[Dictionary] = DuoSynergyService.get_lab_catalog(rd)
		var found: bool = false
		for entry: Dictionary in catalog:
			if entry["id"] == case[0]:
				found = bool(entry["eligible"]) and int(entry["price"]) == 135
		ok = ok and found
		RunModifierHelper.add_duo(rd, str(case[0]))
		ok = ok and not DuoSynergyService.is_duo_eligible(rd, str(case[0]))
		for entry: Dictionary in DuoSynergyService.get_lab_catalog(rd):
			ok = ok and entry["id"] != case[0]
	_fresh(rd)
	ok = ok and not DuoSynergyService.is_duo_eligible(rd, "duo_solar_volley")
	r.call("_ok", ok, "Batch A: 新共振资格、135G价格、已有过滤与缺标签拦截")
	rd.set("gold", 200)
	var applied: Dictionary = CardInscriptionService.apply_to_slot(rd, 0, "recycle", 45)
	var saved: Dictionary = (rd.get("deck") as Array)[0]
	var normalized: Dictionary = PlantGrowthService.normalize_slot(saved)
	r.call("_ok", applied["ok"] and normalized["inscription"] == "recycle" and int(rd.get("gold")) == 155, "Batch A: 新铭文扣费并沿用卡槽序列化字段")


static func _test_volley_and_ember(r: Node, rd: Node) -> void:
	_fresh(rd)
	RunModifierHelper.add_duo(rd, "duo_solar_volley")
	var host: SunHost = SunHost.new()
	r.add_child(host)
	var a: Enemy = _enemy(host, Vector2(500, 300))
	var b: Enemy = _enemy(host, Vector2(580, 300))
	var far: Enemy = _enemy(host, Vector2(610, 300))
	var proj: ProjectileBase = ProjectileBase.new()
	DuoSynergyEffects.on_sun_collected(host, 300)
	DuoSynergyService.on_projectile_hit(proj, a, 100.0, false)
	var normal_blocked: bool = is_zero_approx(a.total_damage)
	a.recurse_projectile = proj
	DuoSynergyService.on_projectile_hit(proj, a, 100.0, true)
	a.recurse_projectile = null
	var first: bool = is_equal_approx(a.total_damage, 45.0) and is_equal_approx(b.total_damage, 45.0) and is_zero_approx(far.total_damage)
	BattleClock.advance_ms(599)
	DuoSynergyService.on_projectile_hit(proj, a, 100.0, true)
	var icd: bool = is_equal_approx(a.total_damage, 45.0)
	BattleClock.advance_ms(1)
	DuoSynergyService.on_projectile_hit(proj, a, 100.0, true)
	BattleClock.advance_ms(600)
	DuoSynergyService.on_projectile_hit(proj, a, 100.0, true)
	r.call("_ok", normal_blocked and first and icd and is_equal_approx(a.total_damage, 90.0), "Batch A: 耀斑75阳充能上限2层、95px范围、45%伤害、0.6秒ICD且重入不递归")
	DuoSynergyEffects.on_sun_collected(host, 74)
	proj.pierce_remaining = 1
	DuoSynergyService.on_projectile_hit(proj, a, 100.0, false)
	var partial: bool = is_equal_approx(a.total_damage, 90.0)
	DuoSynergyEffects.on_sun_collected(host, 1)
	DuoSynergyService.on_projectile_hit(proj, a, 100.0, false)
	r.call("_ok", partial and is_equal_approx(a.total_damage, 135.0), "Batch A: 耀斑累计阳光与非暴击穿透命中生效")

	DuoSynergyEffects.reset_wave_counters()
	RunModifierHelper.add_duo(rd, "duo_ember_barrage")
	BattleClock.reset()
	DuoSynergyService.on_ash_detonate(null, null, "global_freeze", 0.0)
	DuoSynergyService.on_projectile_hit(proj, far, 100.0, false)
	var ember_ok: bool = is_equal_approx(far.total_damage, 18.0)
	BattleClock.advance_ms(499)
	DuoSynergyService.on_projectile_hit(proj, far, 100.0, false)
	ember_ok = ember_ok and is_equal_approx(far.total_damage, 18.0)
	BattleClock.advance_ms(1)
	far.is_boss = true
	DuoSynergyService.on_projectile_hit(proj, far, 100.0, false)
	ember_ok = ember_ok and is_equal_approx(far.total_damage, 27.0)
	BattleClock.advance_ms(3500)
	DuoSynergyService.on_projectile_hit(proj, far, 100.0, false)
	r.call("_ok", ember_ok and is_equal_approx(far.total_damage, 27.0), "Batch A: 余烬4秒窗口、0.5秒ICD、Boss9%与精确到期")
	DuoSynergyService.on_ash_detonate(null, null, "area", 0.0)
	proj.set_meta("duo_secondary", true)
	DuoSynergyService.on_projectile_hit(proj, far, 100.0, true)
	r.call("_ok", is_equal_approx(far.total_damage, 27.0), "Batch A: 二次伤害标记不触发新追伤")
	proj.free()
	host.free()
	ZombieSpatialCache.invalidate()


static func _test_deaths_and_inscriptions(r: Node, rd: Node) -> void:
	_fresh(rd)
	RunModifierHelper.add_duo(rd, "duo_solar_mycelium")
	var host: SunHost = SunHost.new()
	r.add_child(host)
	host.add_to_group("game_manager")
	var low: Enemy = _enemy(host, Vector2(500, 300))
	var high: Enemy = _enemy(host, Vector2(590, 300))
	low.current_health = 1000
	var plant: InscribedPlant = InscribedPlant.new()
	plant.position = Vector2(500, 300)
	host.add_child(plant)
	DuoSynergyEffects.on_plant_died(plant, false)
	var eco_ok: bool = host.current_sun == 0
	DuoSynergyEffects.on_plant_died(plant, true)
	var deferred: bool = host.current_sun == 15 and is_zero_approx(low.total_damage)
	DuoSynergyEffects.on_sun_collected(host, 25)
	r.call("_ok", eco_ok and deferred and is_equal_approx(low.total_damage, 65.0) and is_equal_approx(low.slow_seconds, 1.2) and is_zero_approx(high.total_damage), "Batch A: 光合菌潮仅战斗死亡返15，下一次拾阳打最低生命敌且减速1.2秒")
	for i: int in range(6):
		DuoSynergyEffects.on_plant_died(plant, true)
	r.call("_ok", host.current_sun == 75, "Batch A: 光合菌潮每战最多5次返阳")
	DuoSynergyEffects.reset_wave_counters()
	DuoSynergyEffects.on_plant_died(plant, true)
	r.call("_ok", host.current_sun == 90, "Batch A: 光合菌潮波次计数器复位")

	plant.inscription = "bastion"
	var bounds: bool = true
	for col: int in [1, 2, 5, 6]:
		plant.grid_pos = Vector2i(col, 2)
		bounds = bounds and is_equal_approx(CardInscriptionService.get_plant_local_mult(plant, "max_health"), 1.30 if col in [2, 5] else 1.0)
	CardInscriptionService.on_plant_died(plant, false)
	var before: float = low.slow_seconds
	CardInscriptionService.on_plant_died(plant, true)
	r.call("_ok", bounds and is_equal_approx(before, 1.2) and is_equal_approx(low.slow_seconds, 2.0) and is_equal_approx(high.slow_seconds, 2.0), "Batch A: 壁垒3–6列边界与110px战斗亡语")
	plant.inscription = "breaker"
	var proj: ProjectileBase = ProjectileBase.new()
	var armor_ok: bool = true
	for base: float in [1.0, 1.25, 1.35, 1.45]:
		proj.armor_damage_mult = base
		CardInscriptionService.apply_to_projectile(plant, proj)
		armor_ok = armor_ok and is_equal_approx(proj.armor_damage_mult, 1.35 if base < 1.35 else base * 1.12)
	r.call("_ok", armor_ok, "Batch A: 破甲倍率补至1.35或高倍率额外乘1.12")
	plant.inscription = "recycle"
	plant.plant_data.sun_cost = 100
	var gold_before: int = host.current_sun
	CardInscriptionService.on_plant_died(plant, false)
	var recycle_ok: bool = host.current_sun == gold_before
	CardInscriptionService.on_plant_died(plant, true)
	recycle_ok = recycle_ok and host.current_sun == gold_before + 45
	plant.plant_data.sun_cost = 300
	CardInscriptionService.on_plant_died(plant, true)
	recycle_ok = recycle_ok and host.current_sun == gold_before + 120
	plant.plant_data.sun_cost = 0
	CardInscriptionService.on_plant_died(plant, true)
	r.call("_ok", recycle_ok and host.current_sun == gold_before + 120, "Batch A: 回流仅战斗死亡、45%费用、75封顶及零费不返")
	proj.free()
	host.free()
	ZombieSpatialCache.invalidate()
	await r.get_tree().process_frame


static func _test_live_plant_deaths(r: Node, rd: Node) -> void:
	_fresh(rd)
	RunModifierHelper.add_duo(rd, "duo_solar_mycelium")
	var host: SunHost = SunHost.new()
	r.add_child(host)
	host.add_to_group("game_manager")
	var ps: PackedScene = load("res://scenes/plants/wallnut.tscn") as PackedScene
	var data: PlantData = r.get_node("/root/DataRegistry").call("get_plant", "wallnut") as PlantData
	var base: PlantBase = ps.instantiate() as PlantBase
	base.setup(data)
	host.add_child(base)
	var bastion: PlantBase = ps.instantiate() as PlantBase
	bastion.grid_pos = Vector2i(2, 2)
	bastion.inscription = "bastion"
	bastion.setup(data)
	host.add_child(bastion)
	r.call("_ok", is_equal_approx(bastion.max_effective_health, base.max_effective_health * 1.30), "Batch A: 真实部署壁垒植物生命上限增加30%")
	var eco: PlantBase = ps.instantiate() as PlantBase
	eco.inscription = "recycle"
	eco.setup(data)
	host.add_child(eco)
	eco.take_eco_damage(1000000.0, "heat")
	var no_eco: bool = host.current_sun == 0
	var bitten: PlantBase = ps.instantiate() as PlantBase
	bitten.inscription = "recycle"
	bitten.setup(data)
	host.add_child(bitten)
	bitten.take_damage(1000000.0)
	r.call("_ok", no_eco and host.current_sun == 15 + int(round(data.sun_cost * 0.45)), "Batch A: 真实生态死亡不返阳，战斗死亡叠加光合菌潮与回流")
	host.queue_free()
	await r.get_tree().process_frame


static func _test_picker(r: Node, rd: Node) -> void:
	_fresh(rd)
	var old_enabled: bool = RunTelemetryService.enabled
	var old_directory: String = RunTelemetryService.directory
	RunTelemetryService.enabled = true
	RunTelemetryService.directory = "user://batch_a_test_%d" % Time.get_ticks_usec()
	var selection: Dictionary = {"summary": ""}
	var host: Control = Control.new()
	host.size = Vector2(740, 418)
	r.add_child(host)
	EventPlantPickerHelper.show_inscription_picker(host, "基因铭文", 0, func(summary: String) -> void: selection["summary"] = summary, func() -> void: pass)
	await r.get_tree().process_frame
	await r.get_tree().process_frame
	var grid: GridContainer = host.get_node("InscriptionGrid") as GridContainer
	var fits: bool = grid.columns == 3 and grid.get_child_count() == 6
	for button: Control in grid.get_children():
		fits = fits and host.get_global_rect().encloses(button.get_global_rect())
	r.call("_ok", fits, "Batch A: 铭文六选项实际布局为3×2且不超740×418弹窗")
	var state: Dictionary = rd.get("telemetry_state") as Dictionary
	var options: Array = state["screens"]["inscription"]["options"]
	var log_path: String = RunTelemetryService.directory.path_join(str(state["run_id"]) + ".jsonl")
	var shown: bool = options.size() == 6
	(grid.get_child(5) as Button).pressed.emit()
	await r.get_tree().process_frame
	await r.get_tree().process_frame
	var grids: Array[Node] = host.find_children("*", "GridContainer", true, false)
	if not grids.is_empty():
		(grids[0].get_child(0) as Button).pressed.emit()
	var file: FileAccess = FileAccess.open(log_path, FileAccess.READ)
	var logged: bool = false
	if file != null:
		while not file.eof_reached():
			var line: String = file.get_line()
			if line.is_empty():
				continue
			var row: Dictionary = JSON.parse_string(line) as Dictionary
			if row.get("event") == "decision" and row["data"].get("channel") == "inscription" and int(row["data"].get("index", -1)) == 5:
				logged = true
		file.close()
	r.call("_ok", shown and logged and str((rd.get("deck") as Array)[0].get("inscription", "")) == "recycle" and not str(selection["summary"]).is_empty(), "Batch A: 弹窗六项展示与第六项实际刻录均进入遥测")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(log_path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(RunTelemetryService.directory))
	RunTelemetryService.enabled = old_enabled
	RunTelemetryService.directory = old_directory
	host.queue_free()
	await r.get_tree().process_frame
