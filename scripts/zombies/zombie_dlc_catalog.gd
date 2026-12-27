extends RefCounted
class_name ZombieDlcCatalog

## 定制地图僵尸（失落雨林 / 中式园林 / 白骨岭 / 运河泳池）视觉布局、碎甲部件与受击材质映射（纯数据，无 Autoload 引用）

const DEATH_BASE_ALIAS := {
	"rainforest_totem": "rainforest_totem",
	"rainforest_scout": "rainforest_scout",
	"garden_official": "garden_official",
	"garden_lantern": "garden_official",
	"garden_tanghulu": "garden_tanghulu",
	"garden_taiji": "garden_taiji",
	"garden_fire_breather": "garden_fire_breather",
	"garden_face_changer": "garden_face_changer",
	"garden_stilt_walker": "garden_stilt_walker",
	"baiguling_skull": "baiguling_skull",
	"baiguling_acolyte": "baiguling_acolyte",
	"baiguling_lord": "baiguling_lord",
	"red_eye_tyrant": "red_eye_tyrant",
	"baiguling_banner": "baiguling_banner",
	"baiguling_marshal": "baiguling_marshal",
	"canal_netter": "canal_netter",
	"canal_sailor": "canal_sailor",
	"canal_lifeguard": "canal_lifeguard",
	"canal_diver": "canal_diver",
	"canal_harpooner": "canal_harpooner",
	"pansidong_webber": "pansidong_webber",
	"pansidong_scout": "pansidong_scout",
	"pansidong_cocoon": "pansidong_cocoon",
	"pansidong_queen": "pansidong_queen",
	"pansidong_spinner": "pansidong_spinner",
	"pansidong_rappler": "pansidong_rappler",
	"pansidong_guard": "pansidong_guard",
	"pansidong_shaman": "pansidong_shaman",
	"pansidong_spiderling": "pansidong_spiderling",
}

const NO_HEAD_DROP := [
	"baiguling_lord",
	"red_eye_tyrant",
	"baiguling_acolyte",
	"rainforest_totem",
	"rainforest_scout",
	"garden_official",
	"garden_lantern",
	"garden_fire_breather",
	"garden_face_changer",
	"garden_stilt_walker",
	"garden_tanghulu",
	"garden_taiji",
	"baiguling_skull",
	"baiguling_banner",
	"baiguling_marshal",
	"canal_netter",
	"canal_sailor",
	"canal_lifeguard",
	"canal_diver",
	"canal_harpooner",
	"pansidong_webber",
	"pansidong_scout",
	"pansidong_cocoon",
	"pansidong_queen",
	"pansidong_spinner",
	"pansidong_rappler",
	"pansidong_guard",
	"pansidong_shaman",
	"pansidong_spiderling",
	"peashooter_zombie",
	"gatling_zombie",
	"wallnut_zombie",
	"jalapeno_zombie",
]

const SKIP_LOST_HEAD := [
	"baiguling_lord",
	"red_eye_tyrant",
	"baiguling_acolyte",
	"baiguling_banner",
	"baiguling_skull",
	"baiguling_marshal",
	"canal_sailor",
	"canal_lifeguard",
	"canal_diver",
	"pansidong_scout",
	"pansidong_cocoon",
	"pansidong_queen",
	"pansidong_spinner",
	"pansidong_rappler",
	"pansidong_guard",
	"pansidong_shaman",
	"pansidong_spiderling",
]

