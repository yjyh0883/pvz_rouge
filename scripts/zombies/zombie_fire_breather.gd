extends RefCounted
class_name ZombieFireBreather

## 吐火杂耍僵尸机制（蓄火预警 / 短程焰锥融冰 / 冰系呛烟打断 / 火系引爆油葫芦炸伤周围僵尸并轻灼植物）
## 零 Autoload 与零 ZombieBase 静态引用，兼容独立 --script 数据校验。

const FIRE_BREATH_CD := 4.8
const FIRE_WINDUP_SEC := 0.7
const FIRE_RANGE_PX := 180.0
const FIRE_PLANT_DMG := 38.0
const FIRE_COUGH_STUN_SEC := 1.8
const OIL_PANIC_SEC := 0.4
const OIL_BLAST_RADIUS_Z := 160.0
const OIL_BLAST_ZOMBIE_DMG := 220.0
const OIL_BLAST_PLANT_RADIUS := 80.0
const OIL_BLAST_PLANT_DMG := 35.0
const FIRE_TRIGGER_TYPES: Array[String] = ["burn", "fire", "explosion", "ash"]


static func _state(zb: Node) -> Dictionary:
	var raw: Variant = zb.get("trait_state")
	if raw is Dictionary:
		return raw as Dictionary
	var created: Dictionary = {}
	zb.set("trait_state", created)
	return created


static func _play_anim(zb: Node, anim_name: String) -> void:
	var sp := zb.get("anim_sprite") as AnimatedSprite2D
	if sp == null or sp.sprite_frames == null:
		return
	var target := anim_name + "_armless" if (bool(zb.get("arm_dropped")) and sp.sprite_frames.has_animation(anim_name + "_armless")) else anim_name
	if sp.sprite_frames.has_animation(target):
		sp.play(target)


static func _tint(zb: Node, key: String, col: Color, clear: bool = false) -> void:
	var tc: Variant = zb.get("tint_comp")
	var sp := zb.get("anim_sprite") as AnimatedSprite2D
	if tc == null or sp == null:
		return
	if clear:
		(tc as Object).call("clear_factor", key, sp)
	else:
		(tc as Object).call("set_factor", key, col, sp)


static func _popup(zb: Node2D, text: String, col: Color) -> void:
	if zb == null or zb.get_parent() == null:
		return
	if zb.has_method("is_hidden_in_fog") and bool(zb.call("is_hidden_in_fog")):
		return
	FeedbackFX.spawn_floating_text(zb.get_parent(), zb.position + Vector2(0.0, -64.0), text, col, 16)


static func on_spawn(zb: Node) -> void:
	var st := _state(zb)
	st["fire_cd"] = 2.0
	st["fire_windup"] = 0.0
	st["oil_panic_t"] = 0.0
	st["oil_detonated"] = false


static func process_state(zb: Node2D, delta: float) -> Variant:
	if zb == null:
		return null
	var st := _state(zb)
	var panic_t := float(st.get("oil_panic_t", 0.0))
	if panic_t > 0.0:
		panic_t -= delta
		st["oil_panic_t"] = panic_t
		_play_anim(zb, "oil_panic")
		if panic_t <= 0.0:
			detonate_oil_gourd(zb, true)
		return true
	var windup := float(st.get("fire_windup", 0.0))
	if windup > 0.0:
		if bool(zb.get("is_slowed")):
			_cough_interrupt(zb)
			return true
		windup -= delta
		st["fire_windup"] = windup
		if windup <= 0.0:
			_spray_fire_cone(zb)
		return true
	var cd := float(st.get("fire_cd", FIRE_BREATH_CD)) - delta
	st["fire_cd"] = cd
	if cd > 0.0:
		return null
	if not _has_plant_in_range(zb):
		st["fire_cd"] = 0.4
		return null
	st["fire_windup"] = FIRE_WINDUP_SEC
	zb.set("is_eating", false)
	zb.set("current_target", null)
	_play_anim(zb, "fire_breath")
	_tint(zb, "fire_telegraph", Color(1.26, 0.82, 0.50))
	_popup(zb, "蓄火!", Color(1.0, 0.72, 0.28))
	return true


static func _has_plant_in_range(zb: Node2D) -> bool:
	var tree := zb.get_tree()
	var grid := tree.get_first_node_in_group("grid_manager") as GridManager if tree != null else null
	if grid == null:
		return false
	for pv in grid.get_plants_in_row(int(zb.get("row"))):
		var p := pv as Node2D
		if p == null or not is_instance_valid(p) or not bool(p.get("is_active")):
			continue
		var pd := p.get("plant_data") as PlantData
		if pd != null and pd.plant_type == "trap":
			continue
		var dx := zb.position.x - p.position.x
		if dx >= -10.0 and dx <= FIRE_RANGE_PX:
			return true
	return false


