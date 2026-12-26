extends RefCounted
class_name SecretSeedVampire

## 彩蛋③：永夜血月 · 吸血鬼后院（零 Autoload 静态引用）
## 强制血月永夜、分幕吸血与回血上限、大蒜真伤+8s禁疗、路灯花圣光灼烧、烈焰减疗与伯爵Boss机制。

const SPAWN_RATIO := [0.20, 0.30, 0.40]
const LEECH_RATIO := [0.60, 0.85, 1.10]
const OVERHEAL_CAP_RATIO := [0.15, 0.25, 0.35]
const HOLY_DPS := [28.0, 55.0, 100.0]
const HEAL_CAP_SEC_RATIO := [0.12, 0.15, 0.18]


static func _act_idx(rd: Node = null) -> int:
	var use_rd := rd if rd != null else _rd()
	var a := int(use_rd.get("current_act")) if use_rd != null else 1
	return clampi(a - 1, 0, 2)


static func _rd() -> Node:
	var ml := Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("RunData") if ml != null else null


static func _emit_sun(amount: int) -> void:
	var ml := Engine.get_main_loop() as SceneTree
	var eb := ml.root.get_node_or_null("EventBus") if ml != null else null
	if eb != null:
		eb.emit_signal("sun_collected", amount)


static func on_act_enter(rd: Node, new_act: int) -> void:
	if rd == null or not SecretSeedService.has_rule("blood_moon", rd):
		return
	RunModifierHelper.set_mod(rd, "forced_night", true)
	var st := SecretSeedService.get_state(rd)
	if new_act >= 2 and not bool(st.get("vampire_second_granted", false)):
		var picked := str(st.get("vampire_tool_picked", ""))
		if picked != "":
			var other := "plantern" if picked == "garlic" else "garlic"
			st["vampire_second_granted"] = true
			RunModifierHelper.set_mod(rd, SecretSeedService.STATE_KEY, st)
			if rd.has_method("add_plant_card"):
				rd.call("add_plant_card", other, 1, false)
			if rd.has_method("record_buff_acquired"):
				rd.call("record_buff_acquired", "血月馈赠", "免费获得另一株驱魔植物", "secret_seed")


static func needs_opening_tool_pick(rd: Node) -> bool:
	if rd == null or not SecretSeedService.has_rule("blood_moon", rd):
		return false
	return str(SecretSeedService.get_state(rd).get("vampire_tool_picked", "")) == ""


static func apply_tool_choice(rd: Node, plant_id: String) -> void:
	if rd == null or not (plant_id in ["garlic", "plantern"]):
		return
	var st := SecretSeedService.get_state(rd)
	if st.is_empty():
		return
	st["vampire_tool_picked"] = plant_id
	RunModifierHelper.set_mod(rd, SecretSeedService.STATE_KEY, st)
	if rd.has_method("add_plant_card"):
		rd.call("add_plant_card", plant_id, 1, false)
	var nm := "大蒜" if plant_id == "garlic" else "路灯花"
	if rd.has_method("record_buff_acquired"):
		rd.call("record_buff_acquired", "驱魔工具·" + nm, "血月开局自选驱魔植物", "secret_seed")


static func get_opening_sun_bonus(rd: Node) -> int:
	if not SecretSeedService.has_rule("blood_moon", rd):
		return 0
	return 100 if _act_idx(rd) == 0 else 75


static func apply_blood_moon_tint(gm: Node) -> void:
	if gm == null or not SecretSeedService.has_rule("blood_moon"):
		return
	var bg := gm.get("background") as CanvasItem
	if bg != null:
		bg.modulate = bg.modulate * Color(0.88, 0.56, 0.58)
	var layer := CanvasLayer.new()
	layer.name = "BloodMoonTintLayer"
	layer.layer = 1
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.color = Color(0.55, 0.05, 0.08, 0.14)
	layer.add_child(rect)
	gm.add_child(layer)
	var grid := gm.get("grid_manager") as Node
	if grid != null and grid.has_method("notify_water_changed"):
		grid.call("notify_water_changed")


static func is_vampire(z: Node) -> bool:
	if z == null or not is_instance_valid(z):
		return false
	return bool(z.get_meta("is_vampire", false)) or bool(z.get_meta("vampire_count_boss", false))


