extends VBoxContainer
class_name LeftHintToast



const ZOMBIE_TIPS: = {
	"yeti_treasure": {"title": "初次遭遇 · 宝藏雪人", "body": "击伤会掉落金币，推进过半或超时后会转身逃跑！优先用高爆发/减速抢杀。"}, 
	"digger": {"title": "初次遭遇 · 矿工僵尸", "body": "地底潜行绕后啃食防线后排！可用双发往后攻击、忧郁菇或磁力菇吸走铁镐。"}, 
	"zomboni": {"title": "初次遭遇 · 冰车僵尸", "body": "碾压前方植物并留下滑行冰道！推荐用地刺直接扎爆车胎或火爆辣椒融化冰道。"}, 
	"gargantuar": {"title": "初次遭遇 · 巨人僵尸", "body": "血量极高且一击砸扁植物，半血会投掷小鬼！可用樱桃/辣椒等灰烬卡或寒冰控场。"}, 
	"giga_gargantuar": {"title": "初次遭遇 · 红眼巨人", "body": "原版双倍血量（6000 HP）巨型僵尸！一击砸扁植物且半血抛小鬼，需四发灰烬或强控集火。"}, 
	"frontyard_bucket_breaker": {"title": "初次遭遇 · 铁桶破阵手", "body": "T3 精英铁甲重锤手，重击前有预警！用冰控或磁力拆甲可打断蓄力。"}, 
	"frontyard_tackle_captain": {"title": "初次遭遇 · 橄榄球冲阵队长", "body": "T3 精英冲锋队长，蓄力冲锋前有预警！硬控打断可触发易伤窗口。"}, 
	"frost_rime_guard": {"title": "初次遭遇 · 冰甲守卫", "body": "T3 精英霜息重甲，释放前方三行霜息！用火焰高效破甲可永久停霜息。"}, 
	"frost_ice_roller": {"title": "初次遭遇 · 冰辙压路王", "body": "T3 精英压路重装，铺设临时冰辙！钢轮免疫地刺爆胎且会一次性碾毁地刺/地刺王，需靠火力或爆破击破。"}, 
	"dolphin_rider": {"title": "初次遭遇 · 海豚僵尸", "body": "仅在泳池水域高速突进并跃过第一株水生植物！高坚果可强行拦下海豚。"}, 
	"jackinthebox": {"title": "初次遭遇 · 小丑僵尸", "body": "随时可能自爆摧毁周围植物！磁力菇可直接吸走其手中的八音盒。"}, 
	"balloon": {"title": "初次遭遇 · 气球僵尸", "body": "高空飞行免疫地面直线豌豆！使用三叶草吹落、仙人掌戳破或猫尾草全图追踪。"}, 
	"bobsled": {"title": "初次遭遇 · 雪橇小队", "body": "借助冰车留下的冰道高速入场！铲除/融化冰道即可阻止雪橇车出场。"}, 
	"screendoor": {"title": "初次遭遇 · 铁栅门僵尸", "body": "门盾挡正面直伤与正面寒冰减速！可用喷菇穿透、投掷类越盾或磁力菇缴械。"}, 
	"ladder": {"title": "初次遭遇 · 扶梯僵尸", "body": "会将梯子架在坚果上让后续僵尸翻越！用灰烬、铲除重种或磁力菇卸下梯子。"}, 
	"football": {"title": "初次遭遇 · 橄榄球僵尸", "body": "高速重甲突进并带50%抗减速！用磁力菇吸除头盔即可大幅削弱其坦度。"}, 
	"pogo": {"title": "初次遭遇 · 跳跳僵尸", "body": "连续跳过常规植物！可用高坚果阻挡或磁力菇吸走跳跳杆。"}, 
	"dancing": {"title": "初次遭遇 · 舞王僵尸", "body": "经典轻快压迫型！暗夜/迷雾更快起舞召唤 4 只伴舞并同步合舞提速，推荐大喷菇、忧郁菇或灰烬清场。"}, 
	"disco_dancing": {"title": "初次遭遇 · 迪斯科舞王", "body": "巨人级顶级精英！周期释放舞池节拍光环回血提速、三翼召 3 高血伴舞并闪光滞攻；冰晕可打断，击杀领队会触发断电冷场反制伴舞。"}, 
	"polevault": {"title": "初次遭遇 · 撑杆僵尸", "body": "高速助跑并跳过第一株植物！用小喷菇诱跳或高坚果正面拦停。"}, 
	"newspaper": {"title": "初次遭遇 · 读报僵尸", "body": "报纸被打碎后进入狂暴冲锋，移速和啃食速度飙升！提前留好减速或控制。"}, 
	"catapult": {"title": "初次遭遇 · 投石车僵尸", "body": "在后排远程投掷篮球砸伤我方植物！可用叶子保护伞弹飞篮球或灰烬点杀。"}, 
	"night_sprinter": {"title": "初次遭遇 · 暗夜疾跑", "body": "暗夜环境下高速奔袭前压！推荐用寒冰射手或坚果墙拖住节奏。"}, 
	"frost_cone": {"title": "初次遭遇 · 寒霜路障", "body": "攻击附带寒气削弱植物攻速！可搭配火炬树桩回暖抵消寒冷影响。"}, 
	"frost_bucket": {"title": "初次遭遇 · 极冰铁桶", "body": "厚重铁桶护甲并散发寒霜光环！推荐磁力菇缴械与火炬树桩抵御严寒。"}, 
	"sun_thief": {"title": "初次遭遇 · 食阳邮差", "body": "定期吸走阳光，击杀可双倍夺回！集火秒杀反赚阳光。"}, 
	"mirror_magician": {"title": "初次遭遇 · 镜盾魔术", "body": "每挡3发直线实体弹道第4发折射反伤！用抛投/喷菇/灰烬绕镜。"}, 
	"leaf_blower": {"title": "初次遭遇 · 鼓风吹叶", "body": "逆风减缓前方直线子弹！死亡或三叶草击中会爆裂反推整行僵尸。"}, 
	"fog_sprayer": {"title": "初次遭遇 · 喷雾雾霾", "body": "推行移动薄雾车遮蔽后排！路灯花可照穿，三叶草吹散8s。"}, 
	"lightning_rod": {"title": "初次遭遇 · 避雷伞", "body": "雷暴天替整行吸雷化为护盾！磁力菇夺伞后雨天持续感电。"}, 
	"paint_vandal": {"title": "初次遭遇 · 涂鸦刷漆", "body": "会将能量砖/阳光砖刷灰失效14s！暴雨加速冲褪灰漆。"}, 
	"cleanser_monk": {"title": "初次遭遇 · 清音香炉", "body": "定期敲铃驱散周围减速与定身！磁力菇吸走香炉即可永久沉默。"}, 
	"pot_mover": {"title": "初次遭遇 · 搬盆捣蛋", "body": "扛起非防御植物2s后右移！前排摆坚果/地刺或趁前摇秒杀。"}, 
	"whirlpool_diver": {"title": "初次遭遇 · 漩涡蛙人", "body": "水路潜浮掀起漩涡减慢邻行攻速！用香蒲/海蘑菇/三叶草反制。"}, 
}

