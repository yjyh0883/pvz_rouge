extends RefCounted
class_name VisualHudPotionPolishSuite

## 画面/HUD/毒药重构验收套件（VHP-1 ~ VHP-6）


static func run(r: Node) -> void:
	print("\n--- [VisualHudPotionPolish] 画面/HUD/毒药视觉重构回归 ---")
	await _test_vhp1_potion_svgs_and_plant_fx(r)
	await _test_vhp2_potion_lab_note(r)
	await _test_vhp3_tool_docks_and_mobile_bank(r)
	await _test_vhp4_card_price_isolation(r)
	await _test_vhp5_terrain_hint_plaque(r)
	await _test_vhp6_wave_counter_and_focus_icon(r)
	PlatformProfile.reset_override()
	r.get_node("/root/RunData").reset_run()
	await r.get_tree().process_frame


static func _test_vhp1_potion_svgs_and_plant_fx(r: Node) -> void:
	var tree: SceneTree = r.get_tree()
	var svgs_ok: bool = true
	for pid: String in LawnPotionService.POTION_IDS:
		var tx: Texture2D = LawnPotionVisual.get_bottle_texture(pid)
		svgs_ok = svgs_ok and tx != null and tx.get_width() > 0

	var dr: Node = r.get_node("/root/DataRegistry")
	var pd: PlantData = dr.call("get_plant", "peashooter") as PlantData
	var pea_ps: PackedScene = load("res://scenes/plants/peashooter.tscn") as PackedScene
	var fx_ok: bool = pea_ps != null and pd != null
	for pid: String in LawnPotionService.POTION_IDS:
		var p: PlantBase = pea_ps.instantiate() as PlantBase
		p.setup(pd, 1, TerrainRule.TerrainType.GRASS, 0)
		tree.root.add_child(p)
		await tree.process_frame
		p.set_meta(LawnPotionPlantFx.META_POISONED, pid)
		LawnPotionPlantFx.apply_absorbed_effect(p, pid)
		var vis: Node = p.get_node_or_null(LawnPotionPlantVisual.NODE_NAME)
		var has_factor: bool = p.tint_comp.has_factor("lawn_potion")
		var st_txt: String = LawnPotionPlantFx.get_plant_potion_status_text(p)
		var fcol: Color = p.tint_comp.get_factor("lawn_potion")
		var subtle_ok: bool = fcol.r <= 1.20 and fcol.g <= 1.15 and fcol.b <= 1.15
		fx_ok = fx_ok and vis != null and vis.get_node_or_null("BaseStain") != null and has_factor and subtle_ok and st_txt != ""
		p.queue_free()
		await tree.process_frame
	_ok(r, svgs_ok and fx_ok, "VHP-1: 四款邪恶药瓶贴图加载正常，吸收后挂接分层负面视觉且保持轻度偏色与实时状态文案", "svgs=%s fx=%s" % [str(svgs_ok), str(fx_ok)])


static func _test_vhp2_potion_lab_note(r: Node) -> void:
	var tree: SceneTree = r.get_tree()
	PlatformProfile.set_mobile_preview(true)
	var hud: HUD = (load("res://scenes/ui/hud.tscn") as PackedScene).instantiate() as HUD
	tree.root.add_child(hud)
	await tree.process_frame
	var card: PanelContainer = LawnPotionUiHelper.show_potion_note(hud, IZombiePotionCatalog.CATALYST, false)
	await tree.process_frame
	var open_ok: bool = card != null and is_instance_valid(card) and hud.get_node_or_null(LawnPotionUiHelper.NOTE_NAME) != null and card.find_child("AutoDismissBar", true, false) != null
	LawnPotionUiHelper.dismiss_potion_note(hud)
	await tree.process_frame
	var closed_ok: bool = hud.get_node_or_null(LawnPotionUiHelper.NOTE_NAME) == null
	hud.queue_free()
	await tree.process_frame
	PlatformProfile.reset_override()
	_ok(r, open_ok and closed_ok, "VHP-2: 僵尸实验便签可正常打开（含倒计时条）与关闭释放", "open=%s closed=%s" % [str(open_ok), str(closed_ok)])


