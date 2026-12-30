extends RefCounted
class_name AndroidStackScenarios

## A+ v1.0 多植物堆叠血条与统一详情卡 7 个 Android 专项画板场景（零静态 Autoload 引用）

const STACK_SCENARIOS: Array[Dictionary] = [
	{"id": "19_stack_roof_rain", "category": "堆叠血条专项", "title": "暴雨屋顶 · 花盆与向日葵水涝", "ref_note": "复现原图"},
	{"id": "20_stack_three_layers", "category": "堆叠血条专项", "title": "三层受伤 · 身份色与等阶去重", "ref_note": "A+ 核心"},
	{"id": "21_stack_waterpark", "category": "堆叠血条专项", "title": "水上乐园 · 89px紧凑行距", "ref_note": "P0-1"},
	{"id": "22_stack_full_lawn", "category": "堆叠血条专项", "title": "满场高星 · 多层受伤密度", "ref_note": "噪声压测"},
	{"id": "23_stack_detail_edges", "category": "堆叠血条专项", "title": "统一详情卡 · 边缘避让与字号", "ref_note": "P0-2"},
	{"id": "24_stack_multicell", "category": "堆叠血条专项", "title": "多格植物 · 加农炮装填与巨坚果", "ref_note": "P0-3"},
	{"id": "25_stack_tools", "category": "堆叠血条专项", "title": "铲子工具 · 实际目标层高亮", "ref_note": "目标辨识"},
	{"id": "26_stack_triple_critical", "category": "堆叠血条专项", "title": "三层同10% · 橙红蓝独立色相", "ref_note": "色相验证"},
	{"id": "27_stack_hold_pumpkin", "category": "堆叠血条专项", "title": "持南瓜卡 · 克制底弧提示", "ref_note": "防误导"},
	{"id": "28_stack_hold_carrier", "category": "堆叠血条专项", "title": "持花盆卡 · 合法托举底弧", "ref_note": "载体提示"},
]


static func get_scenarios() -> Array[Dictionary]:
	return STACK_SCENARIOS


static func has_id(sid: String) -> bool:
	for s: Dictionary in STACK_SCENARIOS:
		if str(s["id"]) == sid:
			return true
	return false


static func _wait(tree: SceneTree, n: int) -> void:
	for _i: int in range(n):
		await tree.process_frame


static func _spawn_battle(sub_vp: SubViewport, tree: SceneTree, rd: Node, dr: Node, theme_id: String, weather_primary: String, preset: String) -> GameManager:
	var deck: Array[String] = ["sunflower", "peashooter", "flower_pot", "lily_pad", "pumpkin", "winter_melon"]
	rd.call("start_brain_run", "ocd", deck, theme_id, "normal", 202630)
	var gm: GameManager = (load("res://scenes/game.tscn") as PackedScene).instantiate() as GameManager
	sub_vp.add_child(gm)
	await _wait(tree, 3)
	var banner: Node = gm.get_node_or_null("StartBannerOverlay")
	if banner != null:
		banner.queue_free()
	if gm.zombie_spawner != null:
		gm.zombie_spawner.set_process(false)
	if gm.wave_director != null:
		gm.wave_director.set_process(false)
	if preset != "":
		gm.grid_manager.apply_terrain_preset(preset, {})
		if preset == "roof_waterpark":
			gm.grid_manager.set_meta(WaterUnitVisualHelper.WATERPARK_META, true)
			RoofLayoutHelper.sync_grid_cells(gm.grid_manager)
			var wtex := VisualAssets.get_texture("res://assets/backgrounds/lawn_roof_waterpark_day.jpg")
			if wtex != null and gm.background != null:
				gm.background.texture = wtex
				MobileBattleFraming.refresh_background_texture(gm.background)
		elif preset == "roof":
			var rtex := VisualAssets.get_texture("res://assets/backgrounds/lawn_roof_day.jpg")
			if rtex != null and gm.background != null:
				gm.background.texture = rtex
				MobileBattleFraming.refresh_background_texture(gm.background)
	if gm.environment_controller != null and weather_primary != "":
		gm.environment_controller.apply_hazard({"primary": weather_primary, "overlay": "fog" if weather_primary == "rain" else "none", "time_of_day": "day"}, gm)
	gm.current_sun = 125
	EventBus.sun_changed.emit(125, 0)
	HudLayoutHelper.apply_top_bar_layout(gm.hud)
	return gm


