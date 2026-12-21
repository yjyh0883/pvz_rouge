extends RefCounted
class_name BalanceV2P2Test

class DamageProbe extends Node2D:
	var is_active: bool = true
	var is_boss: bool = true
	var current_health: float = 0.0
	var current_armor_health: float = 0.0
	var custom_hp_mult: float = 1.0
	var zombie_data: ZombieData = ZombieData.new()
	func take_damage(amount: float, _type: String) -> void:
		current_health -= amount

class SunProbe extends Node2D:
	var current_sun: int = 0
	var max_sun: int = 9999


static func run(r: Node) -> void:
	print("\n---------- V. V2 P2 构筑与事件 ----------")
	var rd: Node = r.get_node("/root/RunData")
	_test_chips(r, rd)
	_test_relics(r, rd)
	_test_refund(r, rd)
	await _test_ash_explosion(r, rd)
	_test_execute(r, rd)
	await _test_chomper(r, rd)
	_test_events(r, rd)
	rd.call("reset_run")
	BuildCombatEngine.reset_wave_counters()


static func _test_chips(r: Node, rd: Node) -> void:
	rd.call("start_brain_run", "ocd", ["wallnut", "tall_nut", "snow_pea", "ice_shroom", "peashooter", "repeater"], "day_frontyard", "normal", 72001)
	var rng: RandomNumberGenerator = RunRngService.derive_rng(72001, "p2")
	var valid: bool = true
	var purple: Dictionary = {1: 0, 4: 0, 5: 0, 15: 0}
	var duos: int = 0
	var rare4: int = 0
	var is_fast: bool = bool(r.get("_fast_mode"))
	var sample_n: int = 250 if is_fast else 2500
	var tol_p: float = 0.06 if is_fast else 0.03
	var tol_b: float = 0.07 if is_fast else 0.04
	for wave: int in [1, 4, 5, 15]:
		for i: int in range(sample_n):
			var choices: Array[Dictionary] = ShopService.roll_level_up_choices(4, wave, 5, rng)
			var roles: Dictionary = {"primary": 0, "pivot": 0, "general": 0}
			var names: Dictionary = {}
			for chip: Dictionary in choices:
				var role: String = str(chip.get("slot_role", ""))
				roles[role] = int(roles.get(role, 0)) + 1
				names[str(chip["title"])] = true
				if str(chip.get("kind", "")) == "duo":
					duos += 1
					valid = valid and role == "pivot"
				if role == "general" and str(chip.get("rarity", "")) == "epic":
					purple[wave] += 1
				if wave == 4 and role == "general" and str(chip.get("rarity", "")) == "rare":
					rare4 += 1
			valid = valid and roles == {"primary": 1, "pivot": 1, "general": 2} and names.size() == 4
	var screen_n: int = sample_n * 4
	r.call("_ok", valid and duos > 0, "P2：%d屏始终为主流派、转向、两通用且无重复，双核不挤通用" % screen_n)
	r.call("_ok", purple[1] == 0 and purple[4] == 0 and absf(float(purple[5]) / float(sample_n) - 0.15) < tol_p and absf(float(purple[15]) / float(sample_n) - 0.20) < tol_p, "P2：通用紫最终曝光为15%/20%，首幕早期不越级")
	r.call("_ok", absf(float(rare4) / float(sample_n) - 0.60) < tol_b, "P2：F3–4每屏60%通用蓝")
	var core: Dictionary = {}
	for chip: Dictionary in ShopCatalog.LEVEL_UP_POOL:
		if chip.get("stat") == "all":
			core = chip
	rd.call("apply_stat_deltas", {"all": float(core["val"])})
	r.call("_ok", is_equal_approx(float(core["val"]), 0.10) and is_equal_approx(float((rd.get("stats") as Dictionary)["sun_efficiency"]), 0.10), "P2：全能核心四项各10%，不是仅改显示")
	var a: Array[Dictionary] = ShopService.roll_level_up_choices(4, 15, 5, RunRngService.derive_rng(99, "same"))
	var b: Array[Dictionary] = ShopService.roll_level_up_choices(4, 15, 5, RunRngService.derive_rng(99, "same"))
	r.call("_ok", a == b and ShopService.roll_level_up_choices(0).is_empty(), "P2：升级抽取固定种子可复现，零数量安全")


