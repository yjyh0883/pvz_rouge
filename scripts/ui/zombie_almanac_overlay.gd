extends CanvasLayer
class_name ZombieAlmanacOverlay



const FILTERS: = [
	{"id": "all", "label": "全部"}, {"id": "common", "label": "主线"}, {"id": "night_frost", "label": "夜/冰"}, 
	{"id": "aquatic", "label": "水路"}, {"id": "pansidong", "label": "盘丝洞"}, {"id": "other_dlc", "label": "其他DLC"}, 
]
const WORLD_LABELS: = {
	"common": "主线通用", "mist_night": "迷雾夜园", "frostbite_cave": "冰河冻土", "aquatic": "运河水路", 
	"pansidong": "盘丝洞", "rainforest": "热带雨林", "chinese_garden": "中式园林", "baiguling": "白骨岭", "special": "特殊奇遇", 
}
const DLC_PREVIEW_TAGS: = ["pansidong", "rainforest", "chinese_garden", "baiguling"]
const METAL_IDS: = ["bucket", "screendoor", "football", "ladder", "pogo", "digger", "canal_sailor", "lightning_rod", "cleanser_monk"]

const EXTRA_HINTS: = {
	"rainforest_totem": "木制图腾重甲（非金属） · 弱：穿透伤害/火系/高单发点杀", 
	"rainforest_scout": "雨林轻装疾行 · 弱：寒冰减速/地刺/前排承伤", 
	"garden_lantern": "琉璃铜灯护甲 · 弱：集中爆发/穿透溅射", 
	"garden_official": "官帽精英护甲 · 弱：穿透输出/寒冰控场", 
	"baiguling_lord": "巨刀后拖 · 命中积攒刀势，蓄力可打断；破甲失横扫",
	"red_eye_tyrant": "双锤猛将 · 命中积攒震势，蓄力双锤连砸/裂地重锤可打断；断臂后改单锤",
	"dr_zomboss": "终顶机甲 · 低头时双路受击；火爆辣椒秒化冰球、寒冰菇秒灭火球并冰冻僵王，保护伞可挡房车与蹦极",
	"baiguling_acolyte": "同根骨火 · 相邻同种植物最多连锁3株；破冠后仅啃咬",
	"baiguling_skull": "长颈隔格啃咬 · 高坚果/巨大坚果截颈；贴脸矮植物不受啃咬",
	"baiguling_banner": "白骨战旗先锋 · 弱：范围溅射/优先点杀", 
	"yeti_treasure": "限时携宝逃逸 · 弱：高伤集火或定身留人，击杀掉落大量金币", 
	"basic": "基础前排僵尸 · 常规射手或前排防线即可稳定清理", 
	"sun_thief": "每6.5s吸取未收阳光(无则吸20☀)，击杀双倍返还(≤100☀) · 弱：[F]集火/窝瓜", 
	"mirror_magician": "非金属镜盾每挡3发直线弹第4发折射反伤 · 弱：大喷菇/西瓜/灰烬", 
	"leaf_blower": "逆风减慢前方3格直线弹；死亡或被三叶草吹爆时击退整行并吹干水坑", 
	"fog_sprayer": "推车拖动移动薄雾，死亡残留4s · 弱：路灯花/三叶草吹散8s", 
	"lightning_rod": "雷暴替整行吸雷化护盾，挡1次冰雹 · 弱：磁力菇夺伞(雨天持续感电)", 
	"paint_vandal": "走到能量/阳光砖蹲下1.8s刷灰失效14s · 弱：提前打断/暴雨冲褪", 
	"cleanser_monk": "每7s驱散160px同伴减速/定身并免控1.5s · 弱：磁力菇吸炉永久沉默", 
	"pot_mover": "扛起非防御植物2s后右移空位 · 弱：坚果/高坚果/地刺不可搬", 
	"whirlpool_diver": "仅水路，潜浮掀漩涡减邻行25%攻速 · 弱：香蒲/三叶草散涡8s", 
}

var _filter_id: String = "all"
var _selected_id: String = "basic"
var _filter_btns: Dictionary = {}
var _grid: GridContainer = null
var _card_btns: Dictionary = {}
var _detail_portrait: TextureRect = null
var _detail_name: Label = null
var _detail_tags: Label = null
var _detail_stats: Label = null
var _detail_body: RichTextLabel = null


