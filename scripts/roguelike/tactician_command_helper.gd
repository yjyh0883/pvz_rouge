extends RefCounted
class_name TacticianCommandHelper

## 战术大师（时域操盘手）核心机制辅助：十字超频、破甲斩杀、死亡爆破、缓时压制与 5 格指挥连携（零 Autoload 静态引用）

const COMBO_MAX := 5
const BASE_OC_MS := 5000
const HEAL_OC_MS := 6000
const CENTER_DMG_BONUS := 0.25
const CENTER_SPD_BONUS := 0.35
const NEIGHBOR_DMG_BONUS := 0.12
const NEIGHBOR_SPD_BONUS := 0.18
const CENTER_HEAL_RATIO := 0.25
const KNOCKBACK_RADIUS := 95.0
const KNOCKBACK_DX := 40.0
const BT_PLANT_MULT := 3.0
const BT_PERFECT_MULT := 3.3333
const FOCUS_ARMOR_MULT := 1.35
const FOCUS_EXEC_NORMAL := 0.10
const FOCUS_EXEC_ELITE := 0.05
const FOCUS_BLAST_BASE := 80.0
const FOCUS_BLAST_HP_PCT := 0.05
const FOCUS_BLAST_CAP := 600.0
const FOCUS_BLAST_RADIUS := 105.0
const FOCUS_BLAST_PERFECT_SCALE := 1.25
const FOCUS_BLAST_MAX := 3
const FOCUS_BLAST_MAX_LV5 := 4
const FOCUS_KILL_COMBO_MAX := 2
const FOCUS_KILL_REFUND := 0.6
const FOCUS_KILL_REFUND_CAP := 2.0
const FOCUS_MIN_CD_FLOOR := 4.0
const FOCUS_TRANSFER_RADIUS := 180.0


static func _rd(node: Node = null) -> Node:
	var t: SceneTree = node.get_tree() if (node != null and node.is_inside_tree()) else (Engine.get_main_loop() as SceneTree)
	return t.root.get_node_or_null("RunData") if t != null else null


static func _tac(node: Node = null) -> Node:
	var t: SceneTree = node.get_tree() if (node != null and node.is_inside_tree()) else (Engine.get_main_loop() as SceneTree)
	return t.get_first_node_in_group("tactical_controller") if t != null else null


static func reset_battle(rt: Node) -> void:
	if rt == null: return
	rt.set("tactician_state", {"combo": 0, "perfect_bt": false, "focus_blasts": 0, "focus_kill_combo": 0, "focus_kill_refund": 0.0, "focus_total_refund": 0.0})


static func get_state(rt: Node) -> Dictionary:
	if rt == null: return {}
	var st_v: Variant = rt.get("tactician_state")
	if not (st_v is Dictionary) or (st_v as Dictionary).is_empty():
		reset_battle(rt); st_v = rt.get("tactician_state")
	return st_v as Dictionary


static func get_combo(rt: Node) -> int: return clampi(int(get_state(rt).get("combo", 0)), 0, COMBO_MAX)
static func is_perfect_bt(rt: Node) -> bool: return bool(get_state(rt).get("perfect_bt", false))
static func is_perfect_ready(rt: Node) -> bool: return get_combo(rt) >= COMBO_MAX and not is_perfect_bt(rt)


static func add_combo(rt: Node, amt: int) -> void:
	if rt == null or amt <= 0 or is_perfect_bt(rt): return
	var st := get_state(rt); st["combo"] = clampi(int(st.get("combo", 0)) + amt, 0, COMBO_MAX)


static func on_focus_started(rt: Node) -> void:
	if rt == null: return
	var st := get_state(rt)
	st["focus_blasts"] = 0; st["focus_kill_combo"] = 0; st["focus_kill_refund"] = 0.0; st["focus_total_refund"] = 0.0
	add_combo(rt, 1)


