extends BoxContainer
class_name TacticalHudBar



const BT_ICON_PATH: = "res://assets/ui/icon_bullet_time.png"
const GLOVE_ICON_PATH: = "res://assets/ui/zen_glove.png"
const FOCUS_ICON_PATH: = "res://assets/ui/cob_target.png"
const DOCK_POS: = Vector2(8.0, 336.0)

var tactical: TacticalController = null
var _top_bar: HBoxContainer = null
var _slots: Dictionary = {}
var _compact: bool = false


func _init() -> void :
	name = "TacticalHudBar"
	vertical = true
	position = DOCK_POS
	add_theme_constant_override("separation", 6)


func attach_top_bar(bar: HBoxContainer) -> void :
	_top_bar = bar


func set_compact(compact: bool) -> void :
	_compact = compact
	vertical = true
	add_theme_constant_override("separation", 6)
	var top_sz: = Vector2(46.0 if compact else 52.0, 56.0)
	var left_sz: = Vector2(56.0, 56.0)
	custom_minimum_size = left_sz
	size = left_sz
	for key in _slots:
		var is_top: bool = (str(key) == "bt" or str(key) == "glove") and _top_bar != null
		var sz: = top_sz if is_top else left_sz
		var s: Dictionary = _slots[key]
		var btn: Button = s["btn"]
		var title_l: Label = s["title"]
		var cd_mask: ColorRect = s["cd_mask"]
		var active_bar: ColorRect = s["active_bar"]
		btn.custom_minimum_size = sz
		btn.size = sz
		title_l.visible = true
		title_l.position = Vector2(1.0, 36.0)
		title_l.size = Vector2(sz.x - 2.0, 18.0)
		title_l.add_theme_font_size_override("font_size", FontStyles.sz(9 if (compact and is_top) else 10, 12, 14))
		(s["cd_lbl"] as Label).add_theme_font_size_override("font_size", FontStyles.sz(15, 16, 18))
		cd_mask.size = sz
		active_bar.position = Vector2(3.0, sz.y - 5.0)
		active_bar.size = Vector2(sz.x - 6.0, 4.0)
		var icon_r: TextureRect = s.get("icon") as TextureRect
		if icon_r != null:
			var ico_d: = 30.0 if (compact and is_top) else 32.0
			icon_r.position = Vector2((sz.x - ico_d) * 0.5, 4.0)
			icon_r.size = Vector2(ico_d, ico_d)
	reset_size()
	if _top_bar != null:
		_top_bar.reset_size()


func _ready() -> void :
	add_theme_constant_override("separation", 6)
	position = DOCK_POS
	_build_buttons()
	set_compact(_compact)
	_sync_visibility()


func bind_tactical(tac: TacticalController) -> void :
	tactical = tac
	refresh_hotkey_labels()
	_sync_visibility()


func set_mobile_thumb_size(px: float) -> void :
	vertical = false
	add_theme_constant_override("separation", 8)
	var sz: = Vector2(px, px)
	custom_minimum_size = sz;size = sz
	for key in _slots:
		var s: Dictionary = _slots[key]
		var btn: Button = s["btn"]
		btn.custom_minimum_size = sz;btn.size = sz
		var is_stance: = (str(key) == "stance")
		var tl: Label = s["title"]
		tl.visible = is_stance
		tl.position = Vector2(1.0, px - 25.0)
		tl.size = Vector2(px - 2.0, 23.0)
		tl.add_theme_font_size_override("font_size", FontStyles.sz(15, 18, 20))
		(s["cd_lbl"] as Label).add_theme_font_size_override("font_size", FontStyles.sz(18, 23, 26))
		(s["cd_mask"] as ColorRect).size = sz
		(s["active_bar"] as ColorRect).position = Vector2(3.0, px - 5.0)
		(s["active_bar"] as ColorRect).size = Vector2(px - 6.0, 4.0)
		var ico: = s.get("icon") as TextureRect
		if ico != null:
			var id: = (px - 28.0) if is_stance else roundf(px * 0.84)
			ico.position = Vector2((px - id) * 0.5, 4.0 if is_stance else (px - id) * 0.5)
			ico.size = Vector2(id, id)
	reset_size()
	if _top_bar != null: _top_bar.reset_size()


