extends RefCounted
class_name LawnPotionUiHelper

## Lawn potion inspect note UI helper (delegates world hover danger visuals to LawnPotionHoverHelper).

const NOTE_NAME: String = "PotionLabNote"
const NOTE_AUTO_DISMISS_SEC: float = 6.0
const NOTE_RELEASE_DISMISS_SEC: float = 5.0
const HOVER_WARN_TEXT: Dictionary = LawnPotionHoverHelper.HOVER_WARN_TEXT

const PLANT_COST_TEXT: Dictionary = {
	IZombiePotionCatalog.RAGE: "4s攻速+25%，后永久-20%，每秒掉3%血",
	IZombiePotionCatalog.GEL: "获生命护盾，攻速-30% 装填+25%，禁移位",
	IZombiePotionCatalog.CLOAK: "免远程4s，永久伤-20%，射程减半",
	IZombiePotionCatalog.CATALYST: "返30%实付阳（0费不返），5s自爆伤邻25%血",
}

const ZOMBIE_THREAT_TEXT: Dictionary = {
	IZombiePotionCatalog.RAGE: "移速+30% 啃咬+40%（5s），后疲劳2s",
	IZombiePotionCatalog.GEL: "获25%折算血盾，清冰控，盾不可磁吸",
	IZombiePotionCatalog.CLOAK: "隐身2.8s（Boss≤2s），啃咬显形",
	IZombiePotionCatalog.CATALYST: "移速+25%（6s），死炸上下22%血（防半伤）",
}


static func draw_potion_hover_warning(canvas: CanvasItem, grid: GridManager, hover_grid: Vector2i, hover_world: Vector2, pulse_t: float, pd: PlantData = null) -> Array[Vector2i]:
	return LawnPotionHoverHelper.draw_potion_hover_warning(canvas, grid, hover_grid, hover_world, pulse_t, pd)


static func dismiss_potion_note(hud: Node) -> void:
	if hud == null or not is_instance_valid(hud):
		return
	var old: Node = hud.get_node_or_null(NOTE_NAME)
	if old != null and is_instance_valid(old) and not old.is_queued_for_deletion():
		var tw_v: Variant = old.get_meta("auto_tw") if old.has_meta("auto_tw") else null
		if tw_v is Tween and (tw_v as Tween).is_valid():
			(tw_v as Tween).kill()
		if old.get_parent() == hud:
			hud.remove_child(old)
		old.queue_free()
	BattleHintLaneHelper.sync(hud)


static func show_potion_note(
	hud: Node,
	potion_id: String,
	is_puddle: bool = false,
	terrain_type: int = TerrainRule.TerrainType.GRASS,
	hold_open: bool = false
) -> PanelContainer:
	if hud == null or not is_instance_valid(hud) or potion_id == "":
		return null
	dismiss_potion_note(hud)
	CellInspectController.dismiss_plant_card_in_hud(hud)
	var thp: Node = hud.get("terrain_hint_panel") as Node
	if thp != null and thp.has_method("hide_inspect_card"):
		thp.call("hide_inspect_card")
	var offer: Dictionary = IZombiePotionCatalog.get_offer(potion_id)
	if offer.is_empty():
		return null
	var mobile: bool = PlatformProfile.is_mobile()
	var lane_rect: Rect2 = BattleHintLaneHelper.get_lane_rect(hud)
	var w: float = lane_rect.size.x
	var card: PanelContainer = _build_note_card(potion_id, offer, is_puddle, terrain_type, w, mobile, func() -> void: dismiss_potion_note(hud))
	card.name = NOTE_NAME
	card.position = lane_rect.position
	card.modulate.a = 0.0
	card.set_meta("_hold_open", hold_open)
	hud.add_child(card)
	BattleHintLaneHelper.sync(hud)
	if hold_open:
		var bar: ColorRect = card.find_child("AutoDismissBar", true, false) as ColorRect
		if bar != null:
			bar.pivot_offset = Vector2.ZERO
			bar.scale = Vector2.ONE
		var ftw: Tween = card.create_tween()
		ftw.set_ignore_time_scale(true)
		ftw.tween_property(card, "modulate:a", 1.0, 0.14)
		card.set_meta("auto_tw", ftw)
	else:
		_start_dismiss_tween(hud, card, NOTE_AUTO_DISMISS_SEC, true)
	return card


