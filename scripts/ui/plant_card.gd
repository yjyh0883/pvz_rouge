extends Button
class_name PlantCard



const COLOR_PLANTABLE: = Color(1.0, 1.0, 1.0, 1.0)
const COLOR_UNAVAILABLE: = Color(0.55, 0.55, 0.58, 0.82)

var slot_index: int = 0
var star_level: int = 1
var exp_level: int = 0
var is_imitater: bool = false
var imitater_tier: int = 0
var cost_discount: int = 0
var plant_id: String = ""
var plant_data: PlantData
var is_selected: bool = false
var is_affordable: bool = true
var cooldown_remaining: float = 0.0
var total_cooldown: float = 5.0
var is_on_cooldown: bool = false
var _hotkey_label: Label = null
var _family_badge: Panel = null
var _base_y: float = 0.0
var _ready_tween: Tween = null
var _last_touch_down_ms: int = 0

signal card_pressed(slot_idx: int)

@onready var card_texture: TextureRect = $CardTexture
@onready var star_label: Label = $StarLabel
@onready var cost_pill: ColorRect = $CostPill
@onready var cost_label: Label = $CostLabel
@onready var cooldown_overlay: ColorRect = $CooldownOverlay
@onready var selected_border: Panel = $SelectedBorder


func _ready() -> void :
	var empty_sb: = StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "focus"]:
		add_theme_stylebox_override(st, empty_sb)

	_ensure_hotkey_badge()
	_apply_border_style(false)
	pressed.connect(_on_pressed)
	VisualAssets.add_hover_pop(self, 1.06)
	cooldown_overlay.visible = false
	if plant_id != "":
		card_texture.texture = VisualAssets.get_plant_card_texture(plant_id)


func _ensure_hotkey_badge() -> void :
	if _hotkey_label != null:
		return
	_hotkey_label = Label.new()
	_hotkey_label.position = Vector2(3, 1)
	_hotkey_label.size = Vector2(16, 16)
	_hotkey_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hotkey_label.add_theme_font_size_override("font_size", FontStyles.sz(11, 14, 15))
	_hotkey_label.add_theme_color_override("font_color", Color(0.95, 0.96, 0.85))
	_hotkey_label.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.02))
	_hotkey_label.add_theme_constant_override("outline_size", 3)
	add_child(_hotkey_label)


func _apply_border_style(selected: bool) -> void :
	var sel_sb: = StyleBoxFlat.new()
	sel_sb.bg_color = Color(1, 0.92, 0.25, 0.16) if selected else Color(0, 0, 0, 0)
	var base_col: = Color(0.76, 0.72, 0.96, 1.0) if is_imitater else StatPipeline.get_star_color(star_level)
	sel_sb.border_color = Color(1.0, 0.92, 0.15, 1.0) if selected else base_col
	sel_sb.set_border_width_all(3 if selected else (2 if (star_level >= 2 or is_imitater) else 0))
	sel_sb.set_corner_radius_all(4)
	selected_border.add_theme_stylebox_override("panel", sel_sb)
	selected_border.visible = selected or star_level >= 2 or is_imitater


func set_plant_data(pd: PlantData, star: int = 1, s_idx: int = 0, exp: int = 0, mimic_info: Dictionary = {}) -> void :
	plant_data = pd
	plant_id = pd.plant_id
	star_level = clampi(star, 1, PlantGrowthService.MAX_TIER)
	exp_level = maxi(0, exp)
	slot_index = s_idx
	is_imitater = bool(mimic_info.get("is_imitater", false))
	imitater_tier = int(mimic_info.get("imitater_tier", 0))
	cost_discount = int(mimic_info.get("cost_discount", 0))
	card_texture.texture = VisualAssets.get_plant_card_texture(plant_id)
	card_texture.modulate = Color(0.78, 0.78, 0.92, 1.0) if is_imitater else Color.WHITE
	cost_label.text = str(get_effective_sun_cost())
	star_label.visible = star_level >= 2 or is_imitater
	if is_imitater:
		star_label.text = "仿%d阶" % imitater_tier
		star_label.add_theme_color_override("font_color", Color(0.84, 0.8, 1.0))
	elif star_level >= 2:
		star_label.text = StatPipeline.get_star_text(star_level)
		star_label.add_theme_color_override("font_color", StatPipeline.get_star_color(star_level))
	_apply_border_style(is_selected)
	if size.x > size.y:
		MobileHudStyleHelper.refresh_landscape_card_visual(self)
	_refresh_family_badge()
	refresh_hotkey()


