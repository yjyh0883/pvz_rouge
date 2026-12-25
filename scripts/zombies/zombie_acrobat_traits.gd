extends RefCounted
class_name ZombieAcrobatTraits

## 中式园林杂技僵尸总调度（川剧变脸 / 踩高跷 + 转发吐火杂耍 ZombieFireBreather）
## 零 Autoload 与零 ZombieBase 静态引用，兼容独立 --script 数据校验。

const MASK_ORDER: Array[String] = ["red", "white", "black"]
const MASK_CYCLE_SEC := 6.0
const MASK_HP_STEP := 0.30
const FACE_SWAP_SEC := 0.4
const RED_SPEED_MULT := 1.35
const RED_DMG_MULT := 1.15
const BLACK_DMG_MULT := 0.65
const STILT_FALL_STUN_SEC := 1.5
const TALL_BLOCKER_IDS: Array[String] = ["tall_nut", "giant_wallnut"]
const WHITE_BYPASS_TYPES: Array[String] = ["fume", "lob", "burn", "trap", "spike", "electric"]


static func _trait_id(zb: Node) -> String:
	if zb == null or not is_instance_valid(zb):
		return ""
	var zd := zb.get("zombie_data") as ZombieData
	return zd.trait_id if zd != null else ""


static func _state(zb: Node) -> Dictionary:
	var raw: Variant = zb.get("trait_state")
	if raw is Dictionary:
		return raw as Dictionary
	var created: Dictionary = {}
	zb.set("trait_state", created)
	return created


static func get_mask_anim(zb: Node, base_action: String) -> String:
	var mask := str(_state(zb).get("mask_name", "red"))
	return base_action + "_white" if mask == "white" else (base_action + "_black" if mask == "black" else base_action)


static func _play_anim(zb: Node, anim_name: String) -> void:
	var sp := zb.get("anim_sprite") as AnimatedSprite2D
	if sp == null or sp.sprite_frames == null:
		return
	var target := anim_name + "_armless" if (bool(zb.get("arm_dropped")) and sp.sprite_frames.has_animation(anim_name + "_armless")) else anim_name
	if sp.sprite_frames.has_animation(target):
		sp.play(target)


static func _set_tint(zb: Node, key: String, col: Color) -> void:
	var tc: Variant = zb.get("tint_comp")
	var sp := zb.get("anim_sprite") as AnimatedSprite2D
	if tc != null and sp != null:
		(tc as Object).call("set_factor", key, col, sp)


static func _popup(zb: Node2D, text: String, col: Color) -> void:
	if zb == null or zb.get_parent() == null:
		return
	if zb.has_method("is_hidden_in_fog") and bool(zb.call("is_hidden_in_fog")):
		return
	FeedbackFX.spawn_floating_text(zb.get_parent(), zb.position + Vector2(0.0, -64.0), text, col, 16)


static func is_on_stilts(zb: Node) -> bool:
	return _trait_id(zb) == "stilt_walker" and not bool(zb.get("armor_broken")) and float(zb.get("current_armor_health")) > 0.0


static func is_knockback_immune(zb: Node) -> bool:
	return _trait_id(zb) == "face_changer" and str(_state(zb).get("mask_name", "red")) == "black"


static func get_damage_mult(zb: Node, _damage_type: String) -> float:
	if _trait_id(zb) != "face_changer":
		return 1.0
	var mask := str(_state(zb).get("mask_name", "red"))
	return RED_DMG_MULT if mask == "red" else (BLACK_DMG_MULT if mask == "black" else 1.0)