static func on_zombie_spawned(zb: ZombieBase) -> void:
	if zb == null or zb.zombie_data == null or not SecretSeedService.has_rule("blood_moon"):
		return
	if zb.zombie_data.zombie_id == "yeti_treasure" or bool(zb.get_meta("vampire_init", false)):
		return
	zb.set_meta("vampire_init", true)
	if zb.is_boss:
		zb.set_meta("vampire_count_boss", true)
		zb.set_meta("vampire_next_summon", 0.80)
		zb.set_meta("vampire_drain_cd", 6.0)
		_decorate_vampire(zb, true)
		return
	if randf() < float(SPAWN_RATIO[_act_idx()]):
		zb.set_meta("is_vampire", true)
		_decorate_vampire(zb, false)


static func _decorate_vampire(zb: ZombieBase, is_boss_vamp: bool) -> void:
	SecretSeedVisuals.attach_vampire(zb, is_boss_vamp)


static func on_bite_dealt(zb: Node, _plant: Node, actual_loss: float) -> void:
	if actual_loss <= 0.0 or not is_vampire(zb) or not bool(zb.get("is_active")):
		return
	var now_ms := BattleClock.now_ms()
	if now_ms < int(zb.get_meta("vampire_garlic_until_ms", 0)):
		return
	var ai := _act_idx()
	var heal_mult := float(LEECH_RATIO[ai])
	if now_ms < int(zb.get_meta("vampire_lit_until_ms", 0)):
		heal_mult *= 0.25
	if now_ms < int(zb.get_meta("vampire_burn_antiheal_ms", 0)):
		heal_mult *= 0.50
	var max_hp := ZombieMarshalVisuals.damage_max_hp(zb as ZombieBase)
	var win_sec := int(now_ms / 1000)
	if int(zb.get_meta("vampire_heal_sec", -1)) != win_sec:
		zb.set_meta("vampire_heal_sec", win_sec)
		zb.set_meta("vampire_heal_used", 0.0)
	var sec_cap := max_hp * float(HEAL_CAP_SEC_RATIO[ai])
	var used := float(zb.get_meta("vampire_heal_used", 0.0))
	var heal := minf(actual_loss * heal_mult, maxf(0.0, sec_cap - used))
	if heal <= 0.0:
		return
	zb.set_meta("vampire_heal_used", used + heal)
	var cap_hp := max_hp * (1.0 + float(OVERHEAL_CAP_RATIO[ai]))
	zb.set("current_health", minf(cap_hp, float(zb.get("current_health")) + heal))
	if zb.has_method("_update_health_bar"):
		zb.call("_update_health_bar")


static func on_garlic_bitten(garlic: Node, zb: Node) -> void:
	if not is_vampire(zb) or not bool(zb.get("is_active")):
		return
	_apply_garlic_curse(zb, 8000, true)
	if SecretSeedService.has_upgrade("blood_garlic_contagion") and garlic != null and garlic.is_inside_tree():
		var gpos := (garlic as Node2D).position
		var row := int(zb.get("row"))
		for zv in ZombieSpatialCache.get_near_rows(garlic.get_tree(), row, 1):
			var o := zv as Node2D
			if o != null and is_instance_valid(o) and o != zb and is_vampire(o) and o.position.distance_to(gpos) <= 120.0:
				_apply_garlic_curse(o, 4000, false)


static func _apply_garlic_curse(zb: Node, dur_ms: int, do_true_dmg: bool) -> void:
	var now_ms := BattleClock.now_ms()
	zb.set_meta("vampire_garlic_until_ms", maxi(int(zb.get_meta("vampire_garlic_until_ms", 0)), now_ms + dur_ms))
	zb.set_meta("vampire_last_purge_ms", now_ms)
	if zb.has_method("set_speed_factor"):
		zb.call("set_speed_factor", "vampire_garlic", 0.75)
	if bool(zb.get("is_boss")):
		zb.set_meta("vampire_boss_weak_ms", now_ms + 5000)
	if do_true_dmg and zb.has_method("take_damage"):
		var ratio := 0.10 if bool(zb.get("is_boss")) else 0.30
		var dmg := maxf(10.0, float(zb.get("current_health")) * ratio)
		zb.call("take_damage", dmg, "true")
	if zb is Node2D:
		SecretSeedVisuals.spawn_garlic_fume(zb as Node2D)


static func tick_plantern_holy_light(plantern: Node2D, dt: float) -> void:
	if plantern == null or not is_instance_valid(plantern) or not plantern.is_inside_tree():
		return
	if not SecretSeedService.has_rule("blood_moon"):
		return
	var rad := EcoAuraHelper.get_plantern_fog_radius(plantern) * (1.35 if SecretSeedService.has_upgrade("blood_holy_spread") else 1.0)
	var dps := float(HOLY_DPS[_act_idx()]) * (1.40 if SecretSeedService.has_upgrade("blood_holy_spread") else 1.0)
	var now_ms := BattleClock.now_ms()
	var row := (plantern.get("grid_pos") as Vector2i).y
	for zv in ZombieSpatialCache.get_near_rows(plantern.get_tree(), row, 2):
		var z := zv as ZombieBase
		if z == null or not is_instance_valid(z) or not z.is_active or not is_vampire(z):
			continue
		if z.position.distance_to(plantern.position) <= rad:
			z.set_meta("vampire_lit_until_ms", now_ms + 450)
			z.set_meta("vampire_last_purge_ms", now_ms)
			z.take_damage(dps * dt, "true")
			SecretSeedVisuals.spawn_holy_pulse(z)


