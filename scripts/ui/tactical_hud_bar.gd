extends HBoxContainer
class_name TacticalHudBar

## 战斗顶部战术技能栏（子弹时间 / 手套移位 / 集火攻击）
## 实时显示激活态、自定义快捷键角标与倒计时遮罩

const BT_ICON_PATH := "res://assets/ui/icon_bullet_time.png"
const GLOVE_ICON_PATH := "res://assets/ui/zen_glove.png"
const FOCUS_ICON_PATH := "res://assets/ui/cob_target.png"

var tactical: TacticalController = null
var _slots: Dictionary = {}
var _compact: bool = false


func set_compact(compact: bool) -> void:
	if _compact == compact:
		return
	_compact = compact
	add_theme_constant_override("separation", 4 if compact else 6)
	var sz := Vector2(50, 58) if compact else Vector2(62, 62)
	var total_sz := Vector2(158, 58) if compact else Vector2(198, 62)
	custom_minimum_size = total_sz
	size = total_sz
	for key in _slots:
		var s: Dictionary = _slots[key]
		var btn: Button = s["btn"]
		var title_l: Label = s["title"]
		var cd_mask: ColorRect = s["cd_mask"]
		var active_bar: ColorRect = s["active_bar"]
		btn.custom_minimum_size = sz
		btn.size = sz
		title_l.size.x = sz.x - 4.0
		title_l.position.y = 36.0 if compact else 38.0
		title_l.add_theme_font_size_override("font_size", 10 if compact else 11)
		cd_mask.size = sz
		active_bar.position.y = sz.y - 6.0
		var icon_r: TextureRect = s.get("icon") as TextureRect
		if icon_r != null:
			icon_r.position = Vector2(10.0, 4.0) if compact else Vector2(13.0, 3.0)
			icon_r.size = Vector2(30.0, 30.0) if compact else Vector2(36.0, 36.0)
	reset_size()


func _ready() -> void:
	add_theme_constant_override("separation", 6)
	_build_buttons()


func bind_tactical(tac: TacticalController) -> void:
	tactical = tac


func refresh_hotkey_labels() -> void:
	var cfg := [
		{"k": "bt", "act": "bullet_time", "pfx": "缓时"},
		{"k": "glove", "act": "glove", "pfx": "手套"},
		{"k": "focus", "act": "focus_fire", "pfx": "集火"},
	]
	for item in cfg:
		if _slots.has(item["k"]):
			var kl := SaveService.get_key_label(SaveService.get_action_keycode(str(item["act"])))
			(_slots[item["k"]]["title"] as Label).text = "%s[%s]" % [str(item["pfx"]), kl]
	if _slots.has("bt"):
		var bk := SaveService.get_key_label(SaveService.get_action_keycode("bullet_time"))
		(_slots["bt"]["btn"] as Button).tooltip_text = "子弹时间 [%s]：世界减速 30%%（植物专注 +50%%，无冷却随时开关）" % bk


func _build_buttons() -> void:
	for child in get_children():
		child.queue_free()
	_slots.clear()

	var bt_key := SaveService.get_key_label(SaveService.get_action_keycode("bullet_time"))
	var gl_key := SaveService.get_key_label(SaveService.get_action_keycode("glove"))
	var fc_key := SaveService.get_key_label(SaveService.get_action_keycode("focus_fire"))
	_add_skill_btn("bt", "缓时[%s]" % bt_key, BT_ICON_PATH, Color(0.28, 0.72, 1.0),
		"子弹时间 [%s]：世界减速 30%%（植物专注 +50%%，无冷却随时开关）" % bt_key,
		func() -> void:
			if tactical:
				tactical.activate_or_toggle_bullet_time()
	)
	_add_skill_btn("glove", "手套[%s]" % gl_key, GLOVE_ICON_PATH, Color(0.25, 0.90, 0.85),
		"园艺手套 [%s]：拾取场上非爆破植物移动到新格子，保留星级与血量\n冷却 10 秒（放回原格不消耗冷却）" % gl_key,
		func() -> void:
			if tactical:
				tactical.toggle_glove_mode()
	)
	_add_skill_btn("focus", "集火[%s]" % fc_key, FOCUS_ICON_PATH, Color(1.0, 0.40, 0.30),
		"集中火力 [%s]：缓时选敌锁定目标，本行越障直击 + 相邻行平射弧线支援（伤害 +15%%）\n持续 6 秒 · 冷却 12 秒 · 击破提前或再按/右键取消可返还部分冷却" % fc_key,
		func() -> void:
			if tactical:
				tactical.toggle_focus_mode()
	)


