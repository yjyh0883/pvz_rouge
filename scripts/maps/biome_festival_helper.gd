extends RefCounted
class_name BiomeFestivalHelper

## 三大主题专属节日生命周期与核心交互（百蛛织夜 / 盂兰焚灯 / 爆竹迎春；零 Autoload 静态引用）

const BELL_THRESHOLDS: Array[int] = [3, 7, 12]
const BELL_ICD_SEC := 7.0
const SOUL_LIFETIME_SEC := 6.0
const SOUL_HOVER_PX := 44.0
const SOUL_ATTRACT_PX := 250.0
const CRACKER_INTERVAL_SEC := 8.0
const SILK_SHIELD_BASE := 140.0

var festival_id: String = ""
var target_flag_idx: int = 0
var seen_flags: int = 0
var is_active: bool = false
var has_activated: bool = false
var rem_sec: float = 0.0
var elapsed_sec: float = 0.0
var sub_waves: int = 4

var loom_rows: Array[int] = []
var souls: Array[Dictionary] = []
var purified_total: int = 0
var bell_stage: int = 0
var bell_icd: float = 0.0
var _pull_timer: float = 8.0

var crackers: Array[Dictionary] = []
var cracker_timer: float = 2.0
var red_packet_gold: int = 0


func setup(p_fid: String, p_flag_idx: int, p_sub_waves: int, rng: RandomNumberGenerator = null) -> void:
	festival_id = p_fid; target_flag_idx = maxi(0, p_flag_idx); sub_waves = maxi(1, p_sub_waves)
	seen_flags = 0; is_active = false; has_activated = false; rem_sec = 0.0; elapsed_sec = 0.0
	loom_rows.clear(); souls.clear(); purified_total = 0; bell_stage = 0; bell_icd = 0.0; _pull_timer = 8.0
	crackers.clear(); cracker_timer = 2.0; red_packet_gold = 0
	if festival_id == "silk_loom":
		var r0 := rng.randi_range(0, 3) if rng != null else 1
		loom_rows = [r0, r0 + 1]


func activate(gm: Node, toast: bool = true) -> void:
	if festival_id == "" or has_activated: return
	var def := BiomeEnvCatalog.get_festival_def(festival_id)
	if def.is_empty(): return
	has_activated = true; is_active = true; rem_sec = float(def.get("dur", 25.0)); cracker_timer = 2.0
	if toast and gm != null and gm.get("hud") != null and (gm.get("hud") as Node).has_method("show_toast"):
		(gm.get("hud") as Node).call("show_toast", "%s %s 开启！" % [str(def["icon"]), str(def["full_name"])], def["accent"] as Color)


func on_major_wave_banner(gm: Node, is_final: bool) -> void:
	if festival_id == "" or has_activated: return
	var idx := seen_flags; seen_flags += 1
	if idx >= target_flag_idx or is_final: activate(gm)


func tick(rt: Node2D, gm: Node, grid: GridManager, delta: float) -> void:
	if festival_id == "": return
	elapsed_sec += delta
	if not has_activated and festival_id == "firecracker_fest" and sub_waves <= 3 and elapsed_sec >= 35.0:
		activate(gm)
	if is_active:
		rem_sec = maxf(0.0, rem_sec - delta)
		if rem_sec <= 0.0: is_active = false
	if bell_icd > 0.0:
		bell_icd = maxf(0.0, bell_icd - delta)
		if bell_icd <= 0.0: _try_trigger_bell(rt, gm)
	if festival_id == "soul_lantern": _tick_souls(rt, gm, grid, delta)
	elif festival_id == "firecracker_fest": _tick_crackers(rt, grid, delta)


func on_zombie_died(zb: Node2D) -> void:
	if festival_id == "soul_lantern" and is_active and zb != null and randf() < 0.50:
		souls.append({"pos": zb.position + Vector2(0.0, -8.0), "row": int(zb.get("row")), "rem": SOUL_LIFETIME_SEC})


func handle_pointer_hover(world_pos: Vector2, rt: Node2D, gm: Node) -> int:
	if festival_id != "soul_lantern" or souls.is_empty(): return 0
	var got := 0
	for i in range(souls.size() - 1, -1, -1):
		if (souls[i]["pos"] as Vector2).distance_to(world_pos) <= SOUL_HOVER_PX:
			var pos := souls[i]["pos"] as Vector2
			souls.remove_at(i); _reward_purify(rt, gm, pos, 15, null); got += 1
	return got


func _tick_souls(rt: Node2D, gm: Node, grid: GridManager, delta: float) -> void:
	var tree := rt.get_tree() if rt != null else null
	if is_active and tree != null:
		_pull_timer -= delta
		if _pull_timer <= 0.0: _pull_timer = 8.0; BiomeFestivalFx.pull_soul_by_bone_leader(self, tree)
	for i in range(souls.size() - 1, -1, -1):
		var s := souls[i]; var sp := s["pos"] as Vector2
		var illum := find_illuminator_near(grid, sp)
		if illum != null: souls.remove_at(i); _reward_purify(rt, gm, sp, 20, illum); continue
		s["rem"] = float(s["rem"]) - delta
		if float(s["rem"]) <= 0.0: souls.remove_at(i); BiomeFestivalFx.consume_soul_by_zombie(tree, sp)