static func modify_incoming_damage(zb: ZombieBase, amount: float, damage_type: String) -> float:
	if zb == null or not is_vampire(zb):
		return amount
	var now_ms := BattleClock.now_ms()
	var m := 1.0
	if damage_type == "burn":
		m *= 1.35
		zb.set_meta("vampire_burn_antiheal_ms", now_ms + 3000)
	if now_ms < int(zb.get_meta("vampire_boss_weak_ms", 0)):
		m *= 1.30
	return amount * m


static func tick_zombie_state(zb: ZombieBase, delta: float) -> void:
	if zb == null or not is_vampire(zb):
		return
	var now_ms := BattleClock.now_ms()
	if zb.has_meta("vampire_garlic_until_ms") and now_ms >= int(zb.get_meta("vampire_garlic_until_ms", 0)):
		zb.remove_meta("vampire_garlic_until_ms")
		zb.speed_factors.clear_factor("vampire_garlic")
		if zb.has_method("_sync_anim_speed"):
			zb.call("_sync_anim_speed")
	if bool(zb.get_meta("vampire_count_boss", false)):
		_tick_count_boss(zb, delta, now_ms)


static func _tick_count_boss(zb: ZombieBase, delta: float, now_ms: int) -> void:
	var max_hp := maxf(1.0, ZombieMarshalVisuals.damage_max_hp(zb))
	var ratio := zb.current_health / max_hp
	var nxt := float(zb.get_meta("vampire_next_summon", 0.80))
	if ratio <= nxt and nxt >= 0.20:
		zb.set_meta("vampire_next_summon", nxt - 0.20)
		_summon_bats(zb)
	var dcd := float(zb.get_meta("vampire_drain_cd", 6.0)) - delta
	if dcd <= 0.0:
		zb.set_meta("vampire_drain_cd", 8.0)
		if now_ms >= int(zb.get_meta("vampire_lit_until_ms", 0)) and now_ms >= int(zb.get_meta("vampire_garlic_until_ms", 0)):
			_boss_drain_front_plant(zb)
	else:
		zb.set_meta("vampire_drain_cd", dcd)


static func _summon_bats(zb: ZombieBase) -> void:
	var sp := zb.get_tree().get_first_node_in_group("zombie_spawner") if zb.is_inside_tree() else null
	if sp == null or not sp.has_method("_spawn_from_entry"):
		return
	for dr in [-1, 1]:
		var rr := clampi(zb.row + dr, 0, GridManager.ROWS - 1)
		sp.call("_spawn_from_entry", {"id": "imp", "row": rr, "spawn_pos": Vector2(minf(1080.0, zb.position.x + 28.0), GridManager.GRID_START_Y + (rr + 0.5) * GridManager.CELL_SIZE.y)})


static func _boss_drain_front_plant(zb: ZombieBase) -> void:
	var grid := zb.get_tree().get_first_node_in_group("grid_manager") as GridManager if zb.is_inside_tree() else null
	if grid == null:
		return
	for pv in grid.get_plants_in_row(zb.row):
		var p := pv as PlantBase
		if p != null and is_instance_valid(p) and p.is_active:
			var before := p.current_health
			p.take_damage(45.0, zb)
			on_bite_dealt(zb, p, maxf(0.0, before - maxf(0.0, p.current_health)))
			return


static func on_zombie_died(gm: Node, zb: Node) -> void:
	if not is_vampire(zb) or not SecretSeedService.has_rule("blood_moon"):
		return
	if BattleClock.now_ms() - int(zb.get_meta("vampire_last_purge_ms", -99999)) <= 1500:
		_emit_sun(15)
		if SecretSeedService.has_upgrade("blood_hunter"):
			var rd := _rd()
			if rd != null and rd.has_method("add_gold"):
				rd.call("add_gold", 2)
			if gm != null:
				gm.set_meta("blood_hunter_haste_ms", BattleClock.now_ms() + 4000)


static func get_sun_shroom_cd_mult(rd: Node = null) -> float:
	return 0.85 if SecretSeedService.has_rule("blood_moon", rd) else 1.0
