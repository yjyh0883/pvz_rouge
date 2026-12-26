extends RefCounted
class_name ZombiePortraitCropHelper

## 僵尸图鉴大头半身裁切缓存、草坪微缩舞台窗与威胁/移速文案转译（零 Autoload 静态引用）

static var _crop_cache: Dictionary = {}


static func get_headshot_texture(zombie_id: String) -> Texture2D:
	if zombie_id == "":
		return null
	if _crop_cache.has(zombie_id):
		return _crop_cache[zombie_id] as Texture2D
	var raw: Texture2D = ZombieVisualAssets.get_zombie_portrait(zombie_id)
	if raw == null:
		return null
	var cropped := _compute_crop(raw)
	_crop_cache[zombie_id] = cropped
	return cropped


static func clear_cache() -> void:
	_crop_cache.clear()


static func _compute_crop(raw: Texture2D) -> Texture2D:
	var img: Image = raw.get_image()
	if img == null or img.is_empty():
		return raw
	if img.is_compressed():
		var err := img.decompress()
		if err != OK:
			return raw
	var used: Rect2i = img.get_used_rect()
	if used.size.x <= 4 or used.size.y <= 4:
		return raw
	var iw := img.get_width()
	var ih := img.get_height()
	var crop_h := used.size.y
	if float(used.size.y) > float(used.size.x) * 1.15 and used.size.y >= 48:
		crop_h = clampi(int(roundf(maxf(float(used.size.y) * 0.62, float(used.size.x) * 0.88))), 16, used.size.y)
	var pad := 3
	var x0 := maxi(0, used.position.x - pad)
	var y0 := maxi(0, used.position.y - pad)
	var x1 := mini(iw, used.position.x + used.size.x + pad)
	var y1 := mini(ih, used.position.y + crop_h + pad)
	var rect := Rect2i(x0, y0, maxi(1, x1 - x0), maxi(1, y1 - y0))
	var region: Image = img.get_region(rect)
	if region == null or region.is_empty():
		return raw
	return ImageTexture.create_from_image(region)


static func get_biome_backdrop_colors(theme_tags: Array, lane_affinity: String = "land") -> Dictionary:
	if "baiguling" in theme_tags:
		return {"bg": Color(0.84, 0.80, 0.88, 0.98), "bd": Color(0.46, 0.36, 0.56, 1.0)}
	if "pansidong" in theme_tags:
		return {"bg": Color(0.88, 0.81, 0.86, 0.98), "bd": Color(0.56, 0.34, 0.52, 1.0)}
	if "chinese_garden" in theme_tags:
		return {"bg": Color(0.86, 0.91, 0.80, 0.98), "bd": Color(0.46, 0.58, 0.32, 1.0)}
	if "rainforest" in theme_tags:
		return {"bg": Color(0.76, 0.90, 0.78, 0.98), "bd": Color(0.28, 0.56, 0.34, 1.0)}
	if "frostbite_cave" in theme_tags:
		return {"bg": Color(0.80, 0.90, 0.96, 0.98), "bd": Color(0.38, 0.62, 0.78, 1.0)}
	if "aquatic" in theme_tags or lane_affinity == "water":
		return {"bg": Color(0.74, 0.90, 0.96, 0.98), "bd": Color(0.24, 0.58, 0.74, 1.0)}
	if "mist_night" in theme_tags:
		return {"bg": Color(0.76, 0.80, 0.90, 0.98), "bd": Color(0.38, 0.42, 0.62, 1.0)}
	return {"bg": Color(0.80, 0.91, 0.70, 0.98), "bd": Color(0.40, 0.60, 0.24, 1.0)}


static func get_stage_bg_path(theme_tags: Array, lane_affinity: String = "land") -> String:
	if "baiguling" in theme_tags:
		return "res://assets/backgrounds/lawn_baiguling.jpg"
	if "pansidong" in theme_tags:
		return "res://assets/backgrounds/lawn_pansidong.jpg"
	if "chinese_garden" in theme_tags:
		return "res://assets/backgrounds/lawn_chinese_garden.jpg"
	if "rainforest" in theme_tags:
		return "res://assets/backgrounds/lawn_rainforest.jpg"
	if "frostbite_cave" in theme_tags:
		return "res://assets/backgrounds/lawn_frostbite.jpg"
	if "aquatic" in theme_tags or lane_affinity == "water":
		return "res://assets/backgrounds/lawn_pool_day.jpg"
	if "mist_night" in theme_tags:
		return "res://assets/backgrounds/lawn_night.jpg"
	return "res://assets/backgrounds/lawn_day.jpg"


