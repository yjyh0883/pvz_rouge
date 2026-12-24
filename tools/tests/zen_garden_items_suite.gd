extends RefCounted

## 禅境花园道具专项自动化验收（绿色水壶 / 园丁手推车；ZG-1..ZG-4）

const NEW_IDS: Array[String] = [
	"zen_watering_can",
	"zen_wheelbarrow",
]


static func _ok(r: Node, cond: bool, name: String, extra: String = "") -> void:
	r.call("_ok", cond, name, extra)


static func _spawn_gm(r: Node) -> GameManager:
	var ps: PackedScene = load("res://scenes/game.tscn") as PackedScene
	var gm: GameManager = ps.instantiate() as GameManager
	r.add_child(gm)
	await r.get_tree().process_frame
	await r.get_tree().process_frame
	if gm.zombie_spawner != null:
		gm.zombie_spawner.wave_active = false
		gm.zombie_spawner.is_spawning = false
	return gm


static func _spawn_plant(gm: Node, pid: String, row: int, col: int) -> PlantBase:
	var dr: Node = gm.get_tree().root.get_node_or_null("DataRegistry")
	var pd: PlantData = dr.call("get_plant", pid) as PlantData
	var ps: PackedScene = load("res://scenes/plants/%s.tscn" % pid) as PackedScene
	var p: PlantBase = ps.instantiate() as PlantBase
	var cell: Cell = gm.grid_manager.get_cell(row, col)
	p.setup(pd, 1, cell.terrain_type if cell != null else 0, 0)
	gm.grid_manager.place_plant(p, row, col)
	gm.add_child(p)
	return p


static func _cleanup_gm(r: Node, gm: Node) -> void:
	if gm != null and is_instance_valid(gm):
		gm.queue_free()
	var rd: Node = r.get_node("/root/RunData")
	rd.call("reset_run")
	BuildCombatEngine.reset_wave_counters()
	await r.get_tree().process_frame
	await r.get_tree().process_frame


static func run(r: Node) -> void:
	print("\n---------- ZG. 禅境花园道具 (绿色水壶/园丁手推车) ----------")
	await _test_zg1_resources(r)
	await _test_zg2_green_watering_can(r)
	await _test_zg3_wheelbarrow(r)
	await _test_zg4_hud(r)


static func _test_zg1_resources(r: Node) -> void:
	var dr: Node = r.get_node("/root/DataRegistry")
	var ok_all := true
	var detail := ""
	for iid in NEW_IDS:
		var it: ItemData = dr.call("get_item", iid) as ItemData
		if it == null or it.price <= 0 or it.stat_mods.is_empty() or it.synergy_tags.size() != 2:
			ok_all = false; detail += "bad:%s " % iid; continue
		for st in it.synergy_tags:
			if not StatPipeline.TAG_NAMES.has(st):
				ok_all = false; detail += "tag:%s/%s " % [iid, st]
		var tex: Texture2D = VisualAssets.get_texture(it.icon_path)
		if not ResourceLoader.exists(it.icon_path) or tex == null:
			ok_all = false; detail += "icon:%s " % iid
		if PowerCurseItemEffects.is_pool_excluded(it) or not PostBattleLootHelper.is_unique_item(iid):
			ok_all = false; detail += "pool/uniq:%s " % iid
	_ok(r, ok_all, "ZG-1: 绿色水壶/园丁手推车资源字段/2标签/图标/唯一性/池子可见合法", detail)
	await r.get_tree().process_frame


