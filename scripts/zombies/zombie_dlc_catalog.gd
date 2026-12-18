extends RefCounted
class_name ZombieDlcCatalog

## 定制地图僵尸（失落雨林 / 中式园林 / 白骨岭 / 运河泳池）视觉布局、碎甲部件与受击材质映射（纯数据，无 Autoload 引用）

const DEATH_BASE_ALIAS := {
	"rainforest_totem": "rainforest_totem",
	"rainforest_scout": "rainforest_scout",
	"garden_official": "garden_official",
	"garden_lantern": "garden_official",
	"baiguling_skull": "baiguling_skull",
	"baiguling_banner": "baiguling_banner",
	"canal_netter": "canal_netter",
	"canal_sailor": "canal_sailor",
	"canal_lifeguard": "canal_lifeguard",
	"canal_diver": "canal_diver",
	"canal_harpooner": "canal_harpooner",
}

const NO_HEAD_DROP := [
	"rainforest_totem",
	"rainforest_scout",
	"garden_official",
	"garden_lantern",
	"baiguling_skull",
	"baiguling_banner",
	"canal_netter",
	"canal_sailor",
	"canal_lifeguard",
	"canal_diver",
	"canal_harpooner",
]

const ARMOR_STYLE := {
	"rainforest_totem": {"sfx": "hit_plastic", "chip": Color(0.56, 0.42, 0.24), "prefix": "rainforest_totem"},
	"garden_official": {"sfx": "hit_plastic", "chip": Color(0.86, 0.24, 0.22), "prefix": "garden_official"},
	"garden_lantern": {"sfx": "hit_metal", "chip": Color(0.38, 0.64, 0.56), "prefix": "garden_lantern"},
	"baiguling_skull": {"sfx": "hit_plastic", "chip": Color(0.86, 0.84, 0.78), "prefix": "baiguling_skull"},
	"canal_sailor": {"sfx": "hit_metal", "chip": Color(0.58, 0.42, 0.28), "prefix": "canal_sailor"},
	"canal_lifeguard": {"sfx": "hit_plastic", "chip": Color(0.92, 0.36, 0.30), "prefix": "canal_lifeguard"},
}

const PART_FILE_MAP := {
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
}


static func get_layout(base_id: String) -> Dictionary:
	match base_id:
		"rainforest_totem":
			return {"pos": Vector2(-12.0, -22.0), "scale": Vector2(0.78, 0.78), "head_offset": Vector2(44.0, 14.0), "die_offset": Vector2.ZERO, "arm_offset": Vector2(-6.0, -14.0), "armor_offset": Vector2(0.0, -48.0), "arm_part": "rainforest_arm.png", "head_part": "rainforest_head.png"}
		"rainforest_scout":
			return {"pos": Vector2(-21.8, -36.1), "scale": Vector2(0.78, 0.78), "head_offset": Vector2(44.0, 14.0), "die_offset": Vector2.ZERO, "arm_offset": Vector2(-8.0, -16.0), "armor_offset": Vector2.ZERO, "arm_part": "rainforest_arm.png", "head_part": "rainforest_head.png"}
		"garden_official", "garden_lantern":
			return {"pos": Vector2(-12.0, -22.0), "scale": Vector2(0.78, 0.78), "head_offset": Vector2(44.0, 14.0), "die_offset": Vector2.ZERO, "arm_offset": Vector2(-6.0, -14.0), "armor_offset": Vector2(0.0, -48.0), "arm_part": "garden_arm.png", "head_part": "garden_head.png"}
		"baiguling_skull":
			return {"pos": Vector2(-12.0, -22.0), "scale": Vector2(0.78, 0.78), "head_offset": Vector2(44.0, 14.0), "die_offset": Vector2.ZERO, "arm_offset": Vector2(-6.0, -14.0), "armor_offset": Vector2(0.0, -48.0), "arm_part": "baiguling_arm.png", "head_part": "baiguling_head.png"}
		"baiguling_banner":
			return {"pos": Vector2(-21.8, -36.1), "scale": Vector2(0.78, 0.78), "head_offset": Vector2(44.0, 14.0), "die_offset": Vector2.ZERO, "arm_offset": Vector2(-8.0, -16.0), "armor_offset": Vector2.ZERO, "arm_part": "baiguling_arm.png", "head_part": "baiguling_head.png"}
		"canal_netter":
			return {"pos": Vector2(-12.0, -22.0), "scale": Vector2(0.78, 0.78), "head_offset": Vector2(44.0, 14.0), "die_offset": Vector2.ZERO, "arm_offset": Vector2(-6.0, -14.0), "armor_offset": Vector2.ZERO, "arm_part": "canal_netter_arm.png", "head_part": "canal_netter_head.png"}
		"canal_sailor":
			return {"pos": Vector2(-12.0, -22.0), "scale": Vector2(0.78, 0.78), "head_offset": Vector2(44.0, 14.0), "die_offset": Vector2.ZERO, "arm_offset": Vector2(-6.0, -14.0), "armor_offset": Vector2(0.0, -48.0), "arm_part": "canal_sailor_arm.png", "head_part": "canal_sailor_head.png"}
		"canal_lifeguard":
			return {"pos": Vector2(-12.0, -22.0), "scale": Vector2(0.78, 0.78), "head_offset": Vector2(44.0, 14.0), "die_offset": Vector2.ZERO, "arm_offset": Vector2(-6.0, -14.0), "armor_offset": Vector2(0.0, -48.0), "arm_part": "canal_lifeguard_arm.png", "head_part": "canal_lifeguard_head.png"}
		"canal_diver":
			return {"pos": Vector2(-12.0, -22.0), "scale": Vector2(0.78, 0.78), "head_offset": Vector2(44.0, 14.0), "die_offset": Vector2.ZERO, "arm_offset": Vector2(-6.0, -14.0), "armor_offset": Vector2.ZERO, "arm_part": "canal_diver_arm.png", "head_part": "canal_diver_head.png"}
		"canal_harpooner":
			return {"pos": Vector2(-12.0, -22.0), "scale": Vector2(0.78, 0.78), "head_offset": Vector2(44.0, 14.0), "die_offset": Vector2.ZERO, "arm_offset": Vector2(-6.0, -14.0), "armor_offset": Vector2.ZERO, "arm_part": "canal_harpooner_arm.png", "head_part": "canal_harpooner_head.png"}
		_:
			return {}


static func is_dlc_armored(zombie_id: String) -> bool:
	return ARMOR_STYLE.has(zombie_id)


static func get_armor_part_file(zombie_id: String, suffix: String) -> String:
	if not ARMOR_STYLE.has(zombie_id):
		return ""
	var prefix := str((ARMOR_STYLE[zombie_id] as Dictionary).get("prefix", ""))
	return "%s_%s.png" % [prefix, suffix] if prefix != "" else ""