const WEATHER_TIPS: = {
	"heatwave": {"title": "首次气象 · 晴热酷暑", "body": "高温导致非火/日耀植物烧根，花盆或保护伞可隔热。", "icon": "res://assets/weather/icon_heatwave.png"}, 
	"overcast": {"title": "首次气象 · 阴云蔽日", "body": "天阳变慢、菌菇增强，降水或雷暴前兆。", "icon": "res://assets/weather/icon_overcast.png"}, 
	"thunderstorm": {"title": "首次气象 · 雷暴强袭", "body": "黑夜降暗并高频落雷！落雷优先劈金属甲，可用路灯花照明、磁力菇引雷吸能。", "icon": "res://assets/weather/icon_thunder.png"}, 
	"hail": {"title": "首次气象 · 冰雹突袭", "body": "天降冰雹砸伤植物并压制僵尸！可用叶子保护伞3×3挡雹或花盆增强耐候。", "icon": "res://assets/weather/icon_hail.png"}, 
	"rain": {"title": "首次气象 · 狂风暴雨", "body": "地面渐生水洼可感电传导，深水格会沤根！可用睡莲/花盆承托或火焰蒸发。", "icon": "res://assets/weather/icon_rain.png"}, 
	"flood_rain": {"title": "首次气象 · 暴雨内涝", "body": "深水行战前预告并预铺睡莲；未带睡莲自动补临时木筏。浅水坑先预警2秒，不淹已种植植物。", "icon": "res://assets/weather/icon_rain.png"},
	"snow": {"title": "首次气象 · 纷飞降雪", "body": "冰系伤+15%，常规植物略减速，火炬可回暖。", "icon": "res://assets/weather/icon_snow.png"}, 
	"blizzard": {"title": "首次气象 · 极寒暴雪", "body": "极寒冻伤普通植物并加速风雪！建议搭配火炬树桩取暖或上阵寒冰植物增伤。", "icon": "res://assets/weather/icon_blizzard.png"}, 
	"haze_fog": {"title": "首次气象 · 轻度雾霾", "body": "右侧视野变薄，路灯花/火炬/三叶草可驱雾。", "icon": "res://assets/weather/icon_haze_fog.png"}, 
	"dense_fog": {"title": "首次气象 · 浓重雾霾", "body": "右侧视野受阻，建议部署路灯花或穿透类植物。", "icon": "res://assets/weather/icon_dense_fog.png"}, 
}