func _sync_visibility() -> void :
	var show_focus: = TacticalController.is_focus_unlocked()
	var show_stance: = BrainTraitService.get_active_brain_id() == "bipolar"
	visible = show_focus or show_stance
	if _slots.has("focus"): (_slots["focus"]["btn"] as Button).visible = show_focus
	if _slots.has("stance"): (_slots["stance"]["btn"] as Button).visible = show_stance


func refresh_hotkey_labels() -> void :
	var show_hk: = PlatformProfile.should_show_hotkeys()
	var cfg: = [
		{"k": "bt", "act": "bullet_time", "pfx": "缓时"}, 
		{"k": "glove", "act": "glove", "pfx": "手套"}, 
		{"k": "focus", "act": "focus_fire", "pfx": "集火"}, 
	]
	for item in cfg:
		if _slots.has(item["k"]):
			var kl: = SaveService.get_key_label(SaveService.get_action_keycode(str(item["act"])))
			(_slots[item["k"]]["title"] as Label).text = ("%s[%s]" % [str(item["pfx"]), kl]) if show_hk else str(item["pfx"])
	if _slots.has("bt"):
		var bk: = SaveService.get_key_label(SaveService.get_action_keycode("bullet_time"))
		(_slots["bt"]["btn"] as Button).tooltip_text = "缓时 [%s] · 持续 %.0fs · 冷却 %.0fs" % [bk, TacticalController.BT_DURATION, TacticalController.BT_COOLDOWN]
	if _slots.has("glove"):
		var gk: = SaveService.get_key_label(SaveService.get_action_keycode("glove"))
		(_slots["glove"]["btn"] as Button).tooltip_text = "手套 [%s] · 移位冷却 %.0fs" % [gk, BrainTraitService.get_glove_cd()]
	if _slots.has("focus"):
		var fk: = SaveService.get_key_label(SaveService.get_action_keycode("focus_fire"))
		(_slots["focus"]["btn"] as Button).tooltip_text = "集火 [%s] · +30%%伤 / 破甲+35%% / 斩杀爆破 · 冷却 %.1fs" % [fk, BrainTraitService.get_focus_cd()]


func _build_buttons() -> void :
	for child in get_children():
		child.queue_free()
	if _top_bar != null:
		for child in _top_bar.get_children():
			child.queue_free()
	_slots.clear()

	var top_host: Control = _top_bar if _top_bar != null else self
	var bt_key: = SaveService.get_key_label(SaveService.get_action_keycode("bullet_time"))
	var gl_key: = SaveService.get_key_label(SaveService.get_action_keycode("glove"))
	var fc_key: = SaveService.get_key_label(SaveService.get_action_keycode("focus_fire"))
	_add_skill_btn(top_host, "glove", "手套[%s]" % gl_key, GLOVE_ICON_PATH, Color(0.25, 0.9, 0.85), 
		"手套 [%s] · 移位冷却 %.0fs" % [gl_key, BrainTraitService.get_glove_cd()], 
		func() -> void :
			if tactical:
				tactical.toggle_glove_mode()
	)
	_add_skill_btn(top_host, "bt", "缓时[%s]" % bt_key, BT_ICON_PATH, Color(0.28, 0.72, 1.0), 
		"缓时 [%s] · 持续 %.0fs · 冷却 %.0fs" % [bt_key, TacticalController.BT_DURATION, TacticalController.BT_COOLDOWN], 
		func() -> void :
			if tactical:
				tactical.activate_or_toggle_bullet_time()
	)
	_add_skill_btn(self, "focus", "集火[%s]" % fc_key, FOCUS_ICON_PATH, Color(1.0, 0.4, 0.3), 
		"集火 [%s] · +30%%伤 / 破甲+35%% / 斩杀爆破 · 冷却 %.1fs" % [fc_key, BrainTraitService.get_focus_cd()], 
		func() -> void :
			if tactical:
				tactical.toggle_focus_mode()
	)
	_add_skill_btn(self, "stance", "蓝态[R]" if PlatformProfile.should_show_hotkeys() else "蓝态", "res://assets/ui/icon_brain.png", Color(0.45, 0.78, 1.0), 
		"双相姿态切换（蓝态蓄能 ↔ 红态爆发）", 
		func() -> void :
			var rt: = BrainTraitService.get_runtime()
			if rt != null and rt.has_method("toggle_bipolar_stance"): rt.call("toggle_bipolar_stance")
	)