const ARMOR_STYLE := {
	"baiguling_lord": {"sfx": "hit_plastic", "chip": Color(.86,.79,.63), "prefix": "baiguling_lord"},
	"red_eye_tyrant": {"sfx": "hit_metal", "chip": Color(0.84, 0.56, 0.30), "prefix": "red_eye_tyrant"},
	"baiguling_acolyte": {"sfx": "hit_plastic", "chip": Color(.60,.92,.85), "prefix": "baiguling_acolyte"},
	"rainforest_totem": {"sfx": "hit_plastic", "chip": Color(0.56, 0.42, 0.24), "prefix": "rainforest_totem"},
	"garden_official": {"sfx": "hit_plastic", "chip": Color(0.86, 0.24, 0.22), "prefix": "garden_official"},
	"garden_lantern": {"sfx": "hit_metal", "chip": Color(0.38, 0.64, 0.56), "prefix": "garden_lantern"},
	"baiguling_skull": {"sfx": "hit_plastic", "chip": Color(0.86, 0.84, 0.78), "prefix": "baiguling_skull"},
	"canal_sailor": {"sfx": "hit_metal", "chip": Color(0.58, 0.42, 0.28), "prefix": "canal_sailor"},
	"canal_lifeguard": {"sfx": "hit_plastic", "chip": Color(0.92, 0.36, 0.30), "prefix": "canal_lifeguard"},
	"pansidong_webber": {"sfx": "hit_plastic", "chip": Color(0.52, 0.38, 0.56), "prefix": "pansidong_webber"},
	"pansidong_cocoon": {"sfx": "hit_plastic", "chip": Color(0.86, 0.76, 0.52), "prefix": "pansidong_cocoon"},
	"pansidong_guard": {"sfx": "hit_plastic", "chip": Color(0.42, 0.28, 0.56), "prefix": "pansidong_guard"},
	"wallnut_zombie": {"sfx": "hit_plastic", "chip": Color(0.68, 0.48, 0.24), "prefix": "wallnut_zombie"},
}

const EXTRA_ARMOR_PREFIX := {
	"mirror_magician": "mirror_magician",
	"lightning_rod": "lightning_rod",
	"cleanser_monk": "cleanser_monk",
	"frontyard_bucket_breaker": "frontyard_bucket_breaker",
	"frost_rime_guard": "frost_rime_guard",
}

const PART_FILE_MAP := {
	"baiguling_acolyte_dmg1": "baiguling_acolyte_dmg1.png",
	"baiguling_acolyte_dmg2": "baiguling_acolyte_dmg2.png",
	"baiguling_acolyte_broken": "baiguling_acolyte_broken.png",
	"rainforest_totem_dmg1": "rainforest_totem_dmg1.png",
	"rainforest_totem_dmg2": "rainforest_totem_dmg2.png",
	"rainforest_totem_broken": "rainforest_totem_broken.png",
	"garden_official_dmg1": "garden_official_dmg1.png",
	"garden_official_dmg2": "garden_official_dmg2.png",
	"garden_official_broken": "garden_official_broken.png",
	"garden_lantern_dmg1": "garden_lantern_dmg1.png",
	"garden_lantern_dmg2": "garden_lantern_dmg2.png",
	"garden_lantern_broken": "garden_lantern_broken.png",
	"baiguling_skull_dmg1": "baiguling_skull_dmg1.png",
	"baiguling_skull_dmg2": "baiguling_skull_dmg2.png",
	"baiguling_skull_broken": "baiguling_skull_broken.png",
	"canal_sailor_dmg1": "canal_sailor_dmg1.png",
	"canal_sailor_dmg2": "canal_sailor_dmg2.png",
	"canal_sailor_broken": "canal_sailor_broken.png",
	"canal_lifeguard_dmg1": "canal_lifeguard_dmg1.png",
	"canal_lifeguard_dmg2": "canal_lifeguard_dmg2.png",
	"canal_lifeguard_broken": "canal_lifeguard_broken.png",
	"pansidong_webber_dmg1": "pansidong_webber_dmg1.png",
	"pansidong_webber_dmg2": "pansidong_webber_dmg2.png",
	"pansidong_webber_broken": "pansidong_webber_broken.png",
	"pansidong_cocoon_dmg1": "pansidong_cocoon_dmg1.png",
	"pansidong_cocoon_dmg2": "pansidong_cocoon_dmg2.png",
	"pansidong_cocoon_broken": "pansidong_cocoon_broken.png",
	"pansidong_guard_dmg1": "pansidong_guard_dmg1.png",
	"pansidong_guard_dmg2": "pansidong_guard_dmg2.png",
	"pansidong_guard_broken": "pansidong_guard_broken.png",
	"wallnut_zombie_dmg1": "wallnut_zombie_dmg1.png",
	"wallnut_zombie_dmg2": "wallnut_zombie_dmg2.png",
	"wallnut_zombie_broken": "wallnut_zombie_broken.png",
}