const SKIP_AUTO_ZOMBIES: Array[String] = ["basic", "flag", "backup_dancer", "disco_backup_dancer"]
const TOAST_BG := Color(0.14, 0.09, 0.05, 0.96)
const TOAST_WELL_BG := Color(0.08, 0.05, 0.03, 0.92)
const TOAST_TITLE_COLOR := Color(1.0, 0.93, 0.48, 1.0)
const TOAST_BODY_COLOR := Color(0.98, 0.96, 0.90, 1.0)
const TOAST_OUTLINE := Color(0.05, 0.03, 0.01, 0.95)
const TOAST_HOLD_SEC := 3.4

var _pending_queue: Array[Dictionary] = []
var _is_showing: bool = false
var _active_card: PanelContainer = null


func _init() -> void :
	name = "LeftHintToast"
	# 移至右上角天气条下方非战斗区域，避免遮挡左侧主战场植物与清洁船
	position = Vector2(1012.0, 110.0)
	size = Vector2(252.0, 160.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 6)


func _exit_tree() -> void :
	_pending_queue.clear()
	_active_card = null
	_is_showing = false


func get_queued_count() -> int:
	return _pending_queue.size()


func is_showing_hint() -> bool:
	return _is_showing and _active_card != null and is_instance_valid(_active_card)


func advance_current_hint_for_test() -> void :
	if _active_card != null and is_instance_valid(_active_card):
		var old := _active_card
		_active_card = null
		remove_child(old)
		old.queue_free()
	_is_showing = false
	_show_next()


func _make_toast_style(accent: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = TOAST_BG
	sb.border_color = accent.lightened(0.14)
	sb.set_border_width_all(2)
	sb.border_width_bottom = 4
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.60)
	sb.shadow_size = 7
	sb.shadow_offset = Vector2(0.0, 3.0)
	return sb


func try_show_first_hint(hint_id: String, title_txt: String, body_txt: String, accent: Color = Color(0.55, 0.9, 1.0), sub_txt: String = "", icon_tex: Texture2D = null) -> bool:
	if hint_id == "" or SaveService.has_seen_hint(hint_id):
		return false
	SaveService.mark_hint_seen(hint_id)
	if DisplayServer.get_name() == "headless":
		return true
	_pending_queue.append({
		"title": title_txt,
		"body": (sub_txt if sub_txt != "" else body_txt).strip_edges(),
		"accent": accent,
		"icon_tex": icon_tex,
	})
	if not _is_showing:
		_show_next()
	return true