static func on_spawn(zb: Node) -> void:
	var tr := _trait_id(zb)
	if tr == "fire_breather":
		ZombieFireBreather.on_spawn(zb)
	elif tr == "face_changer":
		var st := _state(zb)
		st["mask_idx"] = 0
		st["mask_name"] = "red"
		st["mask_t"] = MASK_CYCLE_SEC
		st["mask_hp_marks"] = 0
		st["face_swap_t"] = 0.0
		st["white_deflect_ready"] = false
		_apply_mask(zb, "red")
	elif tr == "stilt_walker":
		_state(zb)["stilts_broken_done"] = false
	elif tr == "tanghulu_throw":
		ZombieGardenTanghulu.on_spawn(zb)
	elif tr == "taiji_balance":
		ZombieGardenTaiji.on_spawn(zb)


static func on_before_bite(zb: Node, plant: Node) -> Variant:
	if _trait_id(zb) != "stilt_walker" or not is_on_stilts(zb) or plant == null:
		return null
	return false if _is_tall_blocker(zb, plant) else true


static func _is_tall_blocker(zb: Node, plant: Node) -> bool:
	var pd := plant.get("plant_data") as PlantData
	if pd != null and pd.plant_id in TALL_BLOCKER_IDS:
		return true
	var tree := zb.get_tree()
	var grid := tree.get_first_node_in_group("grid_manager") as GridManager if tree != null else null
	if grid != null and plant.get("grid_pos") is Vector2i:
		var gp: Vector2i = plant.get("grid_pos") as Vector2i
		var cell := grid.get_cell(gp.y, gp.x)
		if cell != null and cell.current_plant != null and is_instance_valid(cell.current_plant):
			var mpd := cell.current_plant.get("plant_data") as PlantData
			if mpd != null and mpd.plant_id in TALL_BLOCKER_IDS:
				return true
	return false


static func process_state(zb: Node, delta: float) -> Variant:
	var tr := _trait_id(zb)
	if tr == "tanghulu_throw":
		return ZombieGardenTanghulu.process_state(zb as Node2D, delta)
	if tr == "taiji_balance":
		return ZombieGardenTaiji.process_state(zb as Node2D, delta)
	if tr == "fire_breather":
		return ZombieFireBreather.process_state(zb as Node2D, delta)
	if tr == "face_changer":
		var st := _state(zb)
		var swap_t := float(st.get("face_swap_t", 0.0))
		if swap_t > 0.0:
			swap_t -= delta
			st["face_swap_t"] = swap_t
			if swap_t <= 0.0:
				_play_anim(zb, get_mask_anim(zb, "eat" if bool(zb.get("is_eating")) else "walk"))
			return true
		var mt := float(st.get("mask_t", MASK_CYCLE_SEC)) - delta * BiomeEnvCombatHooks.get_face_swap_rate_mult(zb)
		st["mask_t"] = mt
		if mt <= 0.0:
			_advance_mask(zb as Node2D)
			return true
	return null


static func _advance_mask(zb: Node2D) -> void:
	var st := _state(zb)
	var next_idx := (int(st.get("mask_idx", 0)) + 1) % MASK_ORDER.size()
	var mask := MASK_ORDER[next_idx]
	st["mask_idx"] = next_idx
	st["mask_name"] = mask
	st["mask_t"] = MASK_CYCLE_SEC
	st["face_swap_t"] = FACE_SWAP_SEC
	st["white_deflect_ready"] = (mask == "white")
	_apply_mask(zb, mask)
	_play_anim(zb, "face_swap")
	var msg := "红脸提速!" if mask == "red" else ("白脸扇挡!" if mask == "white" else "黑脸铁骨!")
	var col := Color(1.0, 0.42, 0.36) if mask == "red" else (Color(0.94, 0.96, 1.0) if mask == "white" else Color(0.76, 0.80, 0.96))
	_popup(zb, msg, col)


static func _apply_mask(zb: Node, mask: String) -> void:
	zb.call("set_speed_factor", "face_mask", RED_SPEED_MULT if mask == "red" else 1.0)
	var col := Color(1.06, 0.96, 0.96) if mask == "red" else (Color(1.03, 1.04, 1.08) if mask == "white" else Color(0.90, 0.90, 0.96))
	_set_tint(zb, "face_mask", col)


