extends RefCounted
class_name ZombiePansidongTraits

## 盘丝洞 DLC 专属僵尸特性处理器（零 Autoload 静态引用，兼容 --script 校验）

const RAPPLER_ROPE_LOCAL := Vector2(15.4, -58.0)


static func modify_incoming_damage(zb: ZombieBase, amount: float, damage_type: String) -> Variant:
	if zb == null or zb.zombie_data == null or zb.current_armor_health <= 0.0:
		return null
	if zb.zombie_data.trait_id == "guard_shield":
		if damage_type in ["trap", "burn", "fume", "lob"]:
			return {"armor_dmg": 0.0, "hp_dmg": amount}
		return {"armor_dmg": amount * 0.80, "hp_dmg": 0.0}
	return null


static func adjust_slow_amount(zb: ZombieBase, amount: float) -> Variant:
	if zb == null or zb.zombie_data == null:
		return null
	var tr := zb.zombie_data.trait_id
	if tr in ["silk_stride", "queen_web"]:
		return amount * 0.50
	if tr == "spider_dart":
		return amount * 0.65
	return null


static func on_spawn(zb: ZombieBase) -> void:
	if zb == null or zb.zombie_data == null:
		return
	match zb.zombie_data.trait_id:
		"queen_web":
			zb.trait_state["queen_web_cd"] = 3.0
		"silk_spit":
			zb.trait_state["spinner_cd"] = 2.0
		"lantern_hex":
			zb.trait_state["shaman_cd"] = 3.0
			zb.trait_state["shaman_summons"] = 0
		"rappler_swing":
			_attach_rappler_rope(zb)


static func _attach_rappler_rope(zb: ZombieBase) -> void:
	if zb.anim_sprite == null or zb.anim_sprite.get_node_or_null("SilkRope") != null:
		return
	var top_pt := Vector2(RAPPLER_ROPE_LOCAL.x, -900.0)
	for spec: Array in [
		["SilkRopeOutline", 4.2, Color(0.24, 0.20, 0.28, 0.92)],
		["SilkRope", 2.6, Color(0.90, 0.88, 0.82, 0.92)],
	]:
		var line := Line2D.new()
		line.name = str(spec[0])
		line.width = float(spec[1])
		line.default_color = spec[2] as Color
		line.show_behind_parent = true
		line.points = PackedVector2Array([RAPPLER_ROPE_LOCAL, top_pt])
		zb.anim_sprite.add_child(line)


static func on_before_bite(zb: ZombieBase, plant: Node) -> Variant:
	if zb == null or zb.zombie_data == null or plant == null:
		return null
	if zb.zombie_data.trait_id != "rappler_swing" or bool(zb.trait_state.get("vaulted", false)):
		return null
	var pd: PlantData = plant.get("plant_data") as PlantData
	if pd != null and pd.plant_id == "tall_nut":
		zb.trait_state["vaulted"] = true
		if zb.get_parent() != null and not zb.is_hidden_in_fog():
			FeedbackFX.spawn_floating_text(zb.get_parent(), zb.position + Vector2(0, -56), "高坚果拦停!", Color(1.0, 0.85, 0.30), 15)
		return false
	ZombieGadgetHelper.start_vault(zb, (plant as Node2D).position.x - 62.0, 0.48, 56.0, "", "pole_vault")
	if zb.get_parent() != null and not zb.is_hidden_in_fog():
		FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position + Vector2(0, -18), Color(0.76, 0.54, 0.94, 0.86), 52.0, 0.28)
		FeedbackFX.spawn_floating_text(zb.get_parent(), zb.position + Vector2(0, -58), "悬丝荡越!", Color(0.88, 0.72, 1.0), 15)
	return true


static func process_state(zb: ZombieBase, delta: float) -> Variant:
	if zb == null or zb.zombie_data == null or not zb.is_active:
		return null
	match zb.zombie_data.trait_id:
		"queen_web":
			return _process_queen_web(zb, delta)
		"silk_spit":
			return _process_silk_spit(zb, delta)
		"lantern_hex":
			return _process_lantern_hex(zb, delta)
	return null