static func get_layout(base_id: String) -> Dictionary:
	match base_id:
		"rainforest_totem":
			return {"pos": Vector2(-10.6, -24.8), "scale": Vector2(0.78, 0.78), "head_offset": Vector2(44.0, 14.0), "die_offset": Vector2.ZERO, "arm_offset": Vector2(-6.0, -14.0), "armor_offset": Vector2(0.0, -48.0), "arm_part": "rainforest_arm.png", "head_part": "rainforest_head.png"}
		"rainforest_scout":
			return {"pos": Vector2(-21.8, -36.1), "scale": Vector2(0.78, 0.78), "head_offset": Vector2(44.0, 14.0), "die_offset": Vector2.ZERO, "arm_offset": Vector2(-8.0, -16.0), "armor_offset": Vector2.ZERO, "arm_part": "rainforest_arm.png", "head_part": "rainforest_head.png"}
		"garden_official", "garden_lantern":
			return {"pos": Vector2(-12.0, -22.0), "scale": Vector2(0.78, 0.78), "head_offset": Vector2(44.0, 14.0), "die_offset": Vector2.ZERO, "arm_offset": Vector2(-6.0, -14.0), "armor_offset": Vector2(0.0, -48.0), "arm_part": "garden_arm.png", "head_part": "garden_head.png"}
		"garden_fire_breather":
			return {"pos": Vector2(0.0, -29.6), "scale": Vector2(0.78, 0.78), "head_offset": Vector2(44.0, 14.0), "die_offset": Vector2.ZERO, "arm_offset": Vector2(-6.0, -14.0), "armor_offset": Vector2.ZERO, "arm_part": "garden_fire_breather_arm.png", "head_part": "garden_fire_breather_head.png"}
		"garden_face_changer":
			return {"pos": Vector2(0.0, -29.6), "scale": Vector2(0.78, 0.78), "head_offset": Vector2(44.0, 14.0), "die_offset": Vector2.ZERO, "arm_offset": Vector2(-6.0, -14.0), "armor_offset": Vector2.ZERO, "arm_part": "garden_face_changer_arm.png", "head_part": "garden_face_changer_head.png"}
		"garden_tanghulu":
			return {"pos": Vector2(0.0, -29.6), "scale": Vector2(0.78, 0.78), "head_offset": Vector2(44.0, 14.0), "die_offset": Vector2.ZERO, "arm_offset": Vector2(-6.0, -14.0), "armor_offset": Vector2.ZERO, "arm_part": "garden_tanghulu_arm.png", "head_part": "garden_tanghulu_head.png"}
		"garden_taiji":
			return {"pos": Vector2(0.0, -29.6), "scale": Vector2(0.78, 0.78), "head_offset": Vector2(44.0, 14.0), "die_offset": Vector2.ZERO, "arm_offset": Vector2(-6.0, -14.0), "armor_offset": Vector2.ZERO, "arm_part": "garden_taiji_arm.png", "head_part": "garden_taiji_head.png"}
		"garden_stilt_walker":
			return {"pos": Vector2(0.0, -35.8), "scale": Vector2(0.78, 0.78), "head_offset": Vector2(44.0, 14.0), "die_offset": Vector2.ZERO, "arm_offset": Vector2(-6.0, -14.0), "armor_offset": Vector2(0.0, -48.0), "arm_part": "garden_stilt_walker_arm.png", "head_part": "garden_stilt_walker_head.png"}
		"baiguling_skull":
			return {"pos": Vector2(-12.0, -22.0), "scale": Vector2(0.78, 0.78), "head_offset": Vector2(44.0, 14.0), "die_offset": Vector2.ZERO, "arm_offset": Vector2(-6.0, -14.0), "armor_offset": Vector2(0.0, -48.0), "arm_part": "baiguling_skull_arm.png", "head_part": "baiguling_skull_head.png"}
		"baiguling_lord":
			return {"pos": Vector2(-23,-45.34), "scale": Vector2(.78,.78), "head_offset": Vector2.ZERO, "die_offset": Vector2.ZERO, "arm_offset": Vector2(-23.79,-11.02), "armor_offset": Vector2(-5.55,-77.24), "arm_part": "baiguling_lord_arm.png", "head_part": "baiguling_lord_head.png"}
		"red_eye_tyrant":
			return {"pos": Vector2(-23,-45.34), "scale": Vector2(.78,.78), "head_offset": Vector2.ZERO, "die_offset": Vector2.ZERO, "arm_offset": Vector2(-16.0,-14.0), "armor_offset": Vector2(-6.0,-72.0), "arm_part": "red_eye_tyrant_arm.png", "head_part": "red_eye_tyrant_head.png"}
		"baiguling_acolyte":
			return {"pos": Vector2(-16,-30.52), "scale": Vector2(.78,.78), "head_offset": Vector2.ZERO, "die_offset": Vector2.ZERO, "arm_offset": Vector2(7.38,1.85), "armor_offset": Vector2(-5.63,-47.68), "arm_part": "baiguling_acolyte_arm.png", "head_part": "baiguling_acolyte_head.png"}
		"baiguling_marshal":
			return {"pos": Vector2(-21.8, -36.1), "scale": Vector2(0.78, 0.78), "head_offset": Vector2.ZERO, "die_offset": Vector2.ZERO, "arm_offset": Vector2(-1.85, -9.33), "armor_offset": Vector2.ZERO, "arm_part": "baiguling_marshal_arm.png", "head_part": ""}
		"baiguling_banner":
			return {"pos": Vector2(-21.8, -37.66), "scale": Vector2(0.78, 0.78), "head_offset": Vector2.ZERO, "die_offset": Vector2.ZERO, "arm_offset": Vector2(6.99, -7.93), "armor_offset": Vector2.ZERO, "arm_part": "baiguling_banner_arm.png", "head_part": "baiguling_banner_head.png"}
		"canal_netter":
			return {"pos": Vector2(0.0, -29.6), "scale": Vector2(0.78, 0.78), "head_offset": Vector2(44.0, 14.0), "die_offset": Vector2.ZERO, "arm_offset": Vector2(-6.0, -14.0), "armor_offset": Vector2.ZERO, "arm_part": "canal_netter_arm.png", "head_part": "canal_netter_head.png"}
		"canal_sailor":
			return {"pos": Vector2(0.0, -29.6), "scale": Vector2(0.78, 0.78), "head_offset": Vector2(44.0, 14.0), "die_offset": Vector2.ZERO, "arm_offset": Vector2(-6.0, -14.0), "armor_offset": Vector2(0.0, -48.0), "arm_part": "canal_sailor_arm.png", "head_part": "canal_sailor_head.png"}
		"canal_lifeguard":
			return {"pos": Vector2(0.0, -29.6), "scale": Vector2(0.78, 0.78), "head_offset": Vector2(44.0, 14.0), "die_offset": Vector2.ZERO, "arm_offset": Vector2(-6.0, -14.0), "armor_offset": Vector2(0.0, -48.0), "arm_part": "canal_lifeguard_arm.png", "head_part": "canal_lifeguard_head.png"}
		"canal_diver":
			return {"pos": Vector2(0.0, -29.6), "scale": Vector2(0.78, 0.78), "head_offset": Vector2(44.0, 14.0), "die_offset": Vector2.ZERO, "arm_offset": Vector2(-6.0, -14.0), "armor_offset": Vector2.ZERO, "arm_part": "canal_diver_arm.png", "head_part": "canal_diver_head.png"}
		"canal_harpooner":
			return {"pos": Vector2(0.0, -29.6), "scale": Vector2(0.78, 0.78), "head_offset": Vector2(44.0, 14.0), "die_offset": Vector2.ZERO, "arm_offset": Vector2(-6.0, -14.0), "armor_offset": Vector2.ZERO, "arm_part": "canal_harpooner_arm.png", "head_part": "canal_harpooner_head.png"}
		"pansidong_webber":
			return {"pos": Vector2(-10.6, -21.7), "scale": Vector2(0.78, 0.78), "head_offset": Vector2(44.0, 14.0), "die_offset": Vector2.ZERO, "arm_offset": Vector2(-6.0, -14.0), "armor_offset": Vector2(0.0, -48.0), "arm_part": "pansidong_arm.png", "head_part": "pansidong_head.png"}
		"pansidong_scout":
			return {"pos": Vector2(0.0, -29.6), "scale": Vector2(0.78, 0.78), "head_offset": Vector2(44.0, 14.0), "die_offset": Vector2.ZERO, "arm_offset": Vector2(-6.0, -14.0), "armor_offset": Vector2.ZERO, "arm_part": "pansidong_scout_arm.png", "head_part": "pansidong_scout_head.png"}
		"pansidong_cocoon":
			return {"pos": Vector2(0.0, -32.7), "scale": Vector2(0.78, 0.78), "head_offset": Vector2(44.0, 14.0), "die_offset": Vector2.ZERO, "arm_offset": Vector2(-6.0, -14.0), "armor_offset": Vector2(0.0, -48.0), "arm_part": "pansidong_cocoon_arm.png", "head_part": "pansidong_cocoon_head.png"}
		"pansidong_queen":
			return {"pos": Vector2(0.0, -37.4), "scale": Vector2(0.78, 0.78), "head_offset": Vector2(44.0, 14.0), "die_offset": Vector2.ZERO, "arm_offset": Vector2(-5.85, -19.07), "armor_offset": Vector2.ZERO, "arm_part": "pansidong_queen_arm.png", "head_part": "pansidong_queen_head.png"}
		"pansidong_spinner":
			return {"pos": Vector2(0.0, -29.6), "scale": Vector2(0.78, 0.78), "head_offset": Vector2(44.0, 14.0), "die_offset": Vector2.ZERO, "arm_offset": Vector2(-6.0, -14.0), "armor_offset": Vector2.ZERO, "arm_part": "pansidong_spinner_arm.png", "head_part": "pansidong_spinner_head.png"}
		"pansidong_rappler":
			return {"pos": Vector2(0.0, -41.1), "scale": Vector2(0.78, 0.78), "head_offset": Vector2(44.0, 14.0), "die_offset": Vector2.ZERO, "arm_offset": Vector2(-6.0, -14.0), "armor_offset": Vector2.ZERO, "arm_part": "pansidong_rappler_arm.png", "head_part": "pansidong_rappler_head.png"}
		"pansidong_guard":
			return {"pos": Vector2(0.0, -29.6), "scale": Vector2(0.78, 0.78), "head_offset": Vector2(44.0, 14.0), "die_offset": Vector2.ZERO, "arm_offset": Vector2(-6.0, -14.0), "armor_offset": Vector2(0.0, -48.0), "arm_part": "pansidong_guard_arm.png", "head_part": "pansidong_guard_head.png"}
		"pansidong_shaman":
			return {"pos": Vector2(0.0, -29.6), "scale": Vector2(0.78, 0.78), "head_offset": Vector2(44.0, 14.0), "die_offset": Vector2.ZERO, "arm_offset": Vector2(-6.0, -14.0), "armor_offset": Vector2.ZERO, "arm_part": "pansidong_shaman_arm.png", "head_part": "pansidong_shaman_head.png"}
		"pansidong_spiderling":
			return {"pos": Vector2(0.0, -14.0), "scale": Vector2(0.78, 0.78), "head_offset": Vector2(36.0, 12.0), "die_offset": Vector2.ZERO, "arm_offset": Vector2(-4.0, -10.0), "armor_offset": Vector2.ZERO, "arm_part": "pansidong_spiderling_arm.png", "head_part": "pansidong_spiderling_head.png"}
		"peashooter_zombie", "gatling_zombie", "wallnut_zombie", "jalapeno_zombie":
			return {"pos": Vector2(-22.6, -13.0), "scale": Vector2(0.78, 0.78), "head_offset": Vector2(34.0, 12.0), "die_offset": Vector2.ZERO, "arm_offset": Vector2(-6.0, -14.0), "armor_offset": Vector2(-6.0, -44.0), "arm_part": "zombie_arm.png", "head_part": base_id + "_head.png"}
		_:
			return {}