static func _test_vhp3_tool_docks_and_mobile_bank(r: Node) -> void:
	var tree: SceneTree = r.get_tree()
	var rd: Node = r.get_node("/root/RunData")
	PlatformProfile.set_mobile_preview(true)
	PlatformProfile.set_safe_margins_override(0.0, 0.0, 0.0, 0.0)
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut", "snow_pea"], "day_frontyard", "normal", 5501)
	var gm: GameManager = await r.call("_spawn_game") as GameManager
	var docks_empty: bool = false
	var bank_oak_ok: bool = false
	var desk_empty: bool = false
	if gm != null:
		var hud: HUD = gm.hud as HUD
		await tree.process_frame
		var l_dock: Panel = hud.get_node_or_null("MobileToolDockLeft") as Panel
		var r_dock: Panel = hud.get_node_or_null("MobileToolDockRight") as Panel
		docks_empty = l_dock != null and r_dock != null \
			and (l_dock.get_theme_stylebox("panel") is StyleBoxEmpty) \
			and (r_dock.get_theme_stylebox("panel") is StyleBoxEmpty)
		var seed_dock: Panel = hud.get_node_or_null("MobileSeedDock") as Panel
		var sb: StyleBoxFlat = seed_dock.get_theme_stylebox("panel") as StyleBoxFlat if seed_dock != null else null
		bank_oak_ok = seed_dock != null and seed_dock.size.y < 300.0 and sb != null and sb.border_width_left >= 4
		var heart := hud.lives_panel.get_node_or_null("HeartIcon") as Control
		var threshold := hud.lives_panel.get_node_or_null("BossThresholdLabel") as Label
		var panel_rect := hud.lives_panel.get_global_rect()
		var life_ok := heart != null and threshold != null and heart.size.x >= 36.0 and panel_rect.encloses(heart.get_global_rect()) and panel_rect.encloses(threshold.get_global_rect()) and not heart.get_global_rect().intersects(threshold.get_global_rect()) and not hud.lives_label.get_global_rect().intersects(threshold.get_global_rect())
		_ok(r, life_ok, "VHP-3B: mobile life icon and threshold readable in disjoint row bounds")
		PlatformProfile.set_mobile_preview(false)
		HudLayoutHelper.apply_top_bar_layout(hud)
		await tree.process_frame
		var d_dock: Panel = hud.get_node_or_null("DesktopToolDockBg") as Panel
		desk_empty = d_dock != null and d_dock.visible and (d_dock.get_theme_stylebox("panel") is StyleBoxEmpty)
		await r.call("_free_game", gm)
	PlatformProfile.reset_override()
	_ok(r, docks_empty and bank_oak_ok and desk_empty, "VHP-3: 双端工具栏外围多余框线已移除，移动端卡槽采用一体橡木厚边框", "mob_empty=%s bank=%s desk_empty=%s" % [str(docks_empty), str(bank_oak_ok), str(desk_empty)])


static func _test_vhp4_card_price_isolation(r: Node) -> void:
	var tree: SceneTree = r.get_tree()
	var card: PlantCard = (load("res://scenes/ui/plant_card.tscn") as PackedScene).instantiate() as PlantCard
	tree.root.add_child(card)
	await tree.process_frame
	var dr: Node = r.get_node("/root/DataRegistry")
	card.set_plant_data(dr.call("get_plant", "peashooter") as PlantData, 1, 0, 0)
	card.apply_card_width(106.0, 64.0)
	card.set_affordable(false)
	var bg: Pvz2CardBackdrop = card.get_node_or_null("MobileCardBg") as Pvz2CardBackdrop
	var por: TextureRect = card.get_node_or_null("MobilePortrait") as TextureRect
	var col: Color = card.cost_label.get_theme_color("font_color")
	var ok_unaff: bool = card.modulate == Color.WHITE and bg != null and bg.is_dimmed and por != null and por.modulate.r < 0.70 and col.r > 0.85 and col.g < 0.25
	card.set_affordable(true)
	var ok_aff: bool = bg != null and (not bg.is_dimmed) and por != null and por.modulate == Color.WHITE
	card.queue_free()
	await tree.process_frame
	_ok(r, ok_unaff and ok_aff, "VHP-4: 不可买种子包仅压暗插画窗，价格牌保持明亮且亮朱红高对比", "unaff=%s aff=%s" % [str(ok_unaff), str(ok_aff)])