func _show_next() -> void :
	if not is_instance_valid(self) or not is_inside_tree():
		_is_showing = false
		_active_card = null
		return
	if _pending_queue.is_empty():
		_is_showing = false
		_active_card = null
		return
	var entry: Dictionary = _pending_queue.pop_front() as Dictionary
	var title_txt := str(entry.get("title", ""))
	var desc_txt := str(entry.get("body", ""))
	var accent: Color = entry.get("accent", Color(1.0, 0.8, 0.42)) as Color
	var icon_tex: Texture2D = entry.get("icon_tex") as Texture2D

	# 确保同一时刻最多只显示 1 张提示卡
	for child in get_children():
		remove_child(child)
		child.queue_free()

	var short_title: = title_txt.get_slice("·", title_txt.get_slice_count("·") - 1).strip_edges()
	if short_title == "":
		short_title = title_txt
	var card: = PanelContainer.new()
	card.custom_minimum_size = Vector2(246.0 if PlatformProfile.is_mobile() else 256.0, 0.0)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", _make_toast_style(accent))

	var row: = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 9)
	card.add_child(row)

	var well := PanelContainer.new()
	well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	well.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var wsb := StyleBoxFlat.new()
	wsb.bg_color = TOAST_WELL_BG
	wsb.border_color = accent.darkened(0.15)
	wsb.set_border_width_all(1)
	wsb.set_corner_radius_all(6)
	wsb.set_content_margin_all(3.0)
	well.add_theme_stylebox_override("panel", wsb)
	row.add_child(well)

	var ico: = TextureRect.new()
	ico.custom_minimum_size = Vector2(44.0, 44.0) if PlatformProfile.is_mobile() else Vector2(36.0, 36.0)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ico.texture = icon_tex if icon_tex != null else VisualAssets.get_texture("res://assets/ui/ui_alert.png")
	well.add_child(ico)

	var col: = VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 4)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)

	var tl: = Label.new()
	tl.text = short_title
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	FontStyles.apply_title(tl)
	tl.add_theme_font_size_override("font_size", FontStyles.sz(16, 21, 23))
	tl.add_theme_color_override("font_color", TOAST_TITLE_COLOR)
	tl.add_theme_constant_override("outline_size", 2)
	tl.add_theme_color_override("font_outline_color", TOAST_OUTLINE)
	if PlatformProfile.is_mobile():
		tl.clip_text = true
		tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(tl)

	if desc_txt != "":
		var sl: = Label.new()
		sl.text = desc_txt
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sl.add_theme_font_size_override("font_size", FontStyles.sz(13, 17, 19))
		sl.add_theme_color_override("font_color", TOAST_BODY_COLOR)
		sl.add_theme_constant_override("outline_size", 1)
		sl.add_theme_color_override("font_outline_color", TOAST_OUTLINE)
		col.add_child(sl)

	_is_showing = true
	_active_card = card
	card.modulate.a = 0.0
	add_child(card)
	var tw: = card.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(card, "modulate:a", 1.0, 0.16)
	tw.tween_interval(TOAST_HOLD_SEC)
	tw.tween_property(card, "modulate:a", 0.0, 0.24)
	tw.tween_callback(func() -> void :
		if is_instance_valid(card) and card == _active_card:
			if card.get_parent() == self:
				remove_child(card)
			card.queue_free()
			_active_card = null
			_is_showing = false
			_show_next()
	)


func notify_zombie_seen(zombie_id: String) -> bool:
	if zombie_id == "" or (zombie_id in SKIP_AUTO_ZOMBIES):
		return false
	var title_txt: = ""
	var body_txt: = ""
	if ZOMBIE_TIPS.has(zombie_id):
		var info: Dictionary = ZOMBIE_TIPS[zombie_id] as Dictionary
		title_txt = str(info["title"])
		body_txt = str(info["body"])
		if zombie_id == "zomboni" and is_inside_tree():
			var grid_n := get_tree().get_first_node_in_group("grid_manager")
			if FrozenLakeService.is_active(grid_n):
				body_txt = "重型冰车会压裂冰湖！可提前融开明水格令其直接沉没。"
	else:
		var zd: = DataRegistry.get_zombie(zombie_id)
		if zd == null:
			return false
		title_txt = "初次遭遇 · " + zd.zombie_name
		var dlc_tip: = ZombieDlcCatalog.get_trait_label(zombie_id)
		if dlc_tip != "":
			body_txt = dlc_tip
		else:
			var weak_tip: = DeckAdvisor.get_weakness_hint(zombie_id)
			body_txt = weak_tip if (weak_tip != "" and weak_tip != "基础僵尸") else ""
	var tex: Texture2D = ZombieVisualAssets.get_zombie_portrait(zombie_id) if DisplayServer.get_name() != "headless" else null
	return try_show_first_hint("zombie_" + zombie_id, title_txt, body_txt, Color(1.0, 0.8, 0.42), "", tex)


func notify_weather_seen(weather_id: String) -> bool:
	# 内涝规则在战前与天气图鉴可读，战中不弹说明卡；仍正常解锁图鉴。
	if weather_id == "flood_rain":
		if SaveService.has_seen_hint("weather_flood_rain"): return false
		SaveService.mark_hint_seen("weather_flood_rain");return true
	if not WEATHER_TIPS.has(weather_id):
		return false
	var info: Dictionary = WEATHER_TIPS[weather_id] as Dictionary
	var ipath: = str(info.get("icon", ""))
	var tex: Texture2D = VisualAssets.get_texture(ipath) if (ipath != "" and DisplayServer.get_name() != "headless") else null
	return try_show_first_hint("weather_" + weather_id, str(info["title"]), str(info["body"]), Color(0.55, 0.9, 1.0), "", tex)