static func _put(gm: GameManager, dr: Node, pid: String, row: int, col: int, star: int = 1, hp_ratio: float = 1.0, eco: String = "") -> PlantBase:
	var pd: PlantData = dr.call("get_plant", pid) as PlantData
	var path: String = "res://scenes/plants/%s.tscn" % pid
	if pd == null or not ResourceLoader.exists(path):
		return null
	var p: PlantBase = (load(path) as PackedScene).instantiate() as PlantBase
	if pid in ["cob_cannon", "giant_wallnut", "winter_melon"]:
		p.set_meta("bypass_upgrade_req", true)
	p.setup(pd, star, gm.grid_manager.get_terrain_at(row, col), 0)
	if gm.grid_manager.place_plant(p, row, col):
		gm.add_child(p)
		p.set_process(false)
		if eco != "":
			p.set_eco_status(eco)
		if hp_ratio < 0.999:
			p.current_health = maxf(1.0, p.max_effective_health * hp_ratio)
			p.refresh_damage_visuals(false)
			p.set_meta("_hp_bar_idle_t", 0.0)
		p._update_health_bar()
		var c := gm.grid_manager.get_cell(row, col)
		if c != null:
			CellStackPlate.sync_cell(c)
		return p
	p.queue_free()
	return null


static func run_scenario(sid: String, sub_vp: SubViewport, tree: SceneTree, rd: Node, dr: Node) -> Dictionary:
	match sid:
		"19_stack_roof_rain":
			var gm := await _spawn_battle(sub_vp, tree, rd, dr, "day_frontyard", "rain", "")
			var pot1 := _put(gm, dr, "flower_pot", 3, 1, 1, 1.0)
			var sun1 := _put(gm, dr, "sunflower", 3, 1, 2, 0.91, "waterlogged")
			_put(gm, dr, "flower_pot", 3, 2, 1, 1.0)
			_put(gm, dr, "plantern", 3, 2, 2, 1.0)
			_put(gm, dr, "sunflower", 2, 1, 2, 1.0)
			_put(gm, dr, "puff_shroom", 1, 2, 1, 1.0)
			_put(gm, dr, "fume_shroom", 2, 3, 1, 1.0)
			var dc := CellPlantDetailCard.get_or_create(gm.hud, gm)
			dc.show_for_cell(gm, gm.grid_manager.get_cell(3, 1), true, gm.grid_manager.grid_to_world(3, 1))
			if pot1 != null and sun1 != null:
				CellStackPlate.sync_cell(gm.grid_manager.get_cell(3, 1))
			await _wait(tree, 6)
		"20_stack_three_layers":
			var gm := await _spawn_battle(sub_vp, tree, rd, dr, "day_frontyard", "", "")
			# 仅南瓜头受伤
			_put(gm, dr, "flower_pot", 1, 2, 2, 1.0)
			_put(gm, dr, "peashooter", 1, 2, 3, 1.0)
			_put(gm, dr, "pumpkin", 1, 2, 2, 0.62)
			# 三层同时受伤（琥珀+绿+青蓝）
			_put(gm, dr, "flower_pot", 2, 2, 1, 0.72)
			_put(gm, dr, "winter_melon", 2, 2, 4, 0.55)
			_put(gm, dr, "pumpkin", 2, 2, 3, 0.42)
			# 载体10%濒危（左端青蓝+珊瑚红警示）
			_put(gm, dr, "flower_pot", 3, 2, 4, 0.10)
			var s_low := _put(gm, dr, "sunflower", 3, 2, 1, 1.0)
			if s_low != null:
				s_low.set_meta("minimalist_stacks", 2)
				s_low.refresh_tier_badges()
			_put(gm, dr, "pumpkin", 3, 2, 2, 1.0)
			# 睡莲+催化液详情卡
			gm.grid_manager.get_cell(2, 4).set_terrain_type(TerrainRule.TerrainType.WATER)
			_put(gm, dr, "lily_pad", 2, 4, 4, 0.80)
			var p_cat := _put(gm, dr, "peashooter", 2, 4, 2, 0.25, "waterlogged")
			if p_cat != null:
				p_cat.set_meta(LawnPotionPlantFx.META_POISONED, IZombiePotionCatalog.CATALYST)
				p_cat.set_meta(LawnPotionPlantFx.META_CATALYST_END_MS, BattleClock.now_ms() + 3600)
			_put(gm, dr, "pumpkin", 2, 4, 2, 0.14)
			var dc := CellPlantDetailCard.get_or_create(gm.hud, gm)
			dc.show_for_cell(gm, gm.grid_manager.get_cell(2, 4), true)
			await _wait(tree, 6)
		"21_stack_waterpark":
			var gm := await _spawn_battle(sub_vp, tree, rd, dr, "day_frontyard", "", "roof_waterpark")
			for col: int in range(0, 6):
				_put(gm, dr, "lily_pad", 3, col, 2, 0.45 if col % 2 == 0 else 0.12)
				_put(gm, dr, "peashooter", 3, col, 3, 0.65)
				_put(gm, dr, "pumpkin", 3, col, 2, 0.30)
				_put(gm, dr, "flower_pot", 4, col, 2, 0.70)
				_put(gm, dr, "sunflower", 4, col, 4, 0.85)
				_put(gm, dr, "pumpkin", 4, col, 2, 0.50)
			await _wait(tree, 6)
		"22_stack_full_lawn":
			var gm := await _spawn_battle(sub_vp, tree, rd, dr, "day_frontyard", "rain", "roof")
			for r: int in range(5):
				for c: int in range(6):
					var is_front := c >= 4
					_put(gm, dr, "flower_pot", r, c, 2, 0.14 if (r == 2 and c == 5) else (0.78 if (r + c) % 2 == 0 else 1.0))
					_put(gm, dr, "winter_melon" if c < 3 else ("sunflower" if c == 3 else "tall_nut"), r, c, 3 if c < 4 else 2, 0.32 if (r + c) % 3 == 0 else 0.85)
					if is_front or (r % 2 == 0):
						_put(gm, dr, "pumpkin", r, c, 2, 0.28 if is_front else 0.72)
			# 让轻伤层停伤 3.5s 展示淡化效果
			for r2: int in range(0, 2):
				for c2: int in range(0, 3):
					var cell := gm.grid_manager.get_cell(r2, c2)
					if cell != null:
						for layer: Dictionary in CellStackLayoutHelper.collect_cell_layers(cell, false):
							var pl := layer["plant"] as Node
							pl.set_meta("_hp_bar_idle_t", 4.0)
						CellStackPlate.sync_cell(cell)
			await _wait(tree, 6)
		"23_stack_detail_edges":
			var gm := await _spawn_battle(sub_vp, tree, rd, dr, "day_frontyard", "", "")
			_put(gm, dr, "flower_pot", 0, 0, 4, 0.12)
			_put(gm, dr, "sunflower", 0, 0, 2, 0.32, "chilled")
			_put(gm, dr, "pumpkin", 0, 0, 3, 0.65)
			var dc := CellPlantDetailCard.get_or_create(gm.hud, gm)
			dc.show_for_cell(gm, gm.grid_manager.get_cell(0, 0), true, gm.grid_manager.grid_to_world(0, 0))
			# 也放置第 5 路右侧对照
			_put(gm, dr, "flower_pot", 4, 8, 1, 0.50)
			_put(gm, dr, "peashooter", 4, 8, 3, 0.20)
			await _wait(tree, 6)
		"24_stack_multicell":
			var gm := await _spawn_battle(sub_vp, tree, rd, dr, "day_frontyard", "", "")
			_put(gm, dr, "flower_pot", 2, 2, 2, 0.45)
			_put(gm, dr, "flower_pot", 2, 3, 2, 0.13)
			var cob := _put(gm, dr, "cob_cannon", 2, 2, 3, 0.72) as CobCannon
			if cob != null:
				cob._reload_bar.visible = true
				cob._reload_bar.value = 55.0
			_put(gm, dr, "flower_pot", 4, 2, 2, 0.30)
			_put(gm, dr, "flower_pot", 4, 3, 2, 0.80)
			_put(gm, dr, "giant_wallnut", 4, 2, 4, 0.66)
			var dc := CellPlantDetailCard.get_or_create(gm.hud, gm)
			dc.show_for_cell(gm, gm.grid_manager.get_cell(2, 3), true)
			await _wait(tree, 6)
		"25_stack_tools":
			var gm := await _spawn_battle(sub_vp, tree, rd, dr, "day_frontyard", "", "")
			_put(gm, dr, "flower_pot", 2, 3, 2, 0.40)
			_put(gm, dr, "sunflower", 2, 3, 3, 0.60)
			_put(gm, dr, "pumpkin", 2, 3, 2, 0.80)
			gm.set_shovel_mode(true)
			gm.hud.set_shovel_active(true)
			var ic := gm.placement_preview._inspect_ctrl
			var sh_name := ic.sync_tool_highlight(gm, true, false, false, true, Vector2i(3, 2))
			gm.placement_preview.set_process(false)
			gm.placement_preview._refund_label.text = "铲除：%s +25☀" % sh_name
			gm.placement_preview._refund_label.position = gm.grid_manager.grid_to_world(2, 3) + Vector2(-56.0, -76.0)
			gm.placement_preview._refund_label.visible = true
			await _wait(tree, 6)
		"26_stack_triple_critical":
			var gm := await _spawn_battle(sub_vp, tree, rd, dr, "day_frontyard", "", "")
			for c_i: int in [1, 2, 3]:
				_put(gm, dr, "flower_pot", 1, c_i, 2, 0.10)
				_put(gm, dr, "peashooter" if c_i != 2 else "winter_melon", 1, c_i, c_i + 1, 0.10)
				_put(gm, dr, "pumpkin", 1, c_i, 3, 0.10)
			gm.grid_manager.get_cell(2, 2).set_terrain_type(TerrainRule.TerrainType.WATER)
			_put(gm, dr, "lily_pad", 2, 2, 3, 0.25)
			_put(gm, dr, "peashooter", 2, 2, 2, 1.0)
			_put(gm, dr, "flower_pot", 3, 2, 1, 0.12)
			_put(gm, dr, "pumpkin", 3, 3, 2, 0.50)
			_put(gm, dr, "peashooter", 4, 2, 4, 0.65)
			await _wait(tree, 6)
		"27_stack_hold_pumpkin":
			var gm := await _spawn_battle(sub_vp, tree, rd, dr, "day_frontyard", "", "")
			_put(gm, dr, "peashooter", 1, 2, 3, 1.0)
			_put(gm, dr, "peashooter", 2, 2, 2, 0.22)
			_put(gm, dr, "peashooter", 3, 2, 2, 0.90)
			_put(gm, dr, "pumpkin", 3, 2, 2, 0.35)
			_put(gm, dr, "sunflower", 2, 3, 2, 0.80)
			var pk_pd: PlantData = dr.call("get_plant", "pumpkin") as PlantData
			gm.placement_preview._active_plant = pk_pd
			gm.placement_preview._hover_in_grid = true
			gm.placement_preview._hover_grid = Vector2i(2, 1)
			gm.placement_preview._hover_world = gm.grid_manager.grid_to_world(1, 2)
			gm.placement_preview._hover_valid = true
			gm.placement_preview.set_process(false)
			gm.placement_preview.queue_redraw()
			await _wait(tree, 6)
		"28_stack_hold_carrier":
			var gm := await _spawn_battle(sub_vp, tree, rd, dr, "day_frontyard", "", "")
			_put(gm, dr, "peashooter", 1, 2, 3, 0.90)
			_put(gm, dr, "peashooter", 2, 2, 2, 0.20)
			_put(gm, dr, "flower_pot", 3, 2, 1, 0.70)
			_put(gm, dr, "peashooter", 3, 2, 2, 0.85)
			var pot_pd: PlantData = dr.call("get_plant", "flower_pot") as PlantData
			gm.placement_preview._active_plant = pot_pd
			gm.placement_preview._hover_in_grid = true
			gm.placement_preview._hover_grid = Vector2i(2, 1)
			gm.placement_preview._hover_world = gm.grid_manager.grid_to_world(1, 2)
			gm.placement_preview._hover_valid = true
			gm.placement_preview.set_process(false)
			gm.placement_preview.queue_redraw()
			await _wait(tree, 6)
	return {"skip_world": true}