func _add_skill_btn(host: Control, key: String, title_txt: String, icon_path: String, accent: Color, tip: String, on_click: Callable) -> void :
	var btn: = Button.new()
	btn.custom_minimum_size = Vector2(56, 56)
	btn.tooltip_text = tip
	btn.add_theme_stylebox_override("normal", VisualAssets.make_wood_panel_style(Color(0.16, 0.12, 0.08, 0.92), accent * Color(0.75, 0.75, 0.75, 0.9)))
	btn.add_theme_stylebox_override("hover", VisualAssets.make_wood_panel_style(Color(0.24, 0.18, 0.12, 0.96), accent))
	btn.add_theme_stylebox_override("pressed", VisualAssets.make_wood_panel_style(Color(0.28, 0.22, 0.14, 0.98), Color.WHITE))
	btn.pressed.connect(on_click)
	VisualAssets.add_hover_pop(btn, 1.05)

	var icon_r: = TextureRect.new()
	icon_r.position = Vector2(13.0, 3.0)
	icon_r.size = Vector2(36.0, 36.0)
	icon_r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_r.texture = VisualAssets.get_texture(icon_path)
	btn.add_child(icon_r)

	var title_l: = Label.new()
	title_l.position = Vector2(2, 38)
	title_l.size = Vector2(58, 20)
	title_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_l.text = title_txt
	title_l.add_theme_font_size_override("font_size", FontStyles.sz(11, 13, 16))
	title_l.add_theme_color_override("font_color", Color(0.98, 0.95, 0.85));title_l.add_theme_constant_override("outline_size", 2);title_l.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.02, 0.95))
	btn.add_child(title_l)

	var cd_mask: = ColorRect.new()
	cd_mask.position = Vector2.ZERO
	cd_mask.size = Vector2(62, 62)
	cd_mask.color = Color(0.02, 0.04, 0.08, 0.68)
	cd_mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cd_mask.visible = false
	btn.add_child(cd_mask)

	var cd_lbl: = Label.new()
	cd_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	cd_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cd_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cd_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cd_lbl.visible = false
	cd_lbl.add_theme_font_size_override("font_size", FontStyles.sz(15, 16, 18));FontStyles.apply_title(cd_lbl)
	cd_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.65));cd_lbl.add_theme_constant_override("outline_size", 3);cd_lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.02, 0.96))
	btn.add_child(cd_lbl)

	var active_bar: = ColorRect.new()
	active_bar.position = Vector2(3, 56)
	active_bar.size = Vector2(56, 4)
	active_bar.color = accent
	active_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	active_bar.visible = false
	btn.add_child(active_bar)

	host.add_child(btn)
	_slots[key] = {
		"btn": btn, "icon": icon_r, "title": title_l, "cd_mask": cd_mask, "cd_lbl": cd_lbl, 
		"active_bar": active_bar, "accent": accent, 
	}