static func try_deflect_projectile(proj: Node, zb: Node) -> bool:
	if proj == null or _trait_id(zb) != "face_changer":
		return false
	var st := _state(zb)
	if str(st.get("mask_name", "")) != "white" or not bool(st.get("white_deflect_ready", false)):
		return false
	if bool(proj.get("is_lobbed")) or float(proj.get("max_travel")) > 0.0:
		return false
	if str(proj.get("damage_type_override")) in WHITE_BYPASS_TYPES:
		return false
	st["white_deflect_ready"] = false
	var z2d := zb as Node2D
	if z2d != null and z2d.get_parent() != null:
		FeedbackFX.spawn_ring_burst(z2d.get_parent(), z2d.position + Vector2(-18.0, -24.0), Color(0.95, 0.97, 1.0, 0.90), 42.0, 0.22)
		_popup(z2d, "扇挡!", Color(0.96, 0.98, 1.0))
	proj.queue_free()
	return true


static func on_damaged(zb: Node, _hp_dmg: float, damage_type: String) -> void:
	var tr := _trait_id(zb)
	if tr == "tanghulu_throw":
		ZombieGardenTanghulu.on_damaged(zb, damage_type); return
	if tr == "fire_breather":
		ZombieFireBreather.on_damaged(zb, damage_type)
	elif tr == "face_changer":
		var zd := zb.get("zombie_data") as ZombieData
		if zd == null or float(zb.get("current_health")) <= 0.0 or bool(zb.get("is_stunned")):
			return
		var max_hp := maxf(1.0, zd.max_health * float(zb.get("custom_hp_mult")))
		var marks := int(floor(clampf(1.0 - float(zb.get("current_health")) / max_hp, 0.0, 1.0) / MASK_HP_STEP))
		var st := _state(zb)
		if marks > int(st.get("mask_hp_marks", 0)):
			st["mask_hp_marks"] = marks
			_advance_mask(zb as Node2D)


static func break_stilts_external(zb: Node, msg: String = "断跷!") -> void:
	if is_on_stilts(zb): _break_stilts(zb as Node2D, msg)


static func on_armor_broken(zb: Node) -> void:
	if _trait_id(zb) == "stilt_walker":
		_break_stilts(zb as Node2D, "断跷!")


static func on_blover_gust(zb: Node) -> void:
	if is_on_stilts(zb):
		_break_stilts(zb as Node2D, "吹断高跷!")


static func on_stun(zb: Node, source: String) -> void:
	if _trait_id(zb) == "taiji_balance":
		ZombieGardenTaiji.on_stun(zb)
	if is_on_stilts(zb) and "butter" in source:
		_break_stilts(zb as Node2D, "黄油断跷!")


static func _break_stilts(zb: Node2D, msg: String) -> void:
	if zb == null:
		return
	var st := _state(zb)
	if bool(st.get("stilts_broken_done", false)):
		return
	st["stilts_broken_done"] = true
	st["helmet_lost"] = true
	zb.set("current_armor_health", 0.0)
	zb.set("armor_broken", true)
	_play_anim(zb, "eat_alt" if bool(zb.get("is_eating")) else "walk_alt")
	_popup(zb, msg, Color(1.0, 0.84, 0.34))
	Sfx.play("armor_break", 0.08)
	if zb.get_parent() != null:
		FeedbackFX.shake_node(zb.get_parent(), 2.5, 0.14)
	if bool(zb.get("is_stunned")):
		zb.set("stun_timer", maxf(float(zb.get("stun_timer")), STILT_FALL_STUN_SEC))
	else:
		zb.call("apply_stun", STILT_FALL_STUN_SEC, "stilt_fall")


static func on_death(zb: Node) -> void:
	var tr := _trait_id(zb)
	if tr == "fire_breather":
		ZombieFireBreather.on_death(zb)
