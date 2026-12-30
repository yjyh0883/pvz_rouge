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
	"flood_rain": {"title": "首次气象 · 暴雨内涝", "body": "深水行战前预告并在左侧自动刷新荷叶。浅水坑先预警2秒，不淹已种植植物。", "icon": "res://assets/weather/icon_rain.png"},
	"snow": {"title": "首次气象 · 纷飞降雪", "body": "冰系伤+15%，常规植物略减速，火炬可回暖。", "icon": "res://assets/weather/icon_snow.png"}, 
	"blizzard": {"title": "首次气象 · 极寒暴雪", "body": "极寒冻伤普通植物并加速风雪！建议搭配火炬树桩取暖或上阵寒冰植物增伤。", "icon": "res://assets/weather/icon_blizzard.png"}, 
	"haze_fog": {"title": "首次气象 · 轻度雾霾", "body": "右侧视野变薄，路灯花/火炬/三叶草可驱雾。", "icon": "res://assets/weather/icon_haze_fog.png"}, 
	"dense_fog": {"title": "首次气象 · 浓重雾霾", "body": "右侧视野受阻，建议部署路灯花或穿透类植物。", "icon": "res://assets/weather/icon_dense_fog.png"}, 
}

const SKIP_AUTO_ZOMBIES: Array[String] = ["basic", "flag", "backup_dancer", "disco_backup_dancer"]
const HIGH_THREAT_EXTRA_ZOMBIES: Array[String] = ["yeti_treasure"]
const MAX_PENDING_ZOMBIE_HINTS: int = 3
const TOAST_BG := BattleHintCardStyle.CARD_BG
const TOAST_WELL_BG := BattleHintCardStyle.WELL_BG
const TOAST_TITLE_COLOR := BattleHintCardStyle.TITLE_COLOR
const TOAST_BODY_COLOR := BattleHintCardStyle.BODY_COLOR
const TOAST_OUTLINE := BattleHintCardStyle.OUTLINE_COLOR
const TOAST_HOLD_SEC := 3.4
const TOAST_HOLD_QUEUED_SEC := 2.6

var _pending_queue: Array[Dictionary] = []
var _is_showing: bool = false
var _active_card: PanelContainer = null


func _init() -> void :
	name = "LeftHintToast"
	position = Vector2(1008.0, 104.0)
	size = Vector2(264.0, 160.0)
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
		_dismiss_active_card(_active_card)
		return
	_is_showing = false
	_show_next()


func _enqueue_entry(entry: Dictionary, priority: int) -> void:
	entry["priority"] = priority
	if str(entry.get("zombie_id", "")) != "":
		var z_idx: Array[int] = []
		for i: int in range(_pending_queue.size()):
			if str((_pending_queue[i] as Dictionary).get("zombie_id", "")) != "": z_idx.append(i)
		if z_idx.size() >= MAX_PENDING_ZOMBIE_HINTS:
			var drop_i: int = z_idx[0]
			var min_t: int = int((_pending_queue[drop_i] as Dictionary).get("threat", 0))
			for idx: int in z_idx:
				var tt: int = int((_pending_queue[idx] as Dictionary).get("threat", 0))
				if tt < min_t: min_t = tt; drop_i = idx
			if int(entry.get("threat", 0)) >= min_t: _pending_queue.remove_at(drop_i)
			else: return
	if priority > 0:
		for i: int in range(_pending_queue.size()):
			if int((_pending_queue[i] as Dictionary).get("priority", 0)) < priority:
				_pending_queue.insert(i, entry); return
	_pending_queue.append(entry)


func _has_live_zombie_in_tree(zombie_id: String) -> bool:
	if zombie_id == "" or not is_inside_tree() or get_tree() == null: return true
	var all_z: Array[Node] = get_tree().get_nodes_in_group("zombies")
	if all_z.is_empty(): return true
	for zv: Node in all_z:
		if zv != null and is_instance_valid(zv) and bool(zv.get("is_active")):
			var zd: ZombieData = zv.get("zombie_data") as ZombieData
			if zd != null and zd.zombie_id == zombie_id: return true
	return false


