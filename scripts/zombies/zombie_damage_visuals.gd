extends RefCounted
class_name ZombieDamageVisuals

## 僵尸受损状态视觉引擎：原生精灵图分级护甲破损 (_dmg1/_dmg2)、原版断臂动画 (_armless) 与材质受击音映射

const PART_FILE_MAP := {
	"arm_debris": "zombie_arm.png",
	"head_debris": "zombie_head.png",
	"arm_wound": "zombie_arm_upper.png",
	"cone_dmg1": "cone_dmg1.png",
	"cone_dmg2": "cone_dmg2.png",
	"frost_cone_dmg1": "frost_cone_dmg1.png",
	"frost_cone_dmg2": "frost_cone_dmg2.png",
	"frost_cone_broken": "frost_cone_broken.png",
	"bucket_dmg1": "bucket_dmg1.png",
	"bucket_dmg2": "bucket_dmg2.png",
	"frost_bucket_dmg1": "frost_bucket_dmg1.png",
	"frost_bucket_dmg2": "frost_bucket_dmg2.png",
	"frost_bucket_broken": "frost_bucket_broken.png",
	"newspaper_torn": "newspaper_broken.png",
	"yeti_crest": "yeti_head.png",
}

const TRANSIENT_ANIMS := ["jump", "open", "lost_paper", "summon", "smash", "smash_alt", "throw", "throw_armless", "pop", "place_ladder", "dig", "emerge", "emerge_nopick", "dizzy", "dizzy_nopick", "shoot", "fire_breath", "fire_breath_armless", "oil_panic", "oil_panic_armless", "face_swap", "face_swap_armless", "taiji_guard", "taiji_guard_armless", "net_cast", "net_smash", "harpoon_thrust", "whistle", "whistle_alt", "whistle_armless", "whistle_alt_armless"]

static var _tex_cache: Dictionary = {}


static func get_part_texture(part_id: String) -> Texture2D:
	if _tex_cache.has(part_id):
		return _tex_cache[part_id] as Texture2D
	var mapped := str(ZombieDlcCatalog.PART_FILE_MAP.get(part_id, PART_FILE_MAP.get(part_id, part_id + ".png")))
	for base_dir: String in ["res://assets/zombies/parts/", "res://assets/zombies/_parts/"]:
		var p := base_dir + mapped
		if ResourceLoader.exists(p):
			var tex := load(p) as Texture2D
			if tex != null:
				_tex_cache[part_id] = tex
				return tex
	return null


static func get_broken_armor_texture(zombie_id: String) -> Texture2D:
	var dlc_f := ZombieDlcCatalog.get_armor_part_file(zombie_id, "broken")
	if dlc_f != "":
		return get_part_texture(dlc_f.get_basename())
	if zombie_id == "frost_bucket":
		return get_part_texture("frost_bucket_broken")
	if zombie_id == "frost_cone":
		return get_part_texture("frost_cone_broken")
	if "bucket" in zombie_id:
		return get_part_texture("bucket_dmg2")
	if "newspaper" in zombie_id:
		return get_part_texture("newspaper_torn")
	return get_part_texture("cone_dmg2")


static func compute_armor_stage(zb: Node) -> int:
	if zb == null or zb.get("zombie_data") == null:
		return 0
	var zd: Resource = zb.get("zombie_data") as Resource
	if not bool(zd.get("is_armored")):
		return 0
	if bool(zb.get("armor_broken")) or float(zb.get("current_armor_health")) <= 0.0:
		return 3
	var max_arm := maxf(1.0, float(zd.get("armor_health")) * float(zb.get("custom_hp_mult")))
	var ratio := float(zb.get("current_armor_health")) / max_arm
	if ratio >= 0.66:
		return 0
	if ratio >= 0.33:
		return 1
	return 2


static func init_zombie_visuals(zb: Node) -> void:
	if zb == null:
		return
	zb.set("armor_damage_stage", 0)
	var ov := zb.get_node_or_null("DamageOverlay") as Sprite2D
	if ov:
		ov.visible = false
	var wound := zb.get_node_or_null("ArmWoundMark") as Sprite2D
	if wound:
		wound.visible = false
	var crest := zb.get_node_or_null("YetiCrest") as Sprite2D
	if crest:
		crest.visible = false
	var anim := zb.get("anim_sprite") as AnimatedSprite2D
	if anim:
		zb.set_meta("_base_sprite_scale", anim.scale)
		anim.rotation = 0.0
		anim.skew = 0.0