func _reward_purify(rt: Node2D, gm: Node, pos: Vector2, sun_amt: int, illum: Node) -> void:
	purified_total += 1
	if rt != null and rt.get_tree() != null:
		var eb := rt.get_tree().root.get_node_or_null("EventBus")
		if eb != null: eb.emit_signal("sun_collected", sun_amt)
	if illum != null and is_instance_valid(illum) and gm != null:
		var grid := gm.get("grid_manager") as GridManager; var igp: Vector2i = illum.get("grid_pos") as Vector2i
		var until_ms := BattleClock.now_ms() + 5000
		if grid != null:
			for pv in grid.get_all_plants():
				var p := pv as Node
				if p == null or not is_instance_valid(p) or not bool(p.get("is_active")): continue
				var gp: Vector2i = p.get("grid_pos") as Vector2i
				if absi(gp.x - igp.x) <= 1 and absi(gp.y - igp.y) <= 1:
					var stks := int(p.get_meta("_soul_aura_stacks", 0)) if BattleClock.now_ms() < int(p.get_meta("_soul_aura_until", 0)) else 0
					p.set_meta("_soul_aura_stacks", mini(3, stks + 1)); p.set_meta("_soul_aura_until", until_ms)
	if rt != null and rt.get_parent() != null and DisplayServer.get_name() != "headless":
		FeedbackFX.spawn_floating_text(rt.get_parent(), pos + Vector2(0, -18), "+%d☀" % sun_amt, Color(0.45, 0.96, 1.0), 14)
	_try_trigger_bell(rt, gm)


func _try_trigger_bell(rt: Node2D, gm: Node) -> bool:
	if bell_icd > 0.0 or bell_stage >= BELL_THRESHOLDS.size() or purified_total < BELL_THRESHOLDS[bell_stage]:
		return false
	bell_stage += 1; bell_icd = BELL_ICD_SEC
	var tree := rt.get_tree() if rt != null else null
	if tree != null:
		var until_ms := BattleClock.now_ms() + 3000
		for zv in tree.get_nodes_in_group("zombies"):
			var z := zv as ZombieBase
			if z == null or not is_instance_valid(z) or not z.is_active: continue
			z.apply_wind_pushback(60.0, 0.0); z.apply_stun(1.2, "soul_bell")
			if z.zombie_data != null and ("baiguling" in z.zombie_data.theme_tags): z.set_meta("_bell_strip_until", until_ms)
	if gm != null and gm.get("hud") != null and (gm.get("hud") as Node).has_method("show_toast"):
		(gm.get("hud") as Node).call("show_toast", "盂兰钟响！全场击退眩晕", Color(0.45, 0.96, 1.0))
	return true


func on_ash_exploded(rt: Node2D, gm: Node) -> int:
	if festival_id != "soul_lantern" or souls.is_empty(): return 0
	var count := souls.size(); souls.clear(); purified_total += count
	var cd_cut := minf(4.0, float(count) * 0.8)
	var hud := gm.get("hud") as Node if gm != null else null
	var cards_v: Variant = hud.get("plant_cards") if hud != null else null
	if cards_v is Array:
		for cv in (cards_v as Array):
			var c := cv as Node
			if c != null and is_instance_valid(c) and bool(c.get("is_on_cooldown")):
				c.set("cooldown_remaining", maxf(0.05, float(c.get("cooldown_remaining")) - cd_cut))
	_try_trigger_bell(rt, gm)
	return count


func find_illuminator_near(grid: GridManager, pos: Vector2) -> Node:
	if grid == null: return null
	for pv in grid.get_all_plants():
		var p := pv as Node2D
		if p == null or not is_instance_valid(p) or not bool(p.get("is_active")): continue
		if BiomeEnvCatalog.plant_has_tag(p.get("plant_data"), "illuminator") and p.position.distance_to(pos) <= SOUL_ATTRACT_PX:
			return p
	return null


func _tick_crackers(rt: Node2D, grid: GridManager, delta: float) -> void:
	for i in range(crackers.size() - 1, -1, -1):
		var c := crackers[i]; c["t"] = float(c["t"]) - delta
		if float(c["t"]) <= 0.0:
			crackers.remove_at(i); BiomeFestivalFx.detonate_cracker(rt, grid, c["cell"] as Vector2i, c["pos"] as Vector2)
	if not is_active: return
	cracker_timer -= delta
	if cracker_timer <= 0.0: cracker_timer = CRACKER_INTERVAL_SEC; BiomeFestivalFx.queue_cracker_volley(self, rt, grid)


func is_on_loom_row(row: int) -> bool:
	return festival_id == "silk_loom" and is_active and (row in loom_rows)


func ensure_silk_shield(zb: ZombieBase) -> void:
	if not is_on_loom_row(zb.row) or bool(zb.get_meta("_loom_shield_granted", false)): return
	zb.set_meta("_loom_shield_granted", true)
	var max_total := (zb.zombie_data.max_health + zb.zombie_data.armor_health) * zb.custom_hp_mult if zb.zombie_data != null else zb.current_health
	var sh := max_total * 0.08 if (zb.is_boss or zb.zombie_data.threat_cost >= 44) else SILK_SHIELD_BASE
	zb.set_meta("_loom_silk_shield", sh)


func get_banner_info() -> Dictionary:
	if festival_id == "" or not is_active:
		return {"visible": false, "text": "", "accent": Color.WHITE, "tooltip": ""}
	var def := BiomeEnvCatalog.get_festival_def(festival_id)
	var extra := ""
	if festival_id == "soul_lantern":
		extra = " [魂火 %d/%d]" % [purified_total, BELL_THRESHOLDS[mini(bell_stage, BELL_THRESHOLDS.size() - 1)]]
	elif festival_id == "firecracker_fest":
		extra = " (下轮%ds)" % maxi(1, int(ceilf(cracker_timer)))
	return {"visible": true, "text": "%s %s · %ds%s" % [str(def["icon"]), str(def["name"]), maxi(0, int(ceilf(rem_sec))), extra], "accent": def["accent"] as Color, "tooltip": str(def["desc"])}