static func handle_action(rt: Node, gm: Node, action: String, plant: Node) -> void:
	match action:
		"glove_drop": apply_cross_overclock(rt, gm, plant)
		"focus": on_focus_started(rt)
		"bt_start":
			if is_perfect_ready(rt):
				var st := get_state(rt); st["combo"] = 0; st["perfect_bt"] = true
				var tac := _tac(gm if gm != null else rt)
				if tac != null: tac.set("glove_cd", 0.0)
				if gm != null:
					var hud := gm.get("hud") as Node
					if hud != null and hud.has_method("show_toast"):
						hud.call("show_toast", "完美指挥！全速压制 · 手套刷新", Color(1.0, 0.88, 0.24))
					if gm is Node2D:
						FeedbackFX.spawn_ring_burst(gm, Vector2(640.0, 360.0), Color(1.0, 0.88, 0.26, 0.85), 220.0, 0.35)
		"bt_end":
			if rt != null: get_state(rt)["perfect_bt"] = false


static func _apply_oc_buff(plant: Node, dmg_b: float, spd_b: float, now_ms: int, dur_ms: int, is_center: bool) -> void:
	if plant == null or not is_instance_valid(plant): return
	var old_until := int(plant.get_meta("oc_until_ms", -1))
	if old_until > now_ms:
		plant.set_meta("oc_dmg", maxf(float(plant.get_meta("oc_dmg", 0.0)), dmg_b))
		plant.set_meta("oc_spd", maxf(float(plant.get_meta("oc_spd", 0.0)), spd_b))
	else:
		plant.set_meta("oc_dmg", dmg_b); plant.set_meta("oc_spd", spd_b)
	plant.set_meta("oc_until_ms", maxi(old_until, now_ms + dur_ms))
	if is_center: plant.set_meta("oc_is_center", true)
	elif old_until <= now_ms: plant.set_meta("oc_is_center", false)


static func apply_cross_overclock(rt: Node, gm: Node, center_plant: Node) -> int:
	if center_plant == null or not is_instance_valid(center_plant): return 0
	var now_ms := BattleClock.now_ms()
	var rd := _rd(gm if gm != null else center_plant)
	var has_heal := BrainLevelTraitService.has_special(rd, "tactician_glove_heal")
	var dur_ms := HEAL_OC_MS if has_heal else BASE_OC_MS
	_apply_oc_buff(center_plant, CENTER_DMG_BONUS, CENTER_SPD_BONUS, now_ms, dur_ms, true)
	if has_heal and center_plant.has_method("heal_eco"):
		center_plant.call("heal_eco", float(center_plant.get("max_effective_health")) * CENTER_HEAL_RATIO)
	var count := 1
	var grid := gm.get("grid_manager") as Node if gm != null else null
	var gp_v: Variant = center_plant.get("grid_pos")
	if grid != null and grid.has_method("get_plant_at") and gp_v is Vector2i:
		var gp := gp_v as Vector2i
		for off: Vector2i in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
			var np := grid.call("get_plant_at", gp.y + off.y, gp.x + off.x) as Node
			if np != null and is_instance_valid(np) and np != center_plant and bool(np.get("is_active")) and not CarrierHelper.is_carrier_plant(np):
				_apply_oc_buff(np, NEIGHBOR_DMG_BONUS, NEIGHBOR_SPD_BONUS, now_ms, dur_ms, false); count += 1
	var p2d := center_plant as Node2D
	var tree: SceneTree = p2d.get_tree() if (p2d != null and p2d.is_inside_tree()) else (Engine.get_main_loop() as SceneTree)
	if p2d != null and tree != null:
		for z_v: Variant in tree.get_nodes_in_group("zombies"):
			var z := z_v as Node2D
			if z != null and is_instance_valid(z) and bool(z.get("is_active")) and z.position.distance_to(p2d.position) <= KNOCKBACK_RADIUS:
				ZombieCCResistanceService.apply_knockback(z, KNOCKBACK_DX, "regular", 1220.0)
		if p2d.get_parent() != null:
			var label_txt := ("十字超频 ×%d" % count) if count > 1 else ("超频 %.0fs" % (float(dur_ms) / 1000.0))
			FeedbackFX.spawn_floating_text(p2d.get_parent(), p2d.position + Vector2(0.0, -40.0), label_txt, Color(0.32, 0.96, 0.92), 15)
	add_combo(rt, 1)
	return count