static func _process_queen_web(zb: ZombieBase, delta: float) -> bool:
	if zb.is_eating or zb.position.x > 1220.0:
		return false
	var cd := float(zb.trait_state.get("queen_web_cd", 3.0)) - delta
	zb.trait_state["queen_web_cd"] = cd
	if cd > 0.0:
		return false
	var target := ZombieDlcTraits.find_plant_ahead(zb, 220.0, 8.0)
	if target == null:
		zb.trait_state["queen_web_cd"] = 0.8
		return false
	zb.trait_state["queen_web_cd"] = 7.5
	target.set("attack_timer", float(target.get("attack_timer")) + 1.6)
	if not zb.is_hidden_in_fog() and zb.get_parent() != null:
		FeedbackFX.spawn_ring_burst(zb.get_parent(), target.position + Vector2(0, -14), Color(0.76, 0.42, 0.96, 0.88), 58.0, 0.34)
		FeedbackFX.spawn_floating_text(zb.get_parent(), target.position + Vector2(0, -48), "千丝缚阵!", Color(0.88, 0.62, 1.0), 15)
	return false


static func _process_silk_spit(zb: ZombieBase, delta: float) -> bool:
	if zb.is_eating or zb.position.x > 1220.0:
		return false
	var cd := float(zb.trait_state.get("spinner_cd", 2.0)) - delta
	zb.trait_state["spinner_cd"] = cd
	if cd > 0.0:
		return false
	var target := ZombieDlcTraits.find_plant_ahead(zb, 260.0, 8.0)
	if target == null:
		zb.trait_state["spinner_cd"] = 0.8
		return false
	zb.trait_state["spinner_cd"] = 5.5
	if target.has_method("take_damage"):
		target.call("take_damage", 8.0 * zb.custom_dmg_mult, zb)
	target.set("attack_timer", float(target.get("attack_timer")) + 1.2)
	if not zb.is_hidden_in_fog() and zb.get_parent() != null:
		FeedbackFX.spawn_ring_burst(zb.get_parent(), target.position + Vector2(0, -12), Color(0.88, 0.82, 0.96, 0.86), 46.0, 0.28)
		FeedbackFX.spawn_floating_text(zb.get_parent(), target.position + Vector2(0, -44), "吐丝!", Color(0.92, 0.86, 1.0), 14)
	return false


static func _process_lantern_hex(zb: ZombieBase, delta: float) -> bool:
	if zb.is_eating or zb.position.x > 1220.0:
		return false
	var cd := float(zb.trait_state.get("shaman_cd", 3.0)) - delta
	zb.trait_state["shaman_cd"] = cd
	if cd > 0.0:
		return false
	var tree := zb.get_tree()
	if tree == null:
		return false
	var healed := 0
	for z_v in ZombieSpatialCache.get_near_rows(tree, zb.row, 1):
		var oz := z_v as ZombieBase
		if oz == null or not is_instance_valid(oz) or not oz.is_active or oz == zb or oz.zombie_data == null:
			continue
		if absf(oz.position.x - zb.position.x) > 240.0:
			continue
		var max_hp := oz.zombie_data.max_health * oz.custom_hp_mult
		var max_arm := oz.zombie_data.armor_health * oz.custom_hp_mult
		var did_heal := false
		if oz.current_health < max_hp:
			oz.current_health = minf(max_hp, oz.current_health + 45.0)
			did_heal = true
		if oz.current_armor_health > 0.0 and oz.current_armor_health < max_arm:
			oz.current_armor_health = minf(max_arm, oz.current_armor_health + 40.0)
			did_heal = true
		if did_heal:
			oz._update_health_bar()
			healed += 1
			if healed >= 3:
				break
	var summons := int(zb.trait_state.get("shaman_summons", 0))
	var summoned := false
	if healed < 2 and summons < 2:
		if _spawn_minion(zb, "pansidong_spiderling", 0.65, 1.0, -36.0) != null:
			zb.trait_state["shaman_summons"] = summons + 1
			summoned = true
	if healed == 0 and not summoned:
		zb.trait_state["shaman_cd"] = 1.5
		return false
	zb.trait_state["shaman_cd"] = 9.0
	if not zb.is_hidden_in_fog() and zb.get_parent() != null:
		FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position + Vector2(0, -24), Color(1.0, 0.68, 0.28, 0.86), 84.0, 0.36)
		var txt := "灯唤蛛鬼!" if summoned else "幽灯续命!"
		FeedbackFX.spawn_floating_text(zb.get_parent(), zb.position + Vector2(0, -60), txt, Color(1.0, 0.78, 0.36), 15)
	return false


