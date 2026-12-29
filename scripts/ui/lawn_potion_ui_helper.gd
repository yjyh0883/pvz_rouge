extends RefCounted
class_name LawnPotionUiHelper

## Lawn potion inspect note UI helper (delegates world hover danger visuals to LawnPotionHoverHelper).

const NOTE_NAME: String = "PotionLabNote"
const NOTE_AUTO_DISMISS_SEC: float = 6.0
const NOTE_RELEASE_DISMISS_SEC: float = 5.0
const HOVER_WARN_TEXT: Dictionary = LawnPotionHoverHelper.HOVER_WARN_TEXT

const PLANT_COST_TEXT: Dictionary = {
	IZombiePotionCatalog.RAGE: "4s 急促攻速 +25%，随后永久攻速 -20% 且每秒掉 4% 血。铲除不返阳。",
	IZombiePotionCatalog.GEL: "获 180 护盾，但永久攻速 -35%、装填 +30% 且锁定无法用手套移位。铲除不返阳。",
	IZombiePotionCatalog.CLOAK: "4s 免远程伤害，但永久伤害 -20%、射程缩短至 45%。铲除不返阳。",
	IZombiePotionCatalog.CATALYST: "立刻返 15 阳光，但 5s 后自爆死亡，并炸伤十字相邻植物 30% 血量！",
}

const ZOMBIE_THREAT_TEXT: Dictionary = {
	IZombiePotionCatalog.RAGE: "地面僵尸移速 +40%、攻速 +50%（5s），随后短暂停滞。",
	IZombiePotionCatalog.GEL: "获得 220 非金属护盾，清除减速/冰冻并免疫磁力菇。",
	IZombiePotionCatalog.CLOAK: "隐身 3.5s（气球减半），躲避射手索敌直至啃咬。",
	IZombiePotionCatalog.CATALYST: "移速 +30%（6s），死亡时爆破原地及上下格植物 150 伤。",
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
	outer_sb.set_content_margin_all(5.0)
	outer_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.56)
	outer_sb.shadow_size = 6
	outer_sb.shadow_offset = Vector2(0.0, 3.0)
	card.add_theme_stylebox_override("panel", outer_sb)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 4)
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
	paper.add_theme_stylebox_override("panel", Pvz1UiStyle.make_paper_card(Color(0.54, 0.34, 0.58, 0.92), 8, 6, Color(0.95, 0.91, 0.84, 0.99)))
	root_v.add_child(paper)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 5)
	paper.add_child(pv)
	pv.add_child(Pvz1UiStyle.make_ink_label("僵尸喝下：" + str(ZOMBIE_THREAT_TEXT.get(pid, "")), 12, 16, Color(0.72, 0.12, 0.10), false, true))
	pv.add_child(Pvz1UiStyle.make_ink_label("植物抢踩：" + str(PLANT_COST_TEXT.get(pid, "")), 12, 16, Color(0.48, 0.26, 0.04), false, true))
	pv.add_child(Pvz1UiStyle.make_ink_label("提示：可用低费炮灰抢先踩掉，避免主力受损。", 11, 15, Color(0.32, 0.20, 0.38), true, true))

	if terrain_type != TerrainRule.TerrainType.GRASS:
		var t_meta: Dictionary = TerrainRule.get_terrain_meta(terrain_type)
		if not t_meta.is_empty():
			var sep := ColorRect.new()
			sep.custom_minimum_size = Vector2(0.0, 1.0)
			sep.color = Color(0.54, 0.38, 0.24, 0.45)
			sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pv.add_child(sep)
			var terr_box := VBoxContainer.new()
			terr_box.name = "MergedTerrainSection"
			terr_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
			terr_box.add_theme_constant_override("separation", 2)
			terr_box.add_child(Pvz1UiStyle.make_ink_label("所在地形 · " + str(t_meta.get("name", "")), 12, 15, Color(0.38, 0.22, 0.08), true, true))
			var compact_txt: String = str(t_meta.get("compact", t_meta.get("brief", "")))
			if compact_txt != "":
				terr_box.add_child(Pvz1UiStyle.make_ink_label(compact_txt, 11, 14, Color(0.30, 0.22, 0.14), false, true))
			pv.add_child(terr_box)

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