static func get_plant_oc_mult(plant: Node, stat: String) -> float:
	if plant == null or not plant.has_meta("oc_until_ms") or BattleClock.now_ms() >= int(plant.get_meta("oc_until_ms", -1)):
		return 1.0
	if stat == "attack_damage" or stat == "explosion_damage":
		return 1.0 + float(plant.get_meta("oc_dmg", CENTER_DMG_BONUS))
	if stat == "attack_cooldown":
		return 1.0 / maxf(0.45, 1.0 + float(plant.get_meta("oc_spd", CENTER_SPD_BONUS)))
	return 1.0


static func get_plant_speed_mult(bt_active: bool, rt: Node) -> float:
	if not bt_active or BrainTraitService.get_active_brain_id() != "tactician": return 1.0
	return BT_PERFECT_MULT if is_perfect_bt(rt) else BT_PLANT_MULT


static func get_focus_armor_mult(zombie: Node, damage_type: String) -> float:
	if zombie == null or damage_type == "tactician_blast" or float(zombie.get("current_armor_health")) <= 0.0: return 1.0
	if BrainTraitService.get_active_brain_id() != "tactician": return 1.0
	var tac := _tac(zombie)
	return FOCUS_ARMOR_MULT if (tac != null and bool(tac.call("has_focus_enemies")) and tac.call("get_focus_target_node") == zombie) else 1.0


static func try_focus_execute(zombie: Node, damage_type: String) -> bool:
	if zombie == null or not is_instance_valid(zombie) or not bool(zombie.get("is_active")): return false
	if damage_type == "tactician_blast" or float(zombie.get("current_armor_health")) > 0.0 or float(zombie.get("current_health")) <= 0.0: return false
	if BrainTraitService.get_active_brain_id() != "tactician": return false
	var tac := _tac(zombie)
	if tac == null or not bool(tac.call("has_focus_enemies")) or tac.call("get_focus_target_node") != zombie: return false
	var zd := zombie.get("zombie_data") as ZombieData
	if zd == null or bool(zombie.get("is_boss")) or bool(zombie.get("is_golden")) or zd.zombie_id == "dr_zomboss" or EarlyBossCombat.is_sample(zombie as ZombieBase):
		return false
	var base_max := maxf(1.0, zd.max_health * float(zombie.get("custom_hp_mult")))
	var thresh := FOCUS_EXEC_ELITE if (str(zombie.get("affix_id")) != "" or zd.threat_cost >= 65) else FOCUS_EXEC_NORMAL
	if float(zombie.get("current_health")) > base_max * thresh: return false
	zombie.set("current_health", 0.0)
	if zombie is Node2D and zombie.get_parent() != null:
		FeedbackFX.spawn_floating_text(zombie.get_parent(), (zombie as Node2D).position + Vector2(0.0, -48.0), "斩杀!", Color(1.0, 0.34, 0.24), 16)
	return true


static func clamp_focus_refund(rt: Node, tac: Node, raw_refund: float) -> float:
	if tac == null or raw_refund <= 0.0: return 0.0
	var cur_cd := float(tac.get("focus_cd")); var max_cd := float(tac.get("focus_max_cd"))
	var st := get_state(rt); var used := float(st.get("focus_total_refund", 0.0))
	var allowed := clampf(raw_refund, 0.0, minf(maxf(0.0, maxf(0.0, max_cd - FOCUS_MIN_CD_FLOOR) - used), cur_cd))
	st["focus_total_refund"] = used + allowed
	return allowed