static func make_lawn_stage_window(parent: Control, pos: Vector2, sz: Vector2, theme_tags: Array, lane_affinity: String = "land") -> Panel:
	var win := Panel.new()
	win.name = "LawnStageWindow"
	win.position = pos
	win.size = sz
	win.clip_contents = true
	win.add_theme_stylebox_override("panel", AlmanacBookHelper.make_tile_style(Color(0.28, 0.44, 0.20, 1.0), Color(0.50, 0.31, 0.14, 1.0), 3, 10))
	var bg := TextureRect.new()
	bg.name = "LawnStageBg"
	bg.position = Vector2(3.0, 3.0)
	bg.size = sz - Vector2(6.0, 6.0)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg_tex := VisualAssets.get_texture(get_stage_bg_path(theme_tags, lane_affinity))
	if bg_tex == null:
		bg_tex = VisualAssets.get_texture("res://assets/backgrounds/lawn_day.jpg")
	bg.texture = bg_tex
	bg.modulate = Color(1.06, 1.04, 0.98, 1.0)
	win.add_child(bg)
	var wash := ColorRect.new()
	wash.position = Vector2(3.0, 3.0)
	wash.size = sz - Vector2(6.0, 6.0)
	wash.color = Color(1.0, 0.98, 0.90, 0.16)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	win.add_child(wash)
	parent.add_child(win)
	return win


static func format_threat_stars(cost: int) -> String:
	if cost <= 12:
		return "★☆☆☆☆ 低"
	if cost <= 25:
		return "★★☆☆☆ 轻"
	if cost <= 45:
		return "★★★☆☆ 中"
	if cost <= 80:
		return "★★★★☆ 高"
	return "★★★★★ 极危"


static func format_speed_label(speed: float) -> String:
	if speed <= 0.1:
		return "静止"
	if speed < 16.0:
		return "缓慢"
	if speed < 25.0:
		return "普通"
	if speed < 34.0:
		return "较快"
	if speed < 48.0:
		return "迅捷"
	return "飞驰"


const WORLD_LABELS := {
	"common": "主线通用", "mist_night": "迷雾夜园", "frostbite_cave": "冰河冻土", "aquatic": "运河水路",
	"pansidong": "盘丝洞", "rainforest": "热带雨林", "chinese_garden": "中式园林", "baiguling": "白骨岭", "special": "特殊奇遇",
}
const DLC_PREVIEW_TAGS := ["pansidong", "rainforest", "chinese_garden", "baiguling"]
const METAL_IDS := ["bucket", "screendoor", "football", "ladder", "pogo", "digger", "canal_sailor", "lightning_rod", "cleanser_monk"]
const EXTRA_HINTS := {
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


static func is_dlc_exclusive(zd: ZombieData) -> bool:
	if "common" in zd.theme_tags:
		return false
	for t: String in DLC_PREVIEW_TAGS:
		if t in zd.theme_tags:
			return true
	return false


static func format_armor_tip(zid: String, zd: ZombieData, lane_lbl: String) -> String:
	if not (zd.is_armored or zd.armor_health > 0.0):
		return "无额外护甲，常规持续输出与减速即可稳定处理；行路属性为%s。" % lane_lbl
	if zid == "pansidong_guard":
		return "携带 %d 点甲壳重盾（非金属）；大喷菇/西瓜投手与陷阱灼烧可绕盾直伤，常规伤害受 0.80× 减免。" % int(zd.armor_health)
	if zid == "mirror_magician":
		return "携带 %d 点镜面护盾（非金属，磁力菇不可吸）；穿透/抛投/火焰/电击可越镜直伤。" % int(zd.armor_health)
	if zid in METAL_IDS:
		return "携带 %d 点金属防具；可被磁力菇直接吸除，或用爆破/穿透快速破甲。" % int(zd.armor_health)
	return "携带 %d 点护甲；优先使用高单发爆发、穿透或抛投越盾输出。" % int(zd.armor_health)


static func format_worlds_label(theme_tags: Array) -> String:
	var out: Array[String] = []
	for t: Variant in theme_tags:
		out.append(str(WORLD_LABELS.get(str(t), str(t))))
	return "、".join(out)