static func _test_zg2_green_watering_can(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 9401)
	BuildCombatEngine.reset_wave_counters()
	var gm: GameManager = await _spawn_gm(r)
	var zt: ZenToolController = gm.zen_tool_controller
	var no_tool_ok := zt != null and not zt.has_tool("water")
	rd.call("add_item", "zen_watering_can")
	var green_state_ok := (
		zt != null
		and zt.has_tool("water")
		and (not zt.is_golden_can())
		and zt.get_water_target_cells(Vector2i(3, 2)).size() == 1
	)
	var nut := _spawn_plant(gm, "wallnut", 2, 3)
	var max_hp := nut.max_effective_health
	nut.current_health = max_hp * 0.5
	gm.game_state = GameManager.GameState.PLAYING
	zt.toggle_tool("water")
	var res1 := zt.apply_tool_at(Vector2i(3, 2))
	var green_use_ok := (
		bool(res1.get("ok", false))
		and absf(nut.current_health - max_hp * 0.78) <= 1.0
		and is_equal_approx(float(zt.max_cds["water"]), ZenToolController.WATER_CD)
	)
	rd.call("add_item", "gold_watering_can")
	zt.cds["water"] = 0.0
	nut.current_health = max_hp * 0.5
	zt.toggle_tool("water")
	var res2 := zt.apply_tool_at(Vector2i(3, 2))
	var synergy_ok := (
		bool(res2.get("ok", false))
		and is_equal_approx(float(zt.max_cds["water"]), ZenToolController.WATER_CD * 0.85 * 0.85)
		and zt.get_water_target_cells(Vector2i(3, 2)).size() == 4
	)
	_ok(r, no_tool_ok and green_state_ok and green_use_ok and synergy_ok,
		"ZG-2: 绿色水壶单格28%回血8s冷却，与黄金水壶同持再-15%冷却且范围2×2",
		"no=%s gs=%s gu=%s(hp=%.1f/%.1f,cd=%.2f) syn=%s(cd=%.2f)" % [
			str(no_tool_ok), str(green_state_ok), str(green_use_ok), nut.current_health, max_hp, float(zt.max_cds["water"]), str(synergy_ok), float(zt.max_cds["water"])
		])
	await _cleanup_gm(r, gm)


static func _test_zg3_wheelbarrow(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 9402)
	BuildCombatEngine.reset_wave_counters()
	var base_cd := BrainTraitService.get_glove_cd(rd)
	rd.call("add_item", "zen_wheelbarrow")
	var cd_ok := is_equal_approx(BrainTraitService.get_glove_cd(rd), base_cd * 0.7)
	var gm: GameManager = await _spawn_gm(r)
	var nut := _spawn_plant(gm, "wallnut", 1, 1)
	var max_hp := nut.max_effective_health
	nut.current_health = max_hp * 0.4
	TacticalSkillHelper.handle_glove_click(gm.tactical_controller, Vector2i(1, 1))
	TacticalSkillHelper.handle_glove_click(gm.tactical_controller, Vector2i(2, 1))
	var moved_ok := gm.grid_manager.get_plant_at(1, 2) == nut
	var heal_ok := absf(nut.current_health - max_hp * 0.6) <= 1.0
	var tc_cd_ok := is_equal_approx(gm.tactical_controller.glove_cd, base_cd * 0.7)
	_ok(r, cd_ok and moved_ok and heal_ok and tc_cd_ok,
		"ZG-3: 园丁手推车手套冷却-30%且移位落地回血20%",
		"cd=%s moved=%s heal=%s(%.1f/%.1f) tccd=%s(%.2f/%.2f)" % [
			str(cd_ok), str(moved_ok), str(heal_ok), nut.current_health, max_hp, str(tc_cd_ok), gm.tactical_controller.glove_cd, base_cd * 0.7
		])
	await _cleanup_gm(r, gm)


static func _test_zg4_hud(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 9403)
	BuildCombatEngine.reset_wave_counters()
	var gm: GameManager = await _spawn_gm(r)
	var zb: ZenToolHudBar = gm.hud.get("zen_bar") as ZenToolHudBar
	var water_slot: Dictionary = zb.get("_slots")["water"] if zb != null else {}
	var btn: Button = water_slot.get("btn", null) as Button
	var lbl: Label = water_slot.get("title", null) as Label
	var hidden_before := btn != null and not btn.visible
	rd.call("add_item", "zen_watering_can")
	if zb != null:
		zb.refresh_hotkey_labels()
	var shown_after := btn != null and btn.visible
	var txt: String = lbl.text if lbl != null else ""
	var label_ok := ("水壶" in txt) and (not ("金壶" in txt))
	_ok(r, hidden_before and shown_after and label_ok,
		"ZG-4: ZenToolHudBar绿色水壶显隐切换与标题文案正常",
		"hid=%s sh=%s txt=%s" % [str(hidden_before), str(shown_after), txt])
	await _cleanup_gm(r, gm)
