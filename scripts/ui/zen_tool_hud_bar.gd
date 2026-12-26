extends BoxContainer
class_name ZenToolHudBar



const TEX_WATER: = "res://assets/ui/zen_tools/watering_can.png"
const TEX_WATER_GOLD: = "res://assets/ui/zen_tools/watering_can_gold.png"
const TEX_FERT: = "res://assets/ui/zen_tools/fertilizer.png"
const TEX_SPRAY: = "res://assets/ui/zen_tools/bug_spray.png"
const TEX_PLANTER: = "res://assets/items/generated/folding_planter.png"

var zen_ctrl: ZenToolController = null
var _slots: Dictionary = {}
var _mobile_mode: bool = false
var _mobile_sz: float = 56.0


func _init() -> void :
	name = "ZenToolHudBar"
	vertical = true
	position = Vector2(8.0, 146.0)
	add_theme_constant_override("separation", 6)


func _ready() -> void :
	_build_buttons()
	_sync_visibility()


func bind_zen(ctrl: ZenToolController) -> void :
	zen_ctrl = ctrl
	refresh_hotkey_labels()
	_sync_visibility()


func set_mobile_mode(enabled: bool, px: float = 56.0) -> void :
	_mobile_mode = enabled
	_mobile_sz = px
	vertical = not enabled
	add_theme_constant_override("separation", 8 if enabled else 6)
	var sz: = Vector2(px, px) if enabled else Vector2(56.0, 56.0)
	for k in _slots:
		var s: Dictionary = _slots[k]
		var btn: Button = s["btn"]
		btn.custom_minimum_size = sz;btn.size = sz
		var ico: TextureRect = s["icon"]
		var show_caption := str(k) == "planter"
		var id: = (px - 26.0 if show_caption else roundf(px * 0.84)) if enabled else 34.0
		ico.position = Vector2((sz.x - id) * 0.5, (3.0 if show_caption else (sz.y - id) * 0.5)) if enabled else Vector2(12.0, 3.0)
		ico.size = Vector2(id, id)
		var lbl: Label = s["title"]
		lbl.visible = not enabled or show_caption
		lbl.position = Vector2(1.0, sz.y - 25.0) if enabled else Vector2(2.0, 36.0)
		lbl.size = Vector2(sz.x - 2.0, 23.0) if enabled else Vector2(54.0, 18.0)
		lbl.add_theme_font_size_override("font_size", FontStyles.sz(15, 18, 20) if enabled else FontStyles.sz(10, 12, 14))
		(s["cd_lbl"] as Label).add_theme_font_size_override("font_size", FontStyles.sz(18, 23, 26) if enabled else FontStyles.sz(14, 15, 17))
		(s["cd_mask"] as ColorRect).size = sz
	reset_size()


func _sync_visibility() -> void :
	var any_vis: = false
	for k in _slots:
		var own: = zen_ctrl != null and is_instance_valid(zen_ctrl) and zen_ctrl.has_tool(str(k))
		(_slots[k]["btn"] as Button).visible = own
		if own: any_vis = true
	visible = any_vis


func refresh_hotkey_labels() -> void :
	var gold: = zen_ctrl != null and zen_ctrl.is_golden_can()
	var cfg: = [
		{"k": "water", "act": "zen_water", "pfx": "金壶" if gold else "水壶", "tex": TEX_WATER_GOLD if gold else TEX_WATER}, 
		{"k": "fertilizer", "act": "zen_fertilizer", "pfx": "肥料", "tex": TEX_FERT}, 
		{"k": "spray", "act": "zen_spray", "pfx": "喷雾", "tex": TEX_SPRAY}, 
	]
	for item in cfg:
		var k: = str(item["k"])
		if _slots.has(k):
			var kl: = SaveService.get_key_label(SaveService.get_action_keycode(str(item["act"])))
			(_slots[k]["title"] as Label).text = ("%s[%s]" % [str(item["pfx"]), kl]) if PlatformProfile.should_show_hotkeys() else str(item["pfx"])
			(_slots[k]["icon"] as TextureRect).texture = VisualAssets.get_texture(str(item["tex"]))
			if k == "water":
				(_slots[k]["btn"] as Button).tooltip_text = "黄金水壶 (2×2) · 回血清热" if gold else "绿色水壶 (单格) · 回血清热"
	if _slots.has("planter"):
		(_slots["planter"]["title"] as Label).text = ("篮[V]" if PlatformProfile.should_show_hotkeys() else "篮")
		(_slots["planter"]["icon"] as TextureRect).texture = VisualAssets.get_texture(TEX_PLANTER)
	_sync_visibility()


func _build_buttons() -> void :
	for c in get_children():
		c.queue_free()
	_slots.clear()
	_add_btn("water", "金壶[Z]", TEX_WATER_GOLD, Color(0.35, 0.88, 1.0), "黄金水壶 (2×2) · 回血清热")
	_add_btn("fertilizer", "肥料[X]", TEX_FERT, Color(1.0, 0.84, 0.28), "强效肥料 · 超频 8s (冷却25s)")
	_add_btn("spray", "喷雾[C]", TEX_SPRAY, Color(0.45, 0.96, 0.56), "除虫喷雾 (3×3) · 净化缓速")
	_add_btn("planter", "篮[V]", TEX_PLANTER, Color(0.58, 0.92, 0.52), "折叠栽培篮 · 25☀ 部署临时载体")
	refresh_hotkey_labels()