static func is_high_threat_popup_zombie(zombie_id: String) -> bool:
	if zombie_id == "" or (zombie_id in SKIP_AUTO_ZOMBIES): return false
	if zombie_id in HIGH_THREAT_EXTRA_ZOMBIES: return true
	var zd: ZombieData = DataRegistry.get_zombie(zombie_id)
	return zd != null and ZombieSpawnRanks.classify(zd) == ZombieSpawnRanks.Rank.T3


func try_show_first_hint(hint_id: String, title_txt: String, body_txt: String, accent: Color = Color(0.55, 0.9, 1.0), sub_txt: String = "", icon_tex: Texture2D = null, priority: int = 0, extra: Dictionary = {}) -> bool:
	if hint_id == "" or SaveService.has_seen_hint(hint_id):
		return false
	SaveService.mark_hint_seen(hint_id)
	if DisplayServer.get_name() == "headless":
		return true
	var entry: Dictionary = {"title": title_txt, "body": (sub_txt if sub_txt != "" else body_txt).strip_edges(), "accent": accent, "icon_tex": icon_tex}
	for k: Variant in extra.keys(): entry[k] = extra[k]
	_enqueue_entry(entry, priority)
	if not _is_showing: _show_next()
	else: BattleHintLaneHelper.sync(get_parent())
	return true


func show_transient_hint(title_txt: String, body_txt: String, accent: Color, icon_tex: Texture2D = null) -> void:
	if DisplayServer.get_name() == "headless":
		return
	_pending_queue.push_front({
		"title": title_txt,
		"body": body_txt.strip_edges(),
		"accent": accent,
		"icon_tex": icon_tex,
		"priority": 2,
	})
	_show_next()


func _dismiss_active_card(card: PanelContainer) -> void:
	if card != null and is_instance_valid(card):
		var auto_tw: Variant = card.get_meta("auto_tw") if card.has_meta("auto_tw") else null
		if auto_tw is Tween and (auto_tw as Tween).is_valid():
			(auto_tw as Tween).kill()
		if card.get_parent() == self:
			remove_child(card)
		card.queue_free()
	if card == _active_card:
		_active_card = null
		_is_showing = false
	_show_next()


func _show_next() -> void :
	if not is_instance_valid(self) or not is_inside_tree():
		_is_showing = false
		_active_card = null
		return
	var entry: Dictionary = {}
	while not _pending_queue.is_empty():
		var cand: Dictionary = _pending_queue.pop_front() as Dictionary
		var cid: String = str(cand.get("zombie_id", ""))
		if cid != "" and not _has_live_zombie_in_tree(cid): continue
		entry = cand; break
	if entry.is_empty():
		_is_showing = false; _active_card = null; BattleHintLaneHelper.sync(get_parent()); return
	var title_txt: String = str(entry.get("title", ""))
	var desc_txt: String = str(entry.get("body", ""))
	var accent: Color = entry.get("accent", Color(1.0, 0.8, 0.42)) as Color
	var icon_tex: Texture2D = entry.get("icon_tex") as Texture2D

	for child: Node in get_children():
		remove_child(child)
		child.queue_free()

	var short_title: String = title_txt.get_slice("·", title_txt.get_slice_count("·") - 1).strip_edges()
	if short_title == "":
		short_title = title_txt
	var lane_w: float = 248.0 if PlatformProfile.is_mobile() else 264.0
	var card_ref: Array[PanelContainer] = [null]
	var card: PanelContainer = BattleHintCardStyle.build_standard_toast_card(
		short_title,
		desc_txt,
		accent,
		icon_tex,
		lane_w,
		func() -> void:
			if card_ref[0] != null and is_instance_valid(card_ref[0]):
				_dismiss_active_card(card_ref[0])
	)
	card_ref[0] = card

	var bar_fill: ColorRect = card.find_child("AutoDismissBar", true, false) as ColorRect
	_is_showing = true
	_active_card = card
	card.modulate.a = 0.0
	add_child(card)
	var hold_sec: float = TOAST_HOLD_QUEUED_SEC if not _pending_queue.is_empty() else TOAST_HOLD_SEC
	var tw: Tween = card.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(card, "modulate:a", 1.0, 0.16)
	if bar_fill != null:
		bar_fill.pivot_offset = Vector2.ZERO
		bar_fill.scale = Vector2.ONE
		tw.tween_property(bar_fill, "scale:x", 0.0, hold_sec)
	else:
		tw.tween_interval(hold_sec)
	tw.tween_property(card, "modulate:a", 0.0, 0.24)
	card.set_meta("auto_tw", tw)
	tw.tween_callback(func() -> void :
		if is_instance_valid(card) and card == _active_card:
			_dismiss_active_card(card)
	)
	BattleHintLaneHelper.sync(get_parent())


