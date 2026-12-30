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
var _last_vis_mask: int = -1


func _init() -> void :
	name = "ZenToolHudBar"
	vertical = true
	position = Vector2(8.0, 104.0)
	add_theme_constant_override("separation", int(HudLayoutHelper.DESKTOP_TOOL_GAP))


func _ready() -> void :
	_build_buttons()
	_sync_visibility()


func bind_zen(ctrl: ZenToolController) -> void :
	zen_ctrl = ctrl
	refresh_hotkey_labels()
	_sync_visibility()


func set_mobile_mode(enabled: bool, px: float = 60.0) -> void :
	_mobile_mode = enabled
	_mobile_sz = px
	vertical = true
	add_theme_constant_override("separation", 8 if enabled else int(HudLayoutHelper.DESKTOP_TOOL_GAP))
	var dsz: = HudLayoutHelper.DESKTOP_TOOL_SZ
	var sz: = Vector2(px, px) if enabled else Vector2(dsz, dsz)
	for k in _slots:
		var s: Dictionary = _slots[k]
		if enabled:
			ToolTrayStyleHelper.apply_mobile_tool_contents(s, px)
			if str(k) == "planter":
				MobileToolBadgeHelper.sync_planter_badge(s["btn"] as Button, EnvAdaptItemEffects.get_planter_remaining(), true)
			continue
		if str(k) == "planter":
			MobileToolBadgeHelper.sync_planter_badge(s["btn"] as Button, 0, false)
		var btn: Button = s["btn"]
		btn.custom_minimum_size = sz; btn.size = sz
		var ico: TextureRect = s["icon"]
		var show_caption := str(k) == "planter"
		var id: = (px - 26.0 if show_caption else roundf(px * 0.84)) if enabled else 32.0
		ico.position = Vector2((sz.x - id) * 0.5, (3.0 if show_caption else (sz.y - id) * 0.5)) if enabled else Vector2((sz.x - id) * 0.5, 5.0)
		ico.size = Vector2(id, id)
		var lbl: Label = s["title"]
		lbl.visible = not enabled or show_caption
		lbl.position = Vector2(1.0, sz.y - 25.0) if enabled else Vector2(2.0, sz.y - 23.0)
		lbl.size = Vector2(sz.x - 2.0, 23.0) if enabled else Vector2(sz.x - 4.0, 19.0)
		lbl.add_theme_font_size_override("font_size", FontStyles.sz(15, 18, 20) if enabled else FontStyles.sz(13, 14, 15))
		if not enabled: FontStyles.apply_title(lbl)
		if enabled: ToolTrayStyleHelper.sync_hotkey_chip(btn, "", false)
		var cd_label := s["cd_lbl"] as Label
		cd_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cd_label.add_theme_font_size_override("font_size", FontStyles.sz(15, 16, 18))
		var cm := s["cd_mask"] as ColorRect
		cm.position = Vector2.ZERO if enabled else Vector2(6.0, 6.0)
		cm.size = sz if enabled else Vector2(sz.x - 12.0, sz.y - 12.0)
	reset_size()


func _sync_visibility() -> void :
	var own_cnt: = 0
	var mask: = 0
	var bit: = 1
	for k in _slots:
		var own: = zen_ctrl != null and is_instance_valid(zen_ctrl) and zen_ctrl.has_tool(str(k))
		(_slots[k]["btn"] as Button).visible = own
		if own:
			own_cnt += 1
			mask |= bit
		bit <<= 1
	var pouched: = PlatformProfile.is_mobile() and own_cnt >= 2
	visible = own_cnt > 0 and not pouched
	if mask != _last_vis_mask:
		_last_vis_mask = mask
		reset_size()
		if get_parent() is HUD:
			if PlatformProfile.is_mobile(): ToolTrayStyleHelper.sync_mobile_docks(get_parent() as HUD)
			else: HudLayoutHelper.sync_desktop_tool_dock(get_parent() as HUD)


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
			(_slots[k]["title"] as Label).text = str(item["pfx"])
			ToolTrayStyleHelper.sync_hotkey_chip(_slots[k]["btn"] as Button, kl, PlatformProfile.should_show_hotkeys())
			(_slots[k]["icon"] as TextureRect).texture = VisualAssets.get_texture(str(item["tex"]))
			if k == "water":
				(_slots[k]["btn"] as Button).tooltip_text = ""
	if _slots.has("planter"):
		(_slots["planter"]["title"] as Label).text = "篮"
		ToolTrayStyleHelper.sync_hotkey_chip(_slots["planter"]["btn"] as Button, "V", PlatformProfile.should_show_hotkeys())
		(_slots["planter"]["icon"] as TextureRect).texture = VisualAssets.get_texture(TEX_PLANTER)
	_sync_visibility()