static func on_armor_broken(zb: ZombieBase) -> void:
	if zb == null or zb.zombie_data == null:
		return
	var tr := zb.zombie_data.trait_id
	if tr == "web_hat":
		var wt := ZombieDlcTraits.find_plant_ahead(zb, 145.0, 0.0)
		if wt != null:
			wt.set("attack_timer", float(wt.get("attack_timer")) + 1.2)
		if zb.get_parent() != null and not zb.is_hidden_in_fog():
			var fx_p := wt.position if wt != null else zb.position
			FeedbackFX.spawn_ring_burst(zb.get_parent(), fx_p + Vector2(0, -14), Color(0.74, 0.48, 0.94, 0.86), 52.0, 0.30)
			FeedbackFX.spawn_floating_text(zb.get_parent(), zb.position + Vector2(0, -56), "蛛丝缠绕!", Color(0.86, 0.66, 1.0), 15)
	elif tr == "cocoon_burst":
		var cgrid := zb._get_grid_manager()
		if cgrid != null:
			for p_v in cgrid.get_plants_in_row(zb.row):
				var p := p_v as Node2D
				if p == null or not is_instance_valid(p) or not bool(p.get("is_active")):
					continue
				var pd: PlantData = p.get("plant_data") as PlantData if p.get("plant_data") != null else null
				if pd != null and pd.plant_type == "trap":
					continue
				var dx := zb.position.x - p.position.x
				if dx > 0.0 and dx <= 130.0:
					p.set("attack_timer", float(p.get("attack_timer")) + 0.8)
		_spawn_minion(zb, "pansidong_spiderling", 0.55, 1.05, -42.0)
		if zb.get_parent() != null and not zb.is_hidden_in_fog():
			FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position + Vector2(0, -16), Color(0.92, 0.82, 0.50, 0.88), 64.0, 0.34)
			FeedbackFX.spawn_floating_text(zb.get_parent(), zb.position + Vector2(0, -58), "卵囊破裂!", Color(1.0, 0.88, 0.56), 16)


static func _spawn_minion(zb: ZombieBase, minion_id: String, hp_mult: float, spd_mult: float, dx: float) -> ZombieBase:
	var tree := zb.get_tree()
	var parent := zb.get_parent()
	if tree == null or parent == null:
		return null
	var root := tree.root
	var dr := root.get_node_or_null("DataRegistry")
	var use_id := minion_id
	var zd := dr.call("get_zombie", use_id) as ZombieData if (dr and dr.has_method("get_zombie")) else null
	if zd == null and use_id != "imp":
		use_id = "imp"
		zd = dr.call("get_zombie", "imp") as ZombieData if (dr and dr.has_method("get_zombie")) else null
	var ps_path := "res://scenes/zombies/%s.tscn" % use_id
	if zd == null or not ResourceLoader.exists(ps_path):
		return null
	var ps := load(ps_path) as PackedScene
	if ps == null:
		return null
	var minion := ps.instantiate() as ZombieBase
	minion.custom_hp_mult = zb.custom_hp_mult * hp_mult
	minion.custom_speed_mult = zb.custom_speed_mult * spd_mult
	minion.custom_dmg_mult = zb.custom_dmg_mult
	minion.setup(zd)
	minion.row = zb.row
	minion.position = Vector2(clampf(zb.position.x + dx, 120.0, 1180.0), zb.position.y)
	parent.add_child(minion)
	var spawner := tree.get_first_node_in_group("zombie_spawner")
	if spawner != null and spawner.get("total_spawn_count") != null:
		spawner.set("total_spawn_count", int(spawner.get("total_spawn_count")) + 1)
		spawner.set("spawned_count", int(spawner.get("spawned_count")) + 1)
	var eb := root.get_node_or_null("EventBus")
	if eb != null:
		eb.emit_signal("zombie_spawned", minion)
	return minion