func _refresh_family_badge() -> void :
	if BrainTraitService.get_active_brain_id() != "monochrome" or plant_data == null:
		if _family_badge != null: _family_badge.visible = false
		return
	var fid: = PlantFamilyService.get_family_id(plant_data)
	if fid == "" or fid == "special":
		if _family_badge != null: _family_badge.visible = false
		return
	if _family_badge == null:
		_family_badge = Panel.new()
		_family_badge.name = "FamilyBadge"
		_family_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_family_badge)
	var countable: = PlantFamilyService.is_penalty_countable(plant_data)
	var col: = PlantFamilyService.get_family_color(fid)
	var sb: = StyleBoxFlat.new()
	if countable:
		_family_badge.position = Vector2(2, 26);_family_badge.size = Vector2(5, 22)
		sb.bg_color = col;sb.border_color = Color(0.08, 0.08, 0.06, 0.9)
		sb.set_border_width_all(1);sb.set_corner_radius_all(2)
	else:
		_family_badge.position = Vector2(2, 29);_family_badge.size = Vector2(9, 9)
		sb.bg_color = Color(0.08, 0.08, 0.06, 0.55);sb.border_color = col
		sb.set_border_width_all(2);sb.set_corner_radius_all(5)
	_family_badge.add_theme_stylebox_override("panel", sb)
	_family_badge.visible = true


func get_effective_sun_cost() -> int:
	if plant_data == null:
		return 0
	var base: = int(round(StatPipeline.get_plant_stat(plant_data, "sun_cost", star_level, 0, exp_level)))
	var min_cost: = 0 if plant_data.sun_cost <= 0 else mini(25, base)
	return maxi(min_cost, base - cost_discount)


func apply_card_width(w: float, h: float = 76.0) -> void :
	custom_minimum_size = Vector2(w, h)
	size = Vector2(w, h)
	var sy: = h / 76.0
	if star_label:
		star_label.offset_right = w - 2.0
	if w > h:
		MobileHudStyleHelper.apply_landscape_card(self, w, h)
	else:
		MobileHudStyleHelper.restore_portrait_card(self)
		if cost_pill:
			cost_pill.offset_left = clampf(w * 0.12, 4.0, 8.0)
			cost_pill.offset_right = w - clampf(w * 0.22, 6.0, 18.0)
			cost_pill.offset_top = 56.0 * sy;cost_pill.offset_bottom = 73.0 * sy
		if cost_label:
			cost_label.offset_left = clampf(w * 0.08, 2.0, 6.0)
			cost_label.offset_right = w - clampf(w * 0.18, 4.0, 16.0)
			cost_label.offset_top = 54.0 * sy;cost_label.offset_bottom = 75.0 * sy
	if cooldown_overlay:
		cooldown_overlay.size.x = w
		if is_on_cooldown:
			cooldown_overlay.size.y = (cooldown_remaining / total_cooldown) * h


func refresh_hotkey() -> void :
	var kl: = SaveService.get_key_label(SaveService.get_action_keycode("card_%d" % (slot_index + 1)))
	if _hotkey_label:
		_hotkey_label.text = kl
		_hotkey_label.visible = PlatformProfile.should_show_hotkeys()
	if plant_data:
		var eff_cost: = get_effective_sun_cost()
		var tier_txt: = StatPipeline.get_star_text(star_level)
		var extra: = ""
		if is_imitater:
			extra = "\n[模仿者 %d阶] 复制目标：%s (%s)" % [imitater_tier, plant_data.plant_name, tier_txt]
		else:
			var tr: = UtilityGrowthHelper.get_preview_trait(plant_data.plant_id, star_level)
			if not tr.is_empty():
				extra = "\n%s" % str(tr["desc"])
		if BrainTraitService.get_active_brain_id() == "monochrome":
			var fid: = PlantFamilyService.get_family_id(plant_data)
			extra += "\n[家族] %s%s" % [PlantFamilyService.get_family_name(fid), "" if PlantFamilyService.is_penalty_countable(plant_data) else "（免计杂族）"]
		tooltip_text = "[%s] %s %s %s ☀%d\n%s%s" % [kl, plant_data.plant_name, tier_txt, PlantGrowthService.format_exp_text(star_level, exp_level, plant_data.plant_id), eff_cost, plant_data.description, extra]