static func _test_vhp5_terrain_hint_plaque(r: Node) -> void:
	var tree: SceneTree = r.get_tree()
	PlatformProfile.set_mobile_preview(true)
	var no_glyph: bool = true
	for t: int in [TerrainRule.TerrainType.POWER_TILE, TerrainRule.TerrainType.SUN_TILE, TerrainRule.TerrainType.LAVA_TILE, TerrainRule.TerrainType.ICE]:
		var m: Dictionary = TerrainRule.get_terrain_meta(t)
		if "☀" in str(m.get("brief", "")):
			no_glyph = false
	var meta: Dictionary = TerrainRule.get_terrain_meta(TerrainRule.TerrainType.SUN_TILE)
	var card: PanelContainer = TerrainHintCardHelper.build_card(TerrainRule.TerrainType.SUN_TILE, meta, false, TerrainHintPanel.MOBILE_PANEL_WIDTH, func(_c: PanelContainer) -> void: pass)
	tree.root.add_child(card)
	await tree.process_frame
	var close_btn: Button = card.find_child("CloseBtn", true, false) as Button
	var bar: ColorRect = card.find_child("AutoDismissBar", true, false) as ColorRect
	var ok_plaque: bool = close_btn != null and close_btn.size.x <= 48.0 and bar != null and no_glyph
	card.queue_free()
	await tree.process_frame
	PlatformProfile.reset_override()
	_ok(r, ok_plaque, "VHP-5: 地形提示牌改为橡木便签（右上圆×/底部进度条/无发黑☀字符）", "close=%s bar=%s noglyph=%s" % [str(close_btn != null), str(bar != null), str(no_glyph)])


static func _test_vhp6_wave_counter_and_focus_icon(r: Node) -> void:
	var tree: SceneTree = r.get_tree()
	var wm: PvzWaveMeter = PvzWaveMeter.new()
	tree.root.add_child(wm)
	await tree.process_frame
	wm.set_wave_info(2, 5)
	var badge: Label = wm.find_child(PvzWaveCountHelper.BADGE_NAME, true, false) as Label
	var wm_ok: bool = (not wm._wave_label.visible) and badge != null and badge.visible and badge.text == "2/5波"
	wm.set_wave_info(12, 12)
	await tree.process_frame
	var desktop_before := badge.size
	PlatformProfile.set_mobile_preview(true)
	wm.set_mobile_top_mode(true); wm.set_wave_info(12, 12)
	await tree.process_frame
	var mobile_ok := not badge.visible and wm._bar_holder.visible and wm._progress_bar.visible and wm._zombie_head.visible
	PlatformProfile.set_mobile_preview(false)
	wm.set_mobile_top_mode(false)
	await tree.process_frame
	await tree.process_frame
	var desktop_ok := badge.visible and badge.get_theme_font_size("font_size") == 11 and badge.size == desktop_before
	_ok(r, mobile_ok and desktop_ok, "VHP-6B: mobile redundant wave badge hidden; track visible and desktop restored", "mobile=%s desktop=%s size=%s" % [str(mobile_ok), str(desktop_ok), str(badge.size)])
	PlatformProfile.reset_override()
	wm.queue_free()
	await tree.process_frame
	var focus_tex: Texture2D = VisualAssets.get_texture(TacticalHudBar.FOCUS_ICON_PATH)
	var ico_ok: bool = focus_tex != null and ("icon_focus_fire" in TacticalHudBar.FOCUS_ICON_PATH)
	_ok(r, wm_ok and ico_ok, "VHP-6: 波次角标独立显示且不打破BOSSBAR-D契约，集火采用全新准星图标", "wm=%s ico=%s" % [str(wm_ok), str(ico_ok)])


static func _ok(r: Node, cond: bool, label: String, detail: String = "") -> void:
	if r.has_method("_ok"):
		r.call("_ok", cond, label, detail)