func _process(_delta: float) -> void :
	_sync_visibility()
	if tactical != null and is_instance_valid(tactical):
		var st: = tactical.get_hud_state(); var is_tac: = BrainTraitService.get_active_brain_id() == "tactician"; var rt_t: = BrainTraitService.get_runtime()
		if _slots.has("bt") and is_tac: _slots["bt"]["accent"] = Color(1.0, 0.88, 0.24) if TacticianCommandHelper.is_perfect_ready(rt_t) else Color(0.28, 0.72, 1.0); (_slots["bt"]["title"] as Label).text = ("完美!" if TacticianCommandHelper.is_perfect_ready(rt_t) else ("缓时%d/5" % TacticianCommandHelper.get_combo(rt_t)))
		_sync_slot("bt", bool(st["bt_active"]), float(st["bt_timer"]), float(st["bt_duration"]), float(st["bt_cd"]), float(st["bt_max_cd"]))
		_sync_slot("glove", bool(st["glove_mode"]), 1.0 if bool(st["glove_mode"]) else 0.0, 1.0, float(st["glove_cd"]), float(st["glove_max_cd"]))
		_sync_slot("focus", bool(st["focus_mode"]) or bool(st["focus_active"]), float(st["focus_timer"]), TacticalController.FOCUS_DURATION, float(st["focus_cd"]), float(st["focus_max_cd"]))
	if _slots.has("stance") and BrainTraitService.get_active_brain_id() == "bipolar":
		var rt: = BrainTraitService.get_runtime()
		if rt != null:
			var is_red: = str(rt.get("bipolar_stance")) == "red"
			var st_s: Dictionary = _slots["stance"]
			st_s["accent"] = Color(1.0, 0.38, 0.28) if is_red else Color(0.45, 0.78, 1.0)
			var pfx: = "烈焰" if is_red else "寒冰"
			(st_s["title"] as Label).text = ("%s[R]" % pfx) if PlatformProfile.should_show_hotkeys() else pfx
			_sync_slot("stance", is_red, 1.0, 1.0, float(rt.get("bipolar_cd")), 3.5)


func handle_shortcut_key(kc: int) -> bool:
	if tactical == null:
		return false
	if kc == SaveService.get_action_keycode("bullet_time"):
		tactical.activate_or_toggle_bullet_time()
		return true
	if kc == SaveService.get_action_keycode("glove"):
		tactical.toggle_glove_mode()
		return true
	if kc == SaveService.get_action_keycode("focus_fire") and TacticalController.is_focus_unlocked():
		tactical.toggle_focus_mode()
		return true
	return false


func _sync_slot(key: String, is_on: bool, dur: float, max_dur: float, cd: float, max_cd: float) -> void :
	if not _slots.has(key):
		return
	var s: Dictionary = _slots[key]
	var btn: Button = s["btn"]
	var cd_mask: ColorRect = s["cd_mask"]
	var cd_lbl: Label = s["cd_lbl"]
	var active_bar: ColorRect = s["active_bar"]
	var accent: Color = s["accent"]

	var is_mob: = PlatformProfile.is_mobile()
	active_bar.visible = is_on and not is_mob
	if is_on and max_dur > 0.0 and not is_mob:
		active_bar.size.x = (btn.size.x - 6.0) * clampf(dur / max_dur, 0.0, 1.0)
	var bg_col: = Color(0.2, 0.24, 0.34, 0.96) if is_on else Color(0.12, 0.14, 0.12, 0.9)
	var bd_col: = Color(1.0, 0.92, 0.32, 1.0) if is_on else (accent * Color(0.85, 0.85, 0.85, 0.95))
	var sb: = MobileHudStyleHelper.make_round_tool_style(bg_col, bd_col, int(round(btn.size.x * 0.5)), 3) if is_mob else VisualAssets.make_wood_panel_style(Color(0.24, 0.24, 0.32, 0.96) if is_on else Color(0.16, 0.12, 0.08, 0.92), Color(1.0, 0.94, 0.35, 1.0) if is_on else (accent * Color(0.75, 0.75, 0.75, 0.9)))
	btn.add_theme_stylebox_override("normal", sb)
	if is_mob:
		btn.add_theme_stylebox_override("hover", sb)
		btn.add_theme_stylebox_override("pressed", sb)
		btn.add_theme_stylebox_override("focus", sb)

	var on_cd: = cd > 0.05 and not is_on
	cd_mask.visible = on_cd
	cd_lbl.visible = on_cd
	if on_cd:
		cd_mask.size.y = btn.size.y * clampf(cd / maxf(0.1, max_cd), 0.0, 1.0)
		cd_lbl.text = "%.0fs" % ceilf(cd)