func _add_btn(key: String, title_txt: String, icon_path: String, accent: Color, tip: String) -> void :
	var btn: = Button.new()
	btn.custom_minimum_size = Vector2(56, 56)
	btn.tooltip_text = tip
	btn.add_theme_stylebox_override("normal", VisualAssets.make_wood_panel_style(Color(0.16, 0.12, 0.08, 0.92), accent * Color(0.75, 0.75, 0.75, 0.9)))
	btn.add_theme_stylebox_override("hover", VisualAssets.make_wood_panel_style(Color(0.24, 0.18, 0.12, 0.96), accent))
	btn.pressed.connect( func() -> void :
		if zen_ctrl: zen_ctrl.toggle_tool(key)
	)
	VisualAssets.add_hover_pop(btn, 1.05)

	var icon_r: = TextureRect.new()
	icon_r.position = Vector2(12, 3);icon_r.size = Vector2(34, 34)
	icon_r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;icon_r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_r.mouse_filter = Control.MOUSE_FILTER_IGNORE;icon_r.texture = VisualAssets.get_texture(icon_path)
	btn.add_child(icon_r)

	var title_l: = Label.new()
	title_l.position = Vector2(2, 36);title_l.size = Vector2(54, 18)
	title_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER;title_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_l.text = title_txt;title_l.add_theme_font_size_override("font_size", FontStyles.sz(10, 13, 16))
	title_l.add_theme_color_override("font_color", Color(0.98, 0.95, 0.85))
	title_l.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.02, 0.95))
	title_l.add_theme_constant_override("outline_size", 2)
	btn.add_child(title_l)

	var cd_mask: = ColorRect.new()
	cd_mask.size = Vector2(56, 56);cd_mask.color = Color(0.02, 0.04, 0.08, 0.7)
	cd_mask.mouse_filter = Control.MOUSE_FILTER_IGNORE;cd_mask.visible = false
	btn.add_child(cd_mask)

	var cd_lbl: = Label.new()
	cd_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	cd_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER;cd_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cd_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE;cd_lbl.visible = false
	cd_lbl.add_theme_font_size_override("font_size", FontStyles.sz(14, 15, 17));cd_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.65))
	FontStyles.apply_title(cd_lbl)
	cd_lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.02, 0.96))
	cd_lbl.add_theme_constant_override("outline_size", 3)
	btn.add_child(cd_lbl)

	add_child(btn)
	_slots[key] = {"btn": btn, "icon": icon_r, "title": title_l, "cd_mask": cd_mask, "cd_lbl": cd_lbl, "accent": accent}


func _process(_delta: float) -> void :
	_sync_visibility()
	if zen_ctrl == null or not is_instance_valid(zen_ctrl) or not visible:
		return
	for k in _slots:
		var k_str: = str(k)
		var s: Dictionary = _slots[k]
		var btn: Button = s["btn"]
		var mask: ColorRect = s["cd_mask"]
		var lbl: Label = s["cd_lbl"]
		var acc: Color = s["accent"]
		var is_on: bool = (zen_ctrl.active_tool == k_str)
		var cd: = float(zen_ctrl.cds.get(k, 0.0))
		var max_cd: = float(zen_ctrl.max_cds.get(k, 10.0))
		var bg_col: = Color(0.24, 0.24, 0.34, 0.96) if is_on else Color(0.14, 0.14, 0.12, 0.92)
		var bd_col: = Color(1.0, 0.94, 0.35) if is_on else acc * Color(0.85, 0.85, 0.85, 0.95)
		var is_mob: = _mobile_mode or PlatformProfile.is_mobile()
		var sb: = MobileHudStyleHelper.make_round_tool_style(bg_col, bd_col, int(round(btn.size.x * 0.5)), 3) if is_mob else VisualAssets.make_wood_panel_style(Color(0.24, 0.24, 0.34, 0.96) if is_on else Color(0.16, 0.12, 0.08, 0.92), Color(1.0, 0.94, 0.35) if is_on else acc * Color(0.75, 0.75, 0.75, 0.9))
		btn.add_theme_stylebox_override("normal", sb)
		if is_mob:
			btn.add_theme_stylebox_override("hover", sb)
			btn.add_theme_stylebox_override("pressed", sb)
			btn.add_theme_stylebox_override("focus", sb)
		if k_str == "planter":
			var rem: = EnvAdaptItemEffects.get_planter_remaining()
			var gm_cur: Node = zen_ctrl.game_manager
			var sun_ok: = gm_cur != null and int(gm_cur.get("current_sun")) >= EnvAdaptItemEffects.PLANTER_SUN_COST
			(s["title"] as Label).text = "篮×%d" % rem
			var blocked: = (rem <= 0 or not sun_ok) and not is_on
			mask.visible = blocked; lbl.visible = blocked
			if blocked:
				mask.size.y = btn.size.y
				lbl.text = "耗尽" if rem <= 0 else "25☀"
			continue
		var on_cd: bool = cd > 0.05 and not is_on
		mask.visible = on_cd;lbl.visible = on_cd
		if on_cd:
			mask.size.y = btn.size.y * clampf(cd / maxf(0.1, max_cd), 0.0, 1.0)
			lbl.text = "%.0fs" % ceilf(cd)


func handle_shortcut_key(kc: int) -> bool:
	if zen_ctrl == null:
		return false
	if kc == SaveService.get_action_keycode("zen_water") and zen_ctrl.has_tool("water"):
		zen_ctrl.toggle_tool("water");return true
	if kc == SaveService.get_action_keycode("zen_fertilizer") and zen_ctrl.has_tool("fertilizer"):
		zen_ctrl.toggle_tool("fertilizer");return true
	if kc == SaveService.get_action_keycode("zen_spray") and zen_ctrl.has_tool("spray"):
		zen_ctrl.toggle_tool("spray");return true
	if kc == KEY_V and zen_ctrl.has_tool("planter"):
		zen_ctrl.toggle_tool("planter");return true
	return false