static func _test_relics(r: Node, rd: Node) -> void:
	var mechanisms: Array[Dictionary] = []
	for relic: Dictionary in TowerActConfig.BOSS_RELICS:
		if BossRelicChoiceService.ROUTES.has(str(relic["id"])):
			mechanisms.append(relic)
	var rng: RandomNumberGenerator = RunRngService.derive_rng(72002, "relic")
	var counts: Dictionary = {}
	var is_fast: bool = bool(r.get("_fast_mode"))
	var relic_n: int = 2000 if is_fast else 13000
	var relic_tol: float = 0.04 if is_fast else 0.02
	for i: int in range(relic_n):
		var choice: Dictionary = BossRelicChoiceService.pick_mechanism(mechanisms, "ash", rng)
		var route: String = BossRelicChoiceService.ROUTES[str(choice["id"])]
		counts[route] = int(counts.get(route, 0)) + 1
	var balanced: bool = counts.size() == 6
	for route: String in counts:
		var target: float = 1.5 / 6.5 if route == "ash" else 1.0 / 6.5
		balanced = balanced and absf(float(counts[route]) / float(relic_n) - target) < relic_tol
	r.call("_ok", balanced, "P2：六流派机制权重1.5/1，弹幕两件共用一个流派权重")
	var owned: Array = ["relic_barrage_storm"]
	var picks: Array[Dictionary] = BossRelicChoiceService.roll(TowerActConfig.BOSS_RELICS, owned, 3, rng, rd)
	var categories: Dictionary = {"drawback": 0, "mechanism": 0, "general": 0}
	var distinct: Dictionary = {}
	for pick: Dictionary in picks:
		distinct[str(pick["id"])] = true
		var category: String = "mechanism" if BossRelicChoiceService.ROUTES.has(str(pick["id"])) else ("drawback" if pick.get("category") == "drawback" else "general")
		categories[category] += 1
	r.call("_ok", categories == {"drawback": 1, "mechanism": 1, "general": 1} and distinct.size() == 3 and not distinct.has(owned[0]), "P2：圣物三类契约、去重和已拥有过滤保留")


static func _test_refund(r: Node, rd: Node) -> void:
	var gm: SunProbe = SunProbe.new()
	BuildCombatEngine.reset_wave_counters()
	var blocked: bool = AshBossRefundService.try_refund(gm, rd, 1, true, true) == 0 and AshBossRefundService.try_refund(gm, rd, 0, false, true) == 0 and AshBossRefundService.try_refund(gm, rd, 0, true, false) == 0
	var count: int = BuildCombatOffense.wave_sun_pickups
	var first: int = AshBossRefundService.try_refund(gm, rd, 0, true, true)
	var cooldown: int = AshBossRefundService.try_refund(gm, rd, 0, true, true)
	for i: int in range(5):
		BattleClock.advance_ms(4000)
		AshBossRefundService.try_refund(gm, rd, 0, true, true)
	r.call("_ok", blocked and first == 20 and cooldown == 0 and gm.current_sun == 100 and count == BuildCombatOffense.wave_sun_pickups, "P2：零杀首领返20阳，4战斗秒全队ICD、每战100且不触发拾阳")
	BuildCombatEngine.reset_wave_counters()
	var next_wave: int = AshBossRefundService.try_refund(gm, rd, 0, true, true)
	var boss: DamageProbe = DamageProbe.new()
	boss.current_health = 1000
	var hp: float = AshBossRefundService.boss_hp(boss)
	boss.take_damage(50, "burn")
	r.call("_ok", next_wave == 20 and AshBossRefundService.was_hit(boss, hp) and not AshBossRefundService.was_hit(boss, boss.current_health), "P2：返阳逐战重置，首领必须实际损失血甲")
	boss.free()
	gm.free()


static func _test_ash_explosion(r: Node, rd: Node) -> void:
	rd.call("start_brain_run", "ocd", ["cherry_bomb"], "day_frontyard", "normal", 72006)
	rd.call("add_item", "ash_hourglass")
	BuildCombatEngine.reset_wave_counters()
	var gm: SunProbe = SunProbe.new()
	r.get_tree().root.add_child(gm)
	gm.add_to_group("game_manager")
	var boss: DamageProbe = DamageProbe.new()
	boss.current_health = 100000.0
	gm.add_child(boss)
	boss.add_to_group("zombies")
	var corpse: DamageProbe = DamageProbe.new()
	corpse.is_active = false
	corpse.is_boss = false
	gm.add_child(corpse)
	corpse.add_to_group("zombies")
	var bomb: CherryBomb = (load("res://scenes/plants/cherry_bomb.tscn") as PackedScene).instantiate() as CherryBomb
	bomb.setup(r.get_node("/root/DataRegistry").call("get_plant", "cherry_bomb"), 1, 0, 0)
	gm.add_child(bomb)
	bomb.call("_explode")
	r.call("_ok", boss.current_health < 100000.0 and gm.current_sun == 20 and BuildCombatEngine.wave_ash_kills == 0, "P2：真实樱桃命中首领零杀返阳，死亡单位不误计击杀")
	gm.queue_free()
	await r.get_tree().process_frame