static func on_zombie_died_under_focus(rt: Node, gm: Node, zombie: Node) -> void:
	if rt == null or zombie == null or str(zombie.get("_last_damage_type")) == "tactician_blast": return
	var tac := _tac(gm if gm != null else rt)
	if tac == null or not bool(tac.get("focus_active")) or tac.get("focus_target_node") != zombie: return
	var st := get_state(rt)
	var kc := int(st.get("focus_kill_combo", 0))
	if kc < FOCUS_KILL_COMBO_MAX: st["focus_kill_combo"] = kc + 1; add_combo(rt, 1)
	var kr_used := float(st.get("focus_kill_refund", 0.0))
	if kr_used < FOCUS_KILL_REFUND_CAP:
		var granted := clamp_focus_refund(rt, tac, minf(FOCUS_KILL_REFUND, FOCUS_KILL_REFUND_CAP - kr_used))
		if granted > 0.0:
			st["focus_kill_refund"] = kr_used + granted
			tac.set("focus_cd", maxf(0.0, float(tac.get("focus_cd")) - granted))
	var blast_cap := FOCUS_BLAST_MAX_LV5 if BrainLevelTraitService.has_special(_rd(rt), "tactician_global_focus") else FOCUS_BLAST_MAX
	var blasts := int(st.get("focus_blasts", 0))
	if blasts >= blast_cap or not (zombie is Node2D): return
	st["focus_blasts"] = blasts + 1
	var blast_dmg := FOCUS_BLAST_BASE if bool(zombie.get("is_boss")) else minf(FOCUS_BLAST_CAP, FOCUS_BLAST_BASE + ZombieAffix.get_effective_max_total_hp(zombie) * FOCUS_BLAST_HP_PCT)
	var rad := FOCUS_BLAST_RADIUS * (FOCUS_BLAST_PERFECT_SCALE if is_perfect_bt(rt) else 1.0)
	var center := (zombie as Node2D).position
	var tree := rt.get_tree()
	if tree != null:
		for zv: Variant in tree.get_nodes_in_group("zombies"):
			var z := zv as Node2D
			if z != null and z != zombie and is_instance_valid(z) and bool(z.get("is_active")) and z.position.distance_to(center) <= rad:
				z.call("take_damage", blast_dmg, "tactician_blast")
	if gm is Node2D:
		FeedbackFX.spawn_ring_burst(gm, center, Color(1.0, 0.50, 0.18, 0.92), rad, 0.28)
		Sfx.play("potato_boom", 0.08, -7.0)


static func sync_plant_runtime(plant: PlantBase) -> void:
	if plant == null or not is_instance_valid(plant): return
	var is_oc := plant.has_meta("oc_until_ms") and BattleClock.now_ms() < int(plant.get_meta("oc_until_ms", -1))
	if is_oc:
		plant.set_tint_factor("tactician_oc", Color(1.04, 1.18, 1.16) if bool(plant.get_meta("oc_is_center", false)) else Color(0.96, 1.10, 1.08))
	elif plant.has_meta("oc_until_ms"):
		plant.clear_tint_factor("tactician_oc"); plant.remove_meta("oc_until_ms")
	var pd := plant.plant_data
	if plant.anim_sprite == null or pd == null or pd.plant_type == "producer" or pd.plant_id in ["sunflower", "marigold"]: return
	var tac := _tac(plant)
	var mult := float(tac.call("get_plant_speed_mult")) if tac != null else 1.0
	if mult > 1.01:
		if not plant.has_meta("_tac_bt_base_anim_spd"): plant.set_meta("_tac_bt_base_anim_spd", plant.anim_sprite.speed_scale)
		plant.anim_sprite.speed_scale = float(plant.get_meta("_tac_bt_base_anim_spd", 1.0)) * mult
	elif plant.has_meta("_tac_bt_base_anim_spd"):
		plant.anim_sprite.speed_scale = float(plant.get_meta("_tac_bt_base_anim_spd", 1.0))
		plant.remove_meta("_tac_bt_base_anim_spd")


static func draw_overclock_halos(canvas: CanvasItem, rt: Node, pulse: float) -> void:
	var gm := rt.get("game_manager") as Node
	var grid := gm.get("grid_manager") as Node if gm != null else null
	if grid == null: return
	var now_ms := BattleClock.now_ms()
	for p_v: Variant in grid.call("get_all_plants"):
		var p := p_v as Node2D
		if p == null or not is_instance_valid(p) or not p.has_meta("oc_until_ms") or now_ms >= int(p.get_meta("oc_until_ms", -1)): continue
		var is_c := bool(p.get_meta("oc_is_center", false))
		var rx := (34.0 if is_c else 28.0) + 2.0 * sin(pulse)
		canvas.draw_arc(p.position + Vector2(0.0, 22.0), rx * 0.85, 0.0, TAU, 20, Color(0.26, 0.98, 0.92, 0.72 if is_c else 0.45), 2.4 if is_c else 1.8)


static func build_hud_status(rt: Node) -> String:
	if is_perfect_bt(rt): return "完美指挥中 · 全速压制"
	var c := get_combo(rt)
	return "连携 5/5 · 开缓时释放完美指挥!" if c >= COMBO_MAX else ("指挥连携 %d/5" % c)