static func open(parent: Node, target_layer: int = 60) -> ZombieAlmanacOverlay:
	if parent == null: return null
	var ov: = ZombieAlmanacOverlay.new()
	ov.layer = target_layer;ov.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(ov)
	return ov


func _init() -> void : layer = 60;process_mode = Node.PROCESS_MODE_ALWAYS
func _ready() -> void : _build_ui();set_filter("all");MobileViewportHelper.attach_centered_layout(self)


func _notification(what: int) -> void :
	if what == NOTIFICATION_WM_GO_BACK_REQUEST: queue_free()


func _unhandled_input(event: InputEvent) -> void :
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled();queue_free()


func set_filter(fid: String) -> void :
	_filter_id = fid
	for k in _filter_btns:
		var b: Button = _filter_btns[k]
		b.modulate = Color(1.0, 0.94, 0.56) if k == fid else Color(0.88, 0.9, 0.88)
	_refresh_grid()
	var ids: = get_filtered_ids()
	if not ids.is_empty():
		select_zombie(_selected_id if (_selected_id in ids) else ids[0])


func select_zombie(zid: String) -> void :
	_selected_id = zid
	for k in _card_btns:
		var b: Button = _card_btns[k]
		var sel: bool = (k == zid)
		var sb: = VisualAssets.make_wood_panel_style(Color(0.28, 0.22, 0.1, 0.98) if sel else Color(0.14, 0.1, 0.06, 0.92), Color(0.98, 0.84, 0.3, 1.0) if sel else Color(0.46, 0.34, 0.16, 0.85))
		sb.set_border_width_all(3 if sel else 1)
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, sb)
	_render_detail(zid)


func get_filtered_ids() -> Array[String]:
	var matched: Array[ZombieData] = []
	for zd_v in DataRegistry.get_all_zombies():
		var zd: = zd_v as ZombieData
		if zd != null and _matches_filter(zd):
			matched.append(zd)
	matched.sort_custom( func(a: ZombieData, b: ZombieData) -> bool:
		if a.threat_cost != b.threat_cost:
			return a.threat_cost < b.threat_cost
		return a.zombie_id < b.zombie_id
	)
	var out: Array[String] = []
	for zd in matched:
		out.append(zd.zombie_id)
	return out


func _matches_filter(zd: ZombieData) -> bool:
	match _filter_id:
		"common": return "common" in zd.theme_tags
		"night_frost": return ("mist_night" in zd.theme_tags) or ("frostbite_cave" in zd.theme_tags)
		"aquatic": return ("aquatic" in zd.theme_tags) or (zd.lane_affinity in ["water", "both"])
		"pansidong": return "pansidong" in zd.theme_tags
		"other_dlc":
			for t in ["rainforest", "chinese_garden", "baiguling", "special"]:
				if t in zd.theme_tags:
					return true
			return false
		_: return true