static func _test_execute(r: Node, rd: Node) -> void:
	rd.call("start_brotato_run", "night_shroomer", "day_frontyard", "normal", 72003)
	var boss: DamageProbe = DamageProbe.new()
	var amounts: Array[float] = []
	for max_hp: float in [1000.0, 10000.0, 100000.0]:
		boss.set_meta("affix_max_hp", max_hp)
		boss.current_health = max_hp * 0.10
		boss.remove_meta("exec_icd_ms")
		var before: float = boss.current_health
		BuildCombatOffense.try_spore_execute(boss, null)
		amounts.append(before - boss.current_health)
	r.call("_ok", amounts == [65.0, 90.0, 360.0], "P2：菌潮追伤按词缀后初始生命0.9%，最低65、最高360")
	var before: float = boss.current_health
	BuildCombatOffense.try_spore_execute(boss, null)
	var blocked: bool = is_equal_approx(before, boss.current_health)
	BattleClock.advance_ms(1500)
	boss.current_armor_health = 1
	BuildCombatOffense.try_spore_execute(boss, null)
	blocked = blocked and is_equal_approx(before, boss.current_health)
	boss.current_armor_health = 0
	BuildCombatOffense.try_spore_execute(boss, null)
	r.call("_ok", blocked and is_equal_approx(before - boss.current_health, 360.0), "P2：菌潮保留无甲门槛与1.5战斗秒ICD")
	boss.free()


static func _test_chomper(r: Node, rd: Node) -> void:
	rd.call("start_brain_run", "ocd", ["chomper"], "day_frontyard", "normal", 72004)
	var host: Node2D = Node2D.new()
	r.get_tree().root.add_child(host)
	var plant: Chomper = (load("res://scenes/plants/chomper.tscn") as PackedScene).instantiate() as Chomper
	plant.setup(r.get_node("/root/DataRegistry").call("get_plant", "chomper"), 1, 0, 0)
	host.add_child(plant)
	plant.set_process(false)
	var zombie: DamageProbe = DamageProbe.new()
	zombie.is_boss = false
	zombie.current_health = 1000
	host.add_child(zombie)
	plant.call("_chomp", zombie)
	r.call("_ok", is_equal_approx(plant.chew_timer, 42.0), "P2：大嘴花实际吞噬咀嚼42秒")
	zombie.is_boss = true
	zombie.current_health = 10000
	plant.call("_chomp", zombie)
	r.call("_ok", is_equal_approx(plant.chew_timer, 1.8), "P2：大嘴花首领咬伤咀嚼1.8秒")
	host.queue_free()
	await r.get_tree().process_frame


static func _test_events(r: Node, rd: Node) -> void:
	rd.call("start_brain_run", "ocd", ["peashooter"], "day_frontyard", "normal", 72005)
	rd.call("add_item", "tree_wisdom_food")
	var xp: Dictionary = rd.call("add_brain_cells", 100)
	r.call("_ok", int(xp["added"]) == 125, "P2：养料经验实际从35%降至25%")
	rd.call("start_brain_run", "ocd", ["peashooter"], "day_frontyard", "normal", 72005)
	rd.set("gold", 100)
	MapEventService.apply_choice(rd, MapEventService.get_event("gene_mutation"), 0)
	r.call("_ok", int(rd.get("gold")) == 65 and int(rd.get("total_brain_cells")) == 150, "P2：实验室真实支付35G获取150经验")
	rd.set("gold", 0)
	rd.set("run_lives", 4)
	var cells: int = int(rd.get("total_brain_cells"))
	MapEventService.apply_choice(rd, MapEventService.get_event("ancient_grave"), 0)
	r.call("_ok", int(rd.get("gold")) == 75 and int(rd.get("run_lives")) == 3 and int(rd.get("total_brain_cells")) - cells == 85, "P2：古墓献祭一命换75G和85经验")
	rd.set("card_slots", 12)
	var cart: Dictionary = MapEventService.get_event_for_run("lost_cart", rd)
	r.call("_ok", cart["choices"].size() == 2 and cart["choices"][1]["amount"] == 55, "P2：满槽推车合并成唯一55G分支")
	var gold: int = int(rd.get("gold"))
	MapEventService.apply_choice(rd, MapEventService.get_event("lost_cart"), 1)
	r.call("_ok", int(rd.get("gold")) - gold == 55, "P2：原始事件扩槽兜底同样为55G")
	var star: Dictionary = MapEventService.get_event("star_align")
	for success: bool in [true, false]:
		var choice: Dictionary = (star["choices"][1] as Dictionary).duplicate(true)
		choice["chance"] = 1.0 if success else 0.0
		var before: int = int(rd.get("gold"))
		MapEventChainHelper.apply_ext_choice(rd, choice, RunRngService.derive_rng(3, "star"))
		r.call("_ok", int(rd.get("gold")) - before == (30 if success else 35), "P2：五星连线成功/失败实际入账 %s" % success)
	r.call("_ok", is_equal_approx(float(star["choices"][1]["chance"]), 0.40) and star["choices"][0]["gold"] == 35 and star["choices"][0]["cells"] == 80, "P2：五星连线40%概率与稳定35G/80经验")