static func get_trait_label(zombie_id: String) -> String:
	match zombie_id:
		"baiguling_lord": return "三式破阵 · 刀势三层、蓄力破势；破甲单路"
		"red_eye_tyrant": return "双锤暴君 · 震势三层、双锤连砸/裂地重锤；蓄力可打断"
		"baiguling_acolyte": return "同根骨火 · 相邻同种植物连锁；破冠失法"
		"garden_fire_breather": return "蓄火吐焰融冰 · 火引爆油葫芦/冰呛烟打断"
		"garden_face_changer": return "红白黑变脸 · 提速/扇挡/减伤抗击退"
		"garden_stilt_walker": return "高跷跨矮与普通坚果 · 高坚果拦停/风与黄油断跷"
		"garden_tanghulu": return "5串糖浆标枪·空靶重敲/怕火烧靶与保护伞"
		"garden_taiji": return "阴阳分劲：邻行搭档分摊单体伤害，可断线"
		"canal_netter": return "越盾连绳·3咬甩兜泼水"
		"pansidong_webber": return "蛛笠·破笠留网封格"
		"pansidong_scout": return "盘丝抗减速"
		"pansidong_cocoon": return "卵甲·破茧双孵(惧火)"
		"pansidong_queen": return "蛛母·裹茧铺网/半血产卵"
		"pansidong_spinner": return "吐丝滞攻·捕弹丝帘"
		"pansidong_rappler": return "标点空降·弱风/伞/火"
		"pansidong_guard": return "重盾·5弹反震/抛投可绕"
		"pansidong_shaman": return "幽灯护体/引魂幽灯"
		"pansidong_spiderling": return "疾行·啃墙换道"
		"peashooter_zombie": return "远程单发豌豆射击植物（坚果可挡）"
		"gatling_zombie": return "四连发豌豆火力压制无防列"
		"wallnut_zombie": return "坚果头甲·只扛伤，不啃咬"
		"jalapeno_zombie": return "受阻／中路／低血点火·同排爆炸"
		_: return ""


static func is_dlc_armored(zombie_id: String) -> bool:
	return ARMOR_STYLE.has(zombie_id)


static func get_armor_part_file(zombie_id: String, suffix: String) -> String:
	if EXTRA_ARMOR_PREFIX.has(zombie_id):
		return "%s_%s.png" % [str(EXTRA_ARMOR_PREFIX[zombie_id]), suffix]
	if not ARMOR_STYLE.has(zombie_id):
		return ""
	var prefix := str((ARMOR_STYLE[zombie_id] as Dictionary).get("prefix", ""))
	return "%s_%s.png" % [prefix, suffix] if prefix != "" else ""