func _build_ui() -> void :
	var dim: = ColorRect.new();dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.04, 0.03, 0.78);add_child(dim)
	var win: = Panel.new();win.position = Vector2(96, 48);win.size = Vector2(1088, 624)
	win.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.15, 0.11, 0.06, 0.98), Color(0.76, 0.56, 0.24, 1.0)))
	add_child(win)

	var all_zs: = DataRegistry.get_all_zombies()
	var seen_cnt: = 0
	for zd_v in all_zs:
		var zd: = zd_v as ZombieData
		if zd != null and is_zombie_unlocked(zd.zombie_id): seen_cnt += 1
	AlmanacNavBar.attach(win, self, "zombie", "", "僵尸图鉴 · %d/%d" % [seen_cnt, all_zs.size()])

	var fbar: = HBoxContainer.new();fbar.position = Vector2(22, 54);fbar.size = Vector2(560, 34)
	fbar.add_theme_constant_override("separation", 6);win.add_child(fbar)
	for f in FILTERS:
		var fid: = str(f["id"])
		var btn: = Button.new();btn.custom_minimum_size = Vector2(84, 32)
		btn.text = str(f["label"]);btn.add_theme_font_size_override("font_size", FontStyles.sz(13, 14, 16))
		VisualAssets.apply_stone_button_style(btn)
		btn.pressed.connect( func() -> void : Sfx.play("ui_click", 0.04);set_filter(fid))
		fbar.add_child(btn);_filter_btns[fid] = btn

	var left_bg: = Panel.new();left_bg.position = Vector2(20, 96);left_bg.size = Vector2(560, 506)
	left_bg.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.1, 0.08, 0.04, 0.92), Color(0.45, 0.34, 0.16, 0.9)))
	win.add_child(left_bg)
	var scroll: = ScrollContainer.new();scroll.position = Vector2(10, 10);scroll.size = Vector2(540, 486)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED;left_bg.add_child(scroll)
	_grid = GridContainer.new();_grid.columns = 5
	_grid.add_theme_constant_override("h_separation", 8);_grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(_grid)

	var right_bg: = Panel.new();right_bg.position = Vector2(596, 54);right_bg.size = Vector2(472, 548)
	right_bg.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.11, 0.09, 0.05, 0.95), Color(0.6, 0.45, 0.2, 0.95)))
	win.add_child(right_bg)
	_detail_portrait = TextureRect.new();_detail_portrait.position = Vector2(18, 16);_detail_portrait.size = Vector2(112, 112)
	_detail_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;_detail_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	right_bg.add_child(_detail_portrait)
	_detail_name = _make_lbl(right_bg, Vector2(140, 16), Vector2(316, 34), 22, Color(1.0, 0.92, 0.42), true)
	_detail_tags = _make_lbl(right_bg, Vector2(140, 52), Vector2(316, 44), 13, Color(0.68, 0.94, 0.74), false)
	_detail_stats = _make_lbl(right_bg, Vector2(18, 134), Vector2(436, 50), 13, Color(0.92, 0.92, 0.86), false)
	_detail_tags.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _detail_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_body = RichTextLabel.new();_detail_body.position = Vector2(18, 190);_detail_body.size = Vector2(436, 342)
	_detail_body.bbcode_enabled = true;FontStyles.apply_richtext(_detail_body, 16, 17)
	_detail_body.add_theme_color_override("default_color", Color(0.95, 0.93, 0.86));right_bg.add_child(_detail_body)


static func is_zombie_unlocked(zid: String) -> bool:
	if zid in LeftHintToast.SKIP_AUTO_ZOMBIES:
		return true
	return SaveService.has_seen_hint("zombie_" + zid)


func _add_top_btn(win: Panel, pos: Vector2, sz: Vector2, text: String, fsize: int, action: Callable, active: bool = false) -> void :
	var btn: = Button.new();btn.position = pos;btn.size = sz
	btn.text = text;btn.add_theme_font_size_override("font_size", FontStyles.sz(fsize, 15, maxi(18, fsize + 3)))
	VisualAssets.apply_stone_button_style(btn)
	if active: btn.modulate = Color(1.0, 0.94, 0.56)
	btn.pressed.connect( func() -> void : Sfx.play("ui_click", 0.04);action.call())
	win.add_child(btn)


func _make_lbl(parent: Control, pos: Vector2, sz: Vector2, fsize: int, col: Color, is_title: bool) -> Label:
	var lbl: = Label.new();lbl.position = pos;lbl.size = sz
	lbl.add_theme_font_size_override("font_size", FontStyles.sz(fsize, 15, maxi(18, fsize + 3)));lbl.add_theme_color_override("font_color", col)
	if is_title:
		FontStyles.apply_title(lbl)
	else:
		FontStyles.apply_body(lbl)
	parent.add_child(lbl);return lbl


func _switch_to_plants() -> void :
	var p: = get_parent()
	if p != null:
		var pv: = PlantAlmanacOverlay.new()
		pv.layer = layer;pv.process_mode = Node.PROCESS_MODE_ALWAYS
		p.add_child(pv)
	queue_free()


func _switch_to_weather() -> void :
	var p: = get_parent()
	if p != null: WeatherAlmanacOverlay.open(p, layer)
	queue_free()