func notify_zombie_seen(zombie_id: String) -> bool:
	if zombie_id == "" or (zombie_id in SKIP_AUTO_ZOMBIES):
		return false
	var zd: ZombieData = DataRegistry.get_zombie(zombie_id)
	if zd == null:
		return false
	if not is_high_threat_popup_zombie(zombie_id):
		if not SaveService.has_seen_hint("zombie_" + zombie_id): SaveService.mark_hint_seen("zombie_" + zombie_id)
		return false
	var title_txt: String = ""
	var body_txt: String = ""
	if ZOMBIE_TIPS.has(zombie_id):
		var info: Dictionary = ZOMBIE_TIPS[zombie_id] as Dictionary
		title_txt = str(info["title"])
		body_txt = str(info["body"])
		if zombie_id == "zomboni" and is_inside_tree():
			var grid_n: Node = get_tree().get_first_node_in_group("grid_manager")
			if FrozenLakeService.is_active(grid_n):
				body_txt = "重型冰车会压裂冰湖！可提前融开明水格令其直接沉没。"
	else:
		title_txt = "初次遭遇 · " + zd.zombie_name
		var dlc_tip: String = ZombieDlcCatalog.get_trait_label(zombie_id)
		if dlc_tip != "":
			body_txt = dlc_tip
		else:
			var weak_tip: String = DeckAdvisor.get_weakness_hint(zombie_id)
			body_txt = weak_tip if (weak_tip != "" and weak_tip != "基础僵尸") else ""
	# Reuse the almanac and encounter labels when a new unit has no dedicated tutorial body.
	if body_txt.is_empty():
		body_txt = str(ZombiePortraitCropHelper.EXTRA_HINTS.get(zombie_id, ""))
	if body_txt.is_empty():
		body_txt = MapEncounterTextHelper.get_zombie_trait_label(zombie_id, ZombieNaturalPool.allows_boss(zombie_id))
	var tex: Texture2D = ZombieVisualAssets.get_zombie_portrait(zombie_id) if DisplayServer.get_name() != "headless" else null
	return try_show_first_hint("zombie_" + zombie_id, title_txt, body_txt, Color(1.0, 0.8, 0.42), "", tex, 1, {"zombie_id": zombie_id, "threat": zd.threat_cost})


func notify_weather_seen(weather_id: String) -> bool:
	if weather_id == "flood_rain":
		if SaveService.has_seen_hint("weather_flood_rain"):
			return false
		SaveService.mark_hint_seen("weather_flood_rain")
		return true
	if not WEATHER_TIPS.has(weather_id):
		return false
	var info: Dictionary = WEATHER_TIPS[weather_id] as Dictionary
	var ipath: String = str(info.get("icon", ""))
	var tex: Texture2D = VisualAssets.get_texture(ipath) if (ipath != "" and DisplayServer.get_name() != "headless") else null
	return try_show_first_hint("weather_" + weather_id, str(info["title"]), str(info["body"]), Color(0.55, 0.9, 1.0), "", tex, 0)