static func release_potion_note(hud: Node, auto_hide_delay: float = NOTE_RELEASE_DISMISS_SEC) -> void:
	if hud == null or not is_instance_valid(hud):
		return
	var card: PanelContainer = hud.get_node_or_null(NOTE_NAME) as PanelContainer
	if card == null or not is_instance_valid(card) or card.is_queued_for_deletion():
		return
	card.set_meta("_hold_open", false)
	_start_dismiss_tween(hud, card, maxf(0.1, auto_hide_delay), false)


static func _start_dismiss_tween(hud: Node, card: PanelContainer, hold_sec: float, fade_in: bool) -> void:
	var old_tw: Variant = card.get_meta("auto_tw") if card.has_meta("auto_tw") else null
	if old_tw is Tween and (old_tw as Tween).is_valid():
		(old_tw as Tween).kill()
	var tw: Tween = card.create_tween()
	tw.set_ignore_time_scale(true)
	if fade_in:
		tw.tween_property(card, "modulate:a", 1.0, 0.16)
	else:
		card.modulate.a = 1.0
	var bar: ColorRect = card.find_child("AutoDismissBar", true, false) as ColorRect
	if bar != null:
		bar.pivot_offset = Vector2.ZERO
		bar.scale = Vector2.ONE
		tw.tween_property(bar, "scale:x", 0.0, hold_sec)
	else:
		tw.tween_interval(hold_sec)
	tw.tween_property(card, "modulate:a", 0.0, 0.18)
	tw.tween_callback(func() -> void:
		if is_instance_valid(card) and not card.is_queued_for_deletion():
			if card.get_parent() != null:
				card.get_parent().remove_child(card)
			card.queue_free()
		BattleHintLaneHelper.sync(hud)
	)
	card.set_meta("auto_tw", tw)