static func sync_damage_state(zb: Node) -> void:
	if zb == null or zb.get("zombie_data") == null:
		return
	if zb is ZombieBase and ZombieFrostRoller.is_roller(zb):
		ZombieFrostRoller.sync_damage(zb); return
	if ZombieSpecialTraits.update_zomboni_visual(zb):
		return
	var zd: Resource = zb.get("zombie_data") as Resource
	var zid := ZombieMarshalVisuals.asset_id(zb as ZombieBase) if zb is ZombieBase else str(zd.get("zombie_id"))
	var prev_stage := int(zb.get("armor_damage_stage"))
	var new_stage := compute_armor_stage(zb)
	zb.set("armor_damage_stage", new_stage)

	var ov := zb.get_node_or_null("DamageOverlay") as Sprite2D
	if ov != null:
		ov.visible = false
	var wound := zb.get_node_or_null("ArmWoundMark") as Sprite2D
	if wound != null:
		wound.visible = false

	if new_stage in [1, 2] and new_stage > prev_stage and not (zb.has_method("is_hidden_in_fog") and bool(zb.call("is_hidden_in_fog"))):
		var layout := ZombieVisualAssets.get_sprite_layout(zid)
		var z_scale: Vector2 = zb.get("scale") if zb.get("scale") is Vector2 else Vector2.ONE
		var chip_pos: Vector2 = (zb.get("position") as Vector2) + (layout.get("armor_offset", Vector2(0, -48)) as Vector2) * z_scale
		_spawn_armor_chips(zb.get_parent(), chip_pos, zid)

	var anim := zb.get("anim_sprite") as AnimatedSprite2D
	if anim == null or anim.sprite_frames == null:
		return
	if not ZombieMechanicAnimHelper.uses_procedural_gait(zb):
		anim.rotation = 0.0
	if BossPatrolAnimHelper.sync_damage_pose(zb as ZombieBase) or ZombieQueenVisuals.sync_damage_pose(zb as ZombieBase) or ZombieMarshalVisuals.sync_damage_pose(zb as ZombieBase) or ZombieLongneck.sync_damage(zb as ZombieBase) or ZombieBoneAcolyte.sync_damage(zb as ZombieBase) or ZombieBoneLord.sync_damage(zb as ZombieBase) or ZombieRedEyeTyrant.sync_damage(zb as ZombieBase): return
	if ZombieTackleCaptain.is_captain(zb as ZombieBase): ZombieTackleCaptain.sync_damage(zb as ZombieBase); return
	if ZombieEarlyBossVisuals.is_early_humanoid(zb as ZombieBase): ZombieEarlyBossVisuals.sync_damage(zb as ZombieBase); return
	if str(anim.animation) in TRANSIENT_ANIMS or ZombieCanalCombatVisuals.is_baked_transient(str(anim.animation)) or ZombieNewMechVisuals.is_transient(str(anim.animation)):
		return
	var base_act := ZombieTraits.get_eat_anim(zb) if (bool(zb.get("is_eating")) or bool(zb.get_meta("charmed_duel_active", false))) else ZombieTraits.get_walk_anim(zb)
	var target_anim := get_anim_name(zb, base_act)
	if anim.sprite_frames.has_animation(target_anim) and anim.animation != target_anim:
		play_preserve_progress(anim, target_anim)


static func play_preserve_progress(anim: AnimatedSprite2D, target_anim: String) -> void:
	if anim == null or anim.sprite_frames == null or not anim.sprite_frames.has_animation(target_anim):
		return
	var prev_frame := anim.frame
	var prev_prog := anim.frame_progress
	anim.play(target_anim)
	var cnt := anim.sprite_frames.get_frame_count(target_anim)
	if cnt > 0:
		anim.set_frame_and_progress(prev_frame % cnt, prev_prog)