func is_plantable() -> bool:
	return is_affordable and not is_on_cooldown


func _cancel_ready_flash() -> void :
	if _ready_tween != null and _ready_tween.is_valid():
		_ready_tween.kill()
	_ready_tween = null


func _sync_plantable_visual() -> void :
	_cancel_ready_flash()
	if plant_id == "imitater" and not is_imitater and card_texture != null:
		card_texture.texture = ImitaterVisuals.get_card_texture() if is_plantable() else ImitaterVisuals.get_disabled_card_texture()
		modulate = COLOR_PLANTABLE
		return
	var is_land: = size.x > size.y
	if is_land:
		MobileHudStyleHelper.sync_landscape_affordability(self)
	modulate = COLOR_PLANTABLE if is_plantable() else (Color(0.72, 0.72, 0.76, 0.92) if is_land else COLOR_UNAVAILABLE)


func set_affordable(affordable: bool) -> void :
	is_affordable = affordable
	_sync_plantable_visual()


func set_selected(selected: bool) -> void :
	is_selected = selected
	_apply_border_style(selected)
	if get_parent() is VBoxContainer:
		return
	if is_inside_tree():
		var tw: = create_tween()
		tw.tween_property(self, "position:y", -5.0 if selected else _base_y, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		position.y = -5.0 if selected else _base_y


func play_reject_shake() -> void :
	if not is_inside_tree():
		return
	var orig_x: float = position.x
	var tw: = create_tween()
	tw.tween_property(self, "position:x", orig_x - 4.0, 0.04)
	tw.tween_property(self, "position:x", orig_x + 4.0, 0.04)
	tw.tween_property(self, "position:x", orig_x - 2.5, 0.04)
	tw.tween_property(self, "position:x", orig_x, 0.04)


func set_cooldown(time: float) -> void :
	total_cooldown = maxf(0.1, time)
	cooldown_remaining = time
	is_on_cooldown = time > 0.0
	cooldown_overlay.visible = is_on_cooldown
	if is_on_cooldown:
		cooldown_overlay.size.y = size.y
	_sync_plantable_visual()


func _gui_input(event: InputEvent) -> void :
	if not PlatformProfile.is_touch_ui() or not is_plantable():
		return
	var is_press: = (event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT) or (event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed)
	if is_press:
		var now_ms: = Time.get_ticks_msec()
		if now_ms - _last_touch_down_ms < 80:
			return
		_last_touch_down_ms = now_ms
		var pos: = (event as InputEventScreenTouch).position if event is InputEventScreenTouch else get_viewport().get_mouse_position()
		MobileTouchHelper.begin_card_drag(slot_index, pos)
		if not is_selected:
			set_meta("_touch_sel_down", true)
			card_pressed.emit(slot_index)


func _on_pressed() -> void :
	if bool(get_meta("_touch_sel_down", false)):
		set_meta("_touch_sel_down", false)
		return
	if is_on_cooldown:
		Sfx.play("ui_error", 0.03, -4.0)
		play_reject_shake()
		return
	Sfx.play("ui_click", 0.05, -5.0)
	card_pressed.emit(slot_index)


func _process(delta: float) -> void :
	if is_on_cooldown:
		var real_dt: = delta / maxf(0.05, Engine.time_scale)
		var cd_step: = delta if Engine.time_scale >= 0.99 else (real_dt * 0.65)
		cooldown_remaining -= cd_step * TacticalItemEffects.get_tempo_speed_mult()
		cooldown_overlay.size.y = maxf(0.0, (cooldown_remaining / total_cooldown) * size.y)
		if cooldown_remaining <= 0.0:
			cooldown_remaining = 0.0
			is_on_cooldown = false
			cooldown_overlay.visible = false
			_sync_plantable_visual()
			if is_plantable() and is_inside_tree():
				Sfx.play("card_ready", 0.04, -8.0)
				_ready_tween = create_tween()
				_ready_tween.tween_property(self, "modulate", Color(1.32, 1.32, 1.0, 1.0), 0.08)
				_ready_tween.tween_property(self, "modulate", COLOR_PLANTABLE, 0.16)
				_ready_tween.tween_callback( func() -> void : _ready_tween = null)