static func _build_note_card(pid: String, offer: Dictionary, is_puddle: bool, terrain_type: int, w: float, mobile: bool, on_close: Callable) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(w, 0.0)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	var outer_sb := StyleBoxFlat.new()
	outer_sb.bg_color = Color(0.24, 0.09, 0.28, 0.98)
	outer_sb.border_color = Color(0.62, 0.29, 0.72, 1.0)
	outer_sb.set_border_width_all(3)
	outer_sb.border_width_bottom = 5
	outer_sb.set_corner_radius_all(10)
	outer_sb.set_content_margin_all(4.0)
	outer_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.56)
	outer_sb.shadow_size = 6
	outer_sb.shadow_offset = Vector2(0.0, 3.0)
	card.add_theme_stylebox_override("panel", outer_sb)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 3)
	card.add_child(root_v)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	root_v.add_child(hdr)

	var ico := TextureRect.new()
	ico.custom_minimum_size = Vector2(28.0, 32.0)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ico.texture = LawnPotionVisual.get_bottle_texture(pid)
	hdr.add_child(ico)

	var title_lbl: Label = Pvz1UiStyle.make_wood_label(str(offer.get("name", pid)) + ("·残渍" if is_puddle else ""), 14, 18, Color(0.96, 0.84, 1.0), true)
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.clip_text = true
	hdr.add_child(title_lbl)
	hdr.add_child(BattleHintCardStyle.make_queue_badge())

	var x_btn := Button.new()
	x_btn.name = "CloseBtn"
	x_btn.text = "×"
	x_btn.custom_minimum_size = Vector2(36.0, 36.0) if mobile else Vector2(24.0, 24.0)
	x_btn.focus_mode = Control.FOCUS_NONE
	var x_sb := StyleBoxFlat.new()
	x_sb.bg_color = Color(0.58, 0.14, 0.24, 0.96)
	x_sb.border_color = Color(0.98, 0.78, 0.44, 0.95)
	x_sb.set_border_width_all(2)
	x_sb.set_corner_radius_all(18)
	x_btn.add_theme_stylebox_override("normal", x_sb)
	x_btn.add_theme_stylebox_override("hover", x_sb)
	x_btn.add_theme_stylebox_override("pressed", x_sb)
	x_btn.add_theme_color_override("font_color", Color.WHITE)
	x_btn.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 20))
	x_btn.pressed.connect(on_close)
	hdr.add_child(x_btn)

	var paper := PanelContainer.new()
	paper.add_theme_stylebox_override("panel", Pvz1UiStyle.make_paper_card(Color(0.54, 0.34, 0.58, 0.92), 6, 3, Color(0.95, 0.91, 0.84, 0.99)))
	root_v.add_child(paper)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 3)
	paper.add_child(pv)

	var copy: Dictionary = LawnPotionScalingHelper.format_card_copy(pid, is_puddle)
	var z_txt: String = str(copy.get("zombie", ""))
	if z_txt == "":
		z_txt = str(ZOMBIE_THREAT_TEXT.get(pid, ""))
	var p_txt: String = str(copy.get("plant", ""))
	if p_txt == "":
		p_txt = str(PLANT_COST_TEXT.get(pid, ""))

	pv.add_child(_make_effect_section("ZombieEffectBox", "僵尸", z_txt, Color(0.70, 0.14, 0.12), Color(0.94, 0.86, 0.83, 0.96)))
	pv.add_child(_make_effect_section("PlantEffectBox", "植物", p_txt, Color(0.52, 0.28, 0.04), Color(0.94, 0.90, 0.80, 0.96)))

	var shared_lbl: Label = Pvz1UiStyle.make_ink_label("每株仅限一次·铲除不返阳", 11, 13, Color(0.36, 0.24, 0.34), false, true)
	pv.add_child(shared_lbl)

	if terrain_type != TerrainRule.TerrainType.GRASS:
		var t_meta: Dictionary = TerrainRule.get_terrain_meta(terrain_type)
		if not t_meta.is_empty():
			var t_sum: String = str(t_meta.get("summary", t_meta.get("compact", "")))
			var terr_lbl: Label = Pvz1UiStyle.make_ink_label("地形·%s：%s" % [str(t_meta.get("name", "")), t_sum], 11, 13, Color(0.36, 0.21, 0.08), false, true)
			terr_lbl.name = "MergedTerrainSection"
			pv.add_child(terr_lbl)

	var track := ColorRect.new()
	track.custom_minimum_size = Vector2(0.0, 3.0)
	track.color = Color(0.14, 0.05, 0.16, 0.90)
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_v.add_child(track)

	var bar := ColorRect.new()
	bar.name = "AutoDismissBar"
	bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	bar.color = Color(0.94, 0.62, 1.0, 0.95)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(bar)
	return card


static func _make_effect_section(node_name: String, badge_txt: String, body_txt: String, accent: Color, bg_col: Color) -> PanelContainer:
	var box := PanelContainer.new()
	box.name = node_name
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = accent
	sb.set_border_width_all(0)
	sb.border_width_left = 3
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 5.0
	sb.content_margin_right = 4.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	box.add_theme_stylebox_override("panel", sb)

	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 5)
	box.add_child(h)

	var hdr_lbl: Label = Pvz1UiStyle.make_ink_label(badge_txt, 11, 13, accent, true, false)
	hdr_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(hdr_lbl)
	var body_lbl: Label = Pvz1UiStyle.make_ink_label(body_txt, 12, 14, Color(0.18, 0.11, 0.06), false, true)
	body_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(body_lbl)
	return box