static func get_anim_name(zb: Node, base_action: String) -> String:
	if zb == null:
		return base_action
	var anim := zb.get("anim_sprite") as AnimatedSprite2D
	if anim == null or anim.sprite_frames == null:
		return base_action
	var sf := anim.sprite_frames
	if ZombieTackleCaptain.is_captain(zb as ZombieBase): return ZombieTackleCaptain.action(zb as ZombieBase, "eat" if base_action.begins_with("eat") else "walk")
	if ZombieEarlyBossVisuals.is_early_humanoid(zb as ZombieBase): return ZombieEarlyBossVisuals.action(zb as ZombieBase, "eat" if base_action.begins_with("eat") else "walk")
	if ZombieLongneck.is_longneck(zb as ZombieBase): return ZombieLongneck.anim_name(zb as ZombieBase,base_action)
	if ZombieBoneAcolyte.is_acolyte(zb as ZombieBase): return ZombieBoneAcolyte.anim_name(zb as ZombieBase,base_action)
	if ZombieBoneLord.is_lord(zb as ZombieBase): return ZombieBoneLord.anim_name(zb as ZombieBase,base_action)
	if ZombieRedEyeTyrant.is_tyrant(zb as ZombieBase): return ZombieRedEyeTyrant.anim_name(zb as ZombieBase,base_action)
	if ZombieNewMechVisuals.is_new_mech(zb as ZombieBase): return ZombieNewMechVisuals.resolve_anim(zb as ZombieBase, base_action)
	var stage := int(zb.get("armor_damage_stage"))
	if stage == 3:
		var zd := zb.get("zombie_data") as ZombieData
		# The armless sheet has an intact head, so preserve the cracked shell.
		if zd != null and zd.trait_id == "zbot_wallnut" and sf.has_animation(base_action + "_dmg2"):
			return base_action + "_dmg2"
	if bool(zb.get("arm_dropped")) and sf.has_animation(base_action + "_armless"):
		return base_action + "_armless"
	if stage in [1, 2]:
		var dmg_anim := "%s_dmg%d" % [base_action, stage]
		if sf.has_animation(dmg_anim):
			return dmg_anim
	return base_action


static func get_hit_sfx_id(zb: Node, damage_type: String) -> String:
	if zb != null and float(zb.get("current_armor_health")) > 0.0 and zb.get("zombie_data") != null:
		var zid := str((zb.get("zombie_data") as Resource).get("zombie_id"))
		if ZombieDlcCatalog.ARMOR_STYLE.has(zid):
			return str((ZombieDlcCatalog.ARMOR_STYLE[zid] as Dictionary)["sfx"])
		if "bucket" in zid or "screendoor" in zid or zid in ["ladder", "catapult", "bobsled", "lightning_rod", "cleanser_monk", "frontyard_tackle_captain"]:
			return "hit_metal"
		if zid == "frost_rime_guard":
			return "hit_ice"
		if "newspaper" in zid:
			return "hit_paper"
		return "hit_plastic"
	return "hit_ice" if damage_type == "ice" else "hit_flesh"


static func _spawn_armor_chips(parent: Node, pos: Vector2, zid: String) -> void:
	if parent == null:
		return
	var col := (ZombieDlcCatalog.ARMOR_STYLE[zid] as Dictionary)["chip"] as Color if ZombieDlcCatalog.ARMOR_STYLE.has(zid) else (Color(0.55, 0.90, 1.0) if zid == "mirror_magician" else (Color(0.95, 0.94, 0.85) if "newspaper" in zid else (Color(0.58, 0.86, 1.0) if "frost" in zid else (Color(0.75, 0.78, 0.82) if ("bucket" in zid or "screendoor" in zid or zid in ["lightning_rod", "cleanser_monk"]) else Color(0.96, 0.56, 0.16)))))
	for i: int in range(4):
		var chip := ColorRect.new()
		chip.size = Vector2(5, 4); chip.color = col; chip.position = pos; chip.z_index = 7
		parent.add_child(chip)
		var tw := chip.create_tween().set_parallel(true)
		tw.tween_property(chip, "position", pos + Vector2(randf_range(-24, 28), randf_range(-28, 12)), 0.28)
		tw.tween_property(chip, "modulate:a", 0.0, 0.28)
		tw.chain().tween_callback(chip.queue_free)