func _add_skill_btn(key: String, title_txt: String, icon_path: String, accent: Color, tip: String, on_click: Callable) -> void:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(62, 62)
	btn.tooltip_text = tip
	btn.add_theme_stylebox_override("normal", VisualAssets.make_wood_panel_style(Color(0.16, 0.12, 0.08, 0.92), accent * Color(0.75, 0.75, 0.75, 0.9)))
	btn.add_theme_stylebox_override("hover", VisualAssets.make_wood_panel_style(Color(0.24, 0.18, 0.12, 0.96), accent))
	btn.add_theme_stylebox_override("pressed", VisualAssets.make_wood_panel_style(Color(0.28, 0.22, 0.14, 0.98), Color.WHITE))
	btn.pressed.connect(on_click)
	VisualAssets.add_hover_pop(btn, 1.05)

	var icon_r := TextureRect.new()
	icon_r.position = Vector2(13.0, 3.0)
	icon_r.size = Vector2(36.0, 36.0)
	icon_r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_r.texture = VisualAssets.get_texture(icon_path)
	btn.add_child(icon_r)

	var title_l := Label.new()
	title_l.position = Vector2(2, 38)
	title_l.size = Vector2(58, 20)
	title_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_l.text = title_txt
	title_l.add_theme_font_size_override("font_size", 11)
	title_l.add_theme_color_override("font_color", Color(0.98, 0.95, 0.85))
	btn.add_child(title_l)

	var cd_mask := ColorRect.new()
	cd_mask.position = Vector2.ZERO
	cd_mask.size = Vector2(62, 62)
	cd_mask.color = Color(0.02, 0.04, 0.08, 0.68)
	cd_mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cd_mask.visible = false
	btn.add_child(cd_mask)

	var cd_lbl := Label.new()
	cd_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	cd_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cd_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cd_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cd_lbl.visible = false
	cd_lbl.add_theme_font_size_override("font_size", 15)
	cd_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.65))
	btn.add_child(cd_lbl)

	var active_bar := ColorRect.new()
	active_bar.position = Vector2(3, 56)
	active_bar.size = Vector2(56, 4)
	active_bar.color = accent
	active_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	active_bar.visible = false
	btn.add_child(active_bar)

	add_child(btn)
	_slots[key] = {
		"btn": btn, "icon": icon_r, "title": title_l, "cd_mask": cd_mask, "cd_lbl": cd_lbl,
		"active_bar": active_bar, "accent": accent,
	}


func _process(_delta: float) -> void:
	if tactical == null or not is_instance_valid(tactical):
		return
	var st := tactical.get_hud_state()
	_sync_slot("bt", bool(st["bt_active"]), float(st["bt_timer"]), float(st["bt_duration"]), float(st["bt_cd"]), float(st["bt_max_cd"]))
	_sync_slot("glove", bool(st["glove_mode"]), 1.0 if bool(st["glove_mode"]) else 0.0, 1.0, float(st["glove_cd"]), float(st["glove_max_cd"]))
	_sync_slot("focus", bool(st["focus_mode"]) or bool(st["focus_active"]), float(st["focus_timer"]), TacticalController.FOCUS_DURATION, float(st["focus_cd"]), float(st["focus_max_cd"]))


func handle_shortcut_key(kc: int) -> bool:
	if tactical == null:
		return false
	if kc == SaveService.get_action_keycode("bullet_time"):
		tactical.activate_or_toggle_bullet_time()
		return true
	if kc == SaveService.get_action_keycode("glove"):
		tactical.toggle_glove_mode()
		return true
	if kc == SaveService.get_action_keycode("focus_fire"):
		tactical.toggle_focus_mode()
		return true
	return false


func _sync_slot(key: String, is_on: bool, dur: float, max_dur: float, cd: float, max_cd: float) -> void:
	if not _slots.has(key):
		return
	var s: Dictionary = _slots[key]
	var btn: Button = s["btn"]
	var cd_mask: ColorRect = s["cd_mask"]
	var cd_lbl: Label = s["cd_lbl"]
	var active_bar: ColorRect = s["active_bar"]
	var accent: Color = s["accent"]

	active_bar.visible = is_on
	if is_on and max_dur > 0.0:
		active_bar.size.x = (btn.size.x - 6.0) * clampf(dur / max_dur, 0.0, 1.0)
	btn.add_theme_stylebox_override("normal", VisualAssets.make_wood_panel_style(
		Color(0.24, 0.24, 0.32, 0.96) if is_on else Color(0.16, 0.12, 0.08, 0.92),
		Color(1.0, 0.94, 0.35, 1.0) if is_on else (accent * Color(0.75, 0.75, 0.75, 0.9))
	))

	var on_cd := cd > 0.05 and not is_on
	cd_mask.visible = on_cd
	cd_lbl.visible = on_cd
	if on_cd:
		cd_mask.size.y = btn.size.y * clampf(cd / maxf(0.1, max_cd), 0.0, 1.0)
		cd_lbl.text = "%.0fs" % ceilf(cd)