static func _spray_fire_cone(zb: Node2D) -> void:
	if BiomeEnvCombatHooks.should_fire_breather_fizzle(zb):
		var fst := _state(zb); fst["fire_windup"] = 0.0; fst["fire_cd"] = FIRE_BREATH_CD
		_tint(zb, "fire_telegraph", Color.WHITE, true); _popup(zb, "受潮呛火!", Color(0.76, 0.90, 1.0))
		zb.call("apply_stun", 1.5, "mist_fizzle"); _play_anim(zb, "eat" if bool(zb.get("is_eating")) else "walk"); return
	var st := _state(zb)
	st["fire_windup"] = 0.0
	st["fire_cd"] = FIRE_BREATH_CD
	_tint(zb, "fire_telegraph", Color.WHITE, true)
	if bool(zb.get("is_slowed")):
		zb.set("is_slowed", false)
		zb.set("slow_amount", 0.0)
		zb.set("slow_timer", 0.0)
		_tint(zb, "slow", Color.WHITE, true)
		zb.call("set_speed_factor", "slow", 1.0)
	var tree := zb.get_tree()
	var grid := tree.get_first_node_in_group("grid_manager") as GridManager if tree != null else null
	if grid != null:
		var dmg := FIRE_PLANT_DMG * float(zb.get("custom_dmg_mult"))
		for pv in grid.get_plants_in_row(int(zb.get("row"))):
			var p := pv as Node2D
			if p == null or not is_instance_valid(p) or not bool(p.get("is_active")):
				continue
			var pd := p.get("plant_data") as PlantData
			if pd != null and pd.plant_type == "trap":
				continue
			var dx := zb.position.x - p.position.x
			if dx >= -10.0 and dx <= FIRE_RANGE_PX and p.has_method("take_damage"):
				p.call("take_damage", dmg, zb)
	if zb.get_parent() != null and (not zb.has_method("is_hidden_in_fog") or not bool(zb.call("is_hidden_in_fog"))):
		FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position + Vector2(-72.0, -18.0), Color(1.0, 0.48, 0.14, 0.88), 76.0, 0.30)
	_popup(zb, "吐火!", Color(1.0, 0.56, 0.18))
	_play_anim(zb, "eat" if bool(zb.get("is_eating")) else "walk")


static func _cough_interrupt(zb: Node2D) -> void:
	var st := _state(zb)
	st["fire_windup"] = 0.0
	st["fire_cd"] = FIRE_BREATH_CD
	_tint(zb, "fire_telegraph", Color.WHITE, true)
	_popup(zb, "呛烟!", Color(0.68, 0.88, 1.0))
	zb.call("apply_stun", FIRE_COUGH_STUN_SEC, "smoke_cough")
	_play_anim(zb, "eat" if bool(zb.get("is_eating")) else "walk")


static func on_damaged(zb: Node, damage_type: String) -> void:
	var st := _state(zb)
	if (damage_type in FIRE_TRIGGER_TYPES) and not bool(st.get("oil_detonated", false)):
		if float(zb.get("current_health")) <= 0.0:
			detonate_oil_gourd(zb as Node2D, false)
		elif float(st.get("oil_panic_t", 0.0)) <= 0.0:
			st["fire_windup"] = 0.0
			st["oil_panic_t"] = OIL_PANIC_SEC
			zb.set("is_eating", false)
			zb.set("current_target", null)
			_tint(zb, "fire_telegraph", Color.WHITE, true)
			_tint(zb, "oil_ignite", Color(1.42, 0.62, 0.30))
			_play_anim(zb, "oil_panic")
			_popup(zb as Node2D, "油着了!", Color(1.0, 0.45, 0.14))
	elif damage_type == "ice" and float(st.get("fire_windup", 0.0)) > 0.0:
		_cough_interrupt(zb as Node2D)


static func on_death(zb: Node) -> void:
	var st := _state(zb)
	if float(st.get("oil_panic_t", 0.0)) > 0.0 and not bool(st.get("oil_detonated", false)):
		detonate_oil_gourd(zb as Node2D, false)


static func detonate_oil_gourd(zb: Node2D, kill_self: bool = true) -> void:
	if zb == null or not is_instance_valid(zb):
		return
	var st := _state(zb)
	if bool(st.get("oil_detonated", false)):
		return
	st["oil_detonated"] = true
	st["oil_panic_t"] = 0.0
	st["fire_windup"] = 0.0
	var tree := zb.get_tree()
	if tree != null:
		for zv in tree.get_nodes_in_group("zombies"):
			var oz := zv as Node2D
			if oz != null and is_instance_valid(oz) and oz != zb and bool(oz.get("is_active")):
				if oz.position.distance_to(zb.position) <= OIL_BLAST_RADIUS_Z and oz.has_method("take_damage"):
					oz.call("take_damage", OIL_BLAST_ZOMBIE_DMG, "burn")
		var grid := tree.get_first_node_in_group("grid_manager") as GridManager
		if grid != null:
			var p_dmg := OIL_BLAST_PLANT_DMG * float(zb.get("custom_dmg_mult"))
			for pv in grid.get_all_plants():
				var p := pv as Node2D
				if p == null or not is_instance_valid(p) or not bool(p.get("is_active")):
					continue
				var pd := p.get("plant_data") as PlantData
				if pd != null and pd.plant_type == "trap":
					continue
				if p.position.distance_to(zb.position) <= OIL_BLAST_PLANT_RADIUS and p.has_method("take_damage"):
					p.call("take_damage", p_dmg, zb)
	Sfx.play("cherry_boom", 0.1, -3.0)
	if zb.get_parent() != null and (not zb.has_method("is_hidden_in_fog") or not bool(zb.call("is_hidden_in_fog"))):
		FeedbackFX.shake_node(zb.get_parent(), 4.5, 0.20)
		FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position + Vector2(0.0, -16.0), Color(1.0, 0.46, 0.14, 0.92), 140.0, 0.34)
		_popup(zb, "炸油!", Color(1.0, 0.42, 0.12))
	if kill_self and bool(zb.get("is_active")):
		zb.set("current_health", 0.0)
		zb.set("_last_damage_type", "burn")
		zb.call("die")