func _build_buttons() -> void :
	for c in get_children():
		c.queue_free()
	_slots.clear()
	_add_btn("water", "金壶", TEX_WATER_GOLD, Color(0.35, 0.88, 1.0), "黄金水壶 (2×2) · 回血清热")
	_add_btn("fertilizer", "肥料", TEX_FERT, Color(1.0, 0.84, 0.28), "强效肥料 · 超频 8s (冷却25s)")
	_add_btn("spray", "喷雾", TEX_SPRAY, Color(0.45, 0.96, 0.56), "除虫喷雾 (3×3) · 净化缓速")
	_add_btn("planter", "篮", TEX_PLANTER, Color(0.58, 0.92, 0.52), "折叠栽培篮 · 25☀ 部署临时载体")
	refresh_hotkey_labels()


func _add_btn(key: String, title_txt: String, icon_path: String, accent: Color, tip: String) -> void :
	var btn: = Button.new()
	btn.custom_minimum_size = Vector2(60, 60)
	btn.tooltip_text = ""
	ToolTrayStyleHelper.apply_slot_style(btn, false, _mobile_mode or PlatformProfile.is_mobile(), accent)
	btn.pressed.connect( func() -> void :
		if zen_ctrl: zen_ctrl.toggle_tool(key)
		if PlatformProfile.is_mobile() and get_parent() is HUD:
			MobileZenPouchHelper.close_pouch_if_open(get_parent())
			MobileZenPouchHelper.sync_pouch_runtime(get_parent() as HUD)
	)
	VisualAssets.add_hover_pop(btn, 1.05)

	var icon_r: = TextureRect.new()
	icon_r.position = Vector2(15, 7);icon_r.size = Vector2(30, 30)
	icon_r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;icon_r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_r.mouse_filter = Control.MOUSE_FILTER_IGNORE;icon_r.texture = VisualAssets.get_texture(icon_path)
	btn.add_child(icon_r)

	var title_l: = Label.new()
	title_l.position = Vector2(2, 39);title_l.size = Vector2(56, 17)
	title_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER;title_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_l.text = title_txt;title_l.add_theme_font_size_override("font_size", FontStyles.sz(13, 18, 20))
	title_l.add_theme_color_override("font_color", Color(0.98, 0.95, 0.85))
	title_l.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.02, 0.95))
	title_l.add_theme_constant_override("outline_size", 2)
	btn.add_child(title_l)

	var cd_mask: = ColorRect.new()
	cd_mask.position = Vector2(6, 6);cd_mask.size = Vector2(48, 48);cd_mask.color = Color(0.08, 0.04, 0.01, 0.66)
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
	if zen_ctrl == null or not is_instance_valid(zen_ctrl):
		return
	var is_mob: = _mobile_mode or PlatformProfile.is_mobile()
	if not visible and not (is_mob and zen_ctrl.has_any_tool()):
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
		ToolTrayStyleHelper.apply_slot_style(btn, is_on, is_mob, acc)
		var max_h: float = maxf(10.0, btn.size.y - 12.0)
		if k_str == "planter":
			var rem: = EnvAdaptItemEffects.get_planter_remaining()
			var gm_cur: Node = zen_ctrl.game_manager
			var sun_ok: = gm_cur != null and int(gm_cur.get("current_sun")) >= EnvAdaptItemEffects.PLANTER_SUN_COST
			(s["title"] as Label).text = "篮×%d" % rem
			MobileToolBadgeHelper.sync_planter_badge(btn, rem, is_mob)
			var blocked: = (rem <= 0 or not sun_ok) and not is_on
			mask.visible = blocked; lbl.visible = blocked
			if blocked:
				mask.size.y = max_h
				lbl.text = "耗尽" if rem <= 0 else "25☀"
			continue
		var on_cd: bool = cd > 0.05 and not is_on
		mask.visible = on_cd;lbl.visible = on_cd
		if on_cd:
			mask.size.y = max_h * clampf(cd / maxf(0.1, max_cd), 0.0, 1.0)
			lbl.text = "%.0fs" % ceilf(cd)
	if is_mob and get_parent() is HUD:
		MobileZenPouchHelper.sync_pouch_runtime(get_parent() as HUD)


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