func _refresh_grid() -> void :
	for c in _grid.get_children():
		c.queue_free()
	_card_btns.clear()
	for zid in get_filtered_ids():
		var zd: = DataRegistry.get_zombie(zid)
		if zd == null: continue
		var unl: = is_zombie_unlocked(zid)
		var btn: = Button.new();btn.custom_minimum_size = Vector2(98, 118);btn.flat = false
		btn.pressed.connect( func() -> void : Sfx.play("ui_click", 0.04);select_zombie(zid))
		var tex: = TextureRect.new();tex.position = Vector2(12, 8);tex.size = Vector2(74, 78)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.texture = ZombieVisualAssets.get_zombie_portrait(zid);tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not unl:
			tex.modulate = Color(0.55, 0.58, 0.62, 0.78)
			UiLockIconHelper.set_node_lock_icon(btn, true, Vector2(76, 6), 16.0)
		btn.add_child(tex)
		var lbl: = Label.new();lbl.position = Vector2(3, 90);lbl.size = Vector2(92, 24)
		lbl.text = zd.zombie_name;lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", FontStyles.sz(11, 14, 16));lbl.clip_text = true;lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS;lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if zid in ["pansidong_queen", "red_eye_tyrant", "dr_zomboss"]: lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.42))
		elif _is_dlc_exclusive(zd): lbl.add_theme_color_override("font_color", Color(0.84, 0.78, 1.0))
		elif not unl: lbl.add_theme_color_override("font_color", Color(0.72, 0.74, 0.76))
		btn.add_child(lbl);_grid.add_child(btn);_card_btns[zid] = btn


func _is_dlc_exclusive(zd: ZombieData) -> bool:
	if "common" in zd.theme_tags: return false
	for t in DLC_PREVIEW_TAGS:
		if t in zd.theme_tags: return true
	return false


func _render_detail(zid: String) -> void :
	var zd: = DataRegistry.get_zombie(zid)
	if zd == null: return
	_detail_portrait.texture = ZombieVisualAssets.get_zombie_portrait(zid)
	_detail_name.text = zd.zombie_name
	var trait_lbl: = MapEncounterTextHelper.get_zombie_trait_label(zid, zid == "pansidong_queen")
	var lane_lbl: = "水路限定" if zd.lane_affinity == "water" else ("水陆两栖" if zd.lane_affinity == "both" else "陆路")
	var z_kills: = UnlockService.get_zombie_kills(zid)
	var is_seen: = is_zombie_unlocked(zid) or z_kills > 0
	_detail_tags.text = ("[%s]  [%s]  [击杀 %d]" % [trait_lbl, lane_lbl, z_kills]) if is_seen else ("[%s]  [%s]" % [trait_lbl, lane_lbl])
	UiLockIconHelper.set_node_lock_icon(_detail_portrait, not is_seen, Vector2(82, 82), 24.0)
	var armor_txt: = " · 护甲:%d" % int(zd.armor_health) if (zd.is_armored or zd.armor_health > 0.0) else " · 无护甲"
	_detail_stats.text = "♥%d%s  速%d\n攻%d/%.1fs  预算%d  波%d" % [int(zd.max_health), armor_txt, int(zd.speed), int(zd.attack_damage), zd.attack_cooldown, zd.threat_cost, zd.min_difficulty]

	var hint: = DeckAdvisor.get_weakness_hint(zid)
	if hint == "基础僵尸" and EXTRA_HINTS.has(zid): hint = str(EXTRA_HINTS[zid])
	var world_strs: Array[String] = []
	for t in zd.theme_tags:
		world_strs.append(str(WORLD_LABELS.get(t, t)))
	var armor_tip: = "无额外护甲，常规持续输出与减速即可稳定处理；行路属性为%s。" % lane_lbl
	if zd.is_armored or zd.armor_health > 0.0:
		if zid == "pansidong_guard": armor_tip = "携带 %d 点甲壳重盾（非金属）；大喷菇/西瓜投手与陷阱灼烧可绕盾直伤，常规伤害受 0.80× 减免。" % int(zd.armor_health)
		elif zid == "mirror_magician": armor_tip = "携带 %d 点镜面护盾（非金属，磁力菇不可吸）；穿透/抛投/火焰/电击可越镜直伤。" % int(zd.armor_health)
		elif zid in METAL_IDS: armor_tip = "携带 %d 点金属防具；可被磁力菇直接吸除，或用爆破/穿透快速破甲。" % int(zd.armor_health)
		else: armor_tip = "携带 %d 点护甲；优先使用高单发爆发、穿透或抛投越盾输出。" % int(zd.armor_health)
	_detail_body.text = "[color=#FFE484]【机制特性与弱点对策】[/color]\n%s\n\n[color=#8CE8FF]【出没世界】[/color]\n%s\n\n[color=#FFB8A8]【防具与行路提示】[/color]\n%s" % [hint, "、".join(world_strs), armor_tip]
