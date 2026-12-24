extends Node2D
class_name ZombossBattleController

## 原版 PvZ1 僵王博士（Zombot 巨型机甲）战斗控制器（零 Autoload 静态引用）
## 独立接管动画、低头 2 路受击窗口、冰/火巨球克制与肉鸽破球兜底、房车砸击、踩踏与蹦极空降。

const ID := "dr_zomboss"
const MECH_ORIGIN := Vector2(390.0, 120.0)
const HEAD_EXPOSED_X := 975.0
const ELEVATED_X := 1145.0

var boss: ZombieBase = null
var rig: ZombossReanimPlayer = null
var driver: ZombossReanimPlayer = null
var state: String = "enter"
var state_t: float = 0.0
var head_row: int = 2
var head_exposed: bool = false
var orb_type: String = ""
var orb_spawned: bool = false
var action_done: bool = false
var stun_rem: float = 0.0
var _forced_queue: Array[Dictionary] = []
var _cycle_cursor: int = 0
var _rv_cells: Array[Vector2i] = []
var _rv_center: Vector2 = Vector2.ZERO
var _breath_done: bool = false
var _rv_shadow_active: bool = false
var _active_stomp_idx: int = 2
var _driver_dmg_t: float = 0.0


static func is_zomboss(zb: Node) -> bool: return ZombossQueryHelper.is_zomboss(zb)
static func get_for(zb: Node) -> ZombossBattleController: return ZombossQueryHelper.get_controller(zb) as ZombossBattleController
static func is_head_exposed(zb: Node) -> bool: return ZombossQueryHelper.is_head_exposed(zb)
static func get_covered_rows(zb: Node) -> Array[int]: return ZombossQueryHelper.get_covered_rows(zb)
static func matches_row(zb: Node, target_row: int) -> bool: return ZombossQueryHelper.matches_row(zb, target_row)
static func matches_any_row(zb: Node, target_rows: Array[int]) -> bool: return ZombossQueryHelper.matches_any_row(zb, target_rows)
static func on_row_flame(tree: SceneTree, flame_row: int) -> bool: return ZombossQueryHelper.on_row_flame(tree, flame_row)
static func on_global_freeze(tree: SceneTree) -> bool: return ZombossQueryHelper.on_global_freeze(tree)
static func format_hp_title(zb: ZombieBase, cfg: BossSkillConfig) -> String: return ZombossQueryHelper.format_hp_title(zb, cfg)


static func ensure(zb: ZombieBase) -> ZombossBattleController:
	if not is_zomboss(zb): return null
	var existing := get_for(zb)
	if existing != null: return existing
	var ctrl := ZombossBattleController.new(); ctrl.name = "ZombossBattleController"; ctrl.boss = zb
	zb.add_child(ctrl); return ctrl


func _ready() -> void:
	z_index = 3
	if boss == null:
		boss = get_parent() as ZombieBase
	if boss != null:
		boss.is_boss = true; boss.speed = 0.0; boss.scale = Vector2.ONE
		if boss.anim_sprite != null: boss.anim_sprite.visible = false
		if boss.shadow_sprite != null: boss.shadow_sprite.visible = false
	driver = ZombossReanimPlayer.new(); driver.name = "DriverReanim"; driver.manual_tick = true
	driver.load_reanim("res://assets/zombies/dr_zomboss/reanim_driver.json")
	driver.play_anim("anim_drive", true, 1.0)
	rig = ZombossReanimPlayer.new(); rig.name = "MechReanim"; rig.manual_tick = true
	rig.load_reanim("res://assets/zombies/dr_zomboss/reanim_boss.json")
	rig.driver_player = driver; add_child(rig); rig.set_process(false)
	rig.global_position = MECH_ORIGIN
	_enter_state("enter")


func _exit_tree() -> void:
	_clear_attack_telegraphs(); _clear_all_orbs()
	if rig != null: rig.dispose(); rig = null
	driver = null; boss = null


func _clear_attack_telegraphs() -> void:
	if boss != null and is_instance_valid(boss) and boss.get_parent() != null:
		var tel := boss.get_parent().get_node_or_null("BossTelegraphLayer") as BossTelegraphLayer
		if tel != null: tel.clear_owner(boss.get_instance_id())
		if _rv_shadow_active: ZombossAttackFXEmitters.clear_rv_shadow(boss.get_parent())
	_rv_shadow_active = false


func _get_phase() -> int:
	var fc := boss.get_node_or_null("BossFsmController") if boss != null else null
	return int(fc.call("get_phase")) if (fc != null and fc.has_method("get_phase")) else 1


func _sync_boss_anchor() -> void:
	if boss == null or not is_instance_valid(boss): return
	var grid := boss._get_grid_manager()
	var r := head_row if head_exposed else 2
	var tx := HEAD_EXPOSED_X if head_exposed else ELEVATED_X
	var wy := RoofLayoutHelper.get_entity_ground_y(grid, r, tx)
	boss.row = r
	boss.position = Vector2(tx, wy)
	if rig != null:
		rig.global_position = MECH_ORIGIN
		if boss.anim_sprite != null: rig.modulate = boss.anim_sprite.modulate


func get_my_covered_rows() -> Array[int]:
	if not head_exposed: return []
	var adj := head_row - 1 if head_row > 0 else 1
	return [head_row, adj] if adj != head_row else [head_row]


func _set_exposed(val: bool) -> void:
	if head_exposed != val:
		head_exposed = val
		ZombieSpatialCache.invalidate()


func _enter_state(next: String) -> void:
	_clear_attack_telegraphs()
	state = next; state_t = 0.0; action_done = false; orb_spawned = false; _breath_done = false
	if rig == null: return
	if next != "rv_toss":
		rig.back_arm_offset = Vector2.ZERO; rig.rv_damaged = false
	match next:
		"enter": _set_exposed(false); orb_type = ""; rig.set_glow_mode("none"); rig.play_anim("anim_enter", false, 1.0)
		"idle": _set_exposed(false); orb_type = ""; rig.set_glow_mode("none"); rig.play_anim("anim_idle", true, 1.0)
		"spawn_zombie": _set_exposed(false); rig.set_glow_mode("none"); rig.play_anim("anim_spawn_%d" % (head_row + 1), false, 1.0)
		"bungee_raid": _set_exposed(false); rig.set_glow_mode("none"); rig.play_anim("anim_bungee_1_enter", false, 1.0)
		"stomp":
			_set_exposed(false); _active_stomp_idx = clampi(head_row + 1, 1, 4)
			rig.set_glow_mode("none"); rig.play_anim("anim_stomp_%d" % _active_stomp_idx, false, 1.0)
		"rv_toss":
			_set_exposed(false); rig.set_glow_mode("none"); rig.rv_damaged = false
			if boss != null:
				var grid := boss._get_grid_manager()
				_rv_cells = ZombossHazards.pick_rv_target_cells(grid)
				_rv_center = ZombossHazards.compute_cells_center(grid, _rv_cells)
				var rv_ox := MECH_ORIGIN.x + 129.8 * rig.render_scale.x
				var rv_oy := MECH_ORIGIN.y + 342.6 * rig.render_scale.y
				rig.back_arm_offset = Vector2((_rv_center.x - rv_ox) / rig.render_scale.x, (_rv_center.y - 28.0 - rv_oy) / rig.render_scale.y)
				if boss.get_parent() != null:
					ZombossAttackFXEmitters.set_rv_shadow(boss.get_parent(), _rv_center, 0.0)
					_rv_shadow_active = true
					var tel := BossTelegraphLayer.ensure(boss.get_parent())
					if tel != null: tel.begin_telegraph(boss.get_instance_id(), {"shape": "cells", "cells": _rv_cells, "color": Color(1.0, 0.36, 0.18), "phase": _get_phase(), "skill_id": "rv_toss"})
			rig.play_anim("anim_RV_1", false, 1.33)
			Sfx.play("boss_hydraulic", 0.04, -2.0)
		"head_enter": _set_exposed(false); rig.set_glow_mode("none"); rig.play_anim("anim_head_enter", false, 1.15)
		"head_attack":
			_set_exposed(true)
			var active_type := orb_type if orb_type in ["ice", "fire"] else "ice"
			rig.set_glow_mode(active_type)
			rig.play_anim("anim_head_attack_%d" % (head_row + 1), false, 1.0)
			if boss != null and boss.get_parent() != null:
				var tel := BossTelegraphLayer.ensure(boss.get_parent())
				var lcol := Color(0.35, 0.86, 1.0) if active_type == "ice" else Color(1.0, 0.42, 0.14)
				if tel != null: tel.begin_telegraph(boss.get_instance_id(), {"shape": "lane", "row": head_row, "color": lcol, "phase": _get_phase(), "skill_id": "head_attack_" + active_type})
		"head_idle": _set_exposed(true); rig.set_glow_mode("none"); rig.play_anim("anim_head_idle", true, 1.0)
		"head_stunned":
			_set_exposed(true); rig.set_glow_mode("none"); rig.playing = false
			if boss != null and boss.anim_sprite != null: boss.tint_comp.set_factor("zomboss_freeze", Color(0.55, 0.85, 1.18), boss.anim_sprite)
		"head_leave":
			if boss != null and boss.anim_sprite != null: boss.tint_comp.clear_factor("zomboss_freeze", boss.anim_sprite)
			orb_type = ""; rig.set_glow_mode("none"); rig.play_anim("anim_head_leave", false, 1.15)
	_sync_boss_anchor()


func tick(delta: float) -> void:
	if boss == null or not is_instance_valid(boss) or not boss.is_active: return
	if rig != null: rig.advance_time(delta)
	if driver != null:
		driver.advance_time(delta)
		if _driver_dmg_t > 0.0:
			_driver_dmg_t -= delta
			if _driver_dmg_t <= 0.0: driver.play_anim("anim_drive", true, 1.0)
	state_t += delta
	var prog := rig.get_anim_progress() if rig != null else 1.0
	var done := rig.is_anim_finished() if rig != null else true
	match state:
		"enter":
			if done: _enter_state("idle")
		"idle":
			var wait_dur := 1.8 if _get_phase() >= 3 else (2.4 if _get_phase() == 2 else 3.0)
			if not _forced_queue.is_empty() or state_t >= wait_dur: _pick_next_action()
		"spawn_zombie":
			if not action_done and prog >= 0.55:
				action_done = true
				ZombossHazards.spawn_dropped_zombies(boss, head_row, _get_phase(), 2 if _get_phase() >= 3 else 1)
			if done: _enter_state("idle")
		"bungee_raid":
			if not action_done and prog >= 0.70:
				action_done = true; ZombossHazards.launch_bungee_raid(boss, _get_phase())
			if done:
				rig.play_anim("anim_bungee_1_leave", false, 1.0) if rig.current_anim == "anim_bungee_1_enter" else _enter_state("idle")
		"stomp":
			if not action_done and prog >= 0.58:
				action_done = true; ZombossHazards.execute_stomp_impact(boss, _active_stomp_idx)
			if done: _enter_state("idle")
		"rv_toss":
			if not action_done:
				var u := clampf(prog / 0.65, 0.0, 1.0)
				if boss.get_parent() != null:
					var tel := boss.get_parent().get_node_or_null("BossTelegraphLayer") as BossTelegraphLayer
					if tel != null: tel.update_progress(boss.get_instance_id(), u)
					ZombossAttackFXEmitters.set_rv_shadow(boss.get_parent(), _rv_center, u); _rv_shadow_active = true
				if prog >= 0.65:
					action_done = true; _clear_attack_telegraphs()
					if rig != null: rig.rv_damaged = true; rig._request_redraw()
					if boss.get_parent() != null: ZombossHazards.resolve_rv_cells_impact(boss.get_parent(), boss._get_grid_manager(), _rv_cells, _rv_center, boss)
			if done: _enter_state("idle")
		"head_enter":
			if prog >= 0.45: _set_exposed(true)
			if done: _enter_state("head_attack" if orb_type != "" else "head_idle")
		"head_attack":
			var active_type := orb_type if orb_type in ["ice", "fire"] else "ice"
			if not orb_spawned and boss.get_parent() != null:
				var tel := boss.get_parent().get_node_or_null("BossTelegraphLayer") as BossTelegraphLayer
				if tel != null: tel.update_progress(boss.get_instance_id(), clampf(prog / 0.42, 0.0, 1.0))
			if not _breath_done and prog >= 0.30:
				_breath_done = true
				var bpos := rig.get_track_world_pos("Boss_mouthglow_red") if rig != null else Vector2(980.0, boss.position.y)
				if rig != null and bpos == rig.global_position: bpos = rig.get_track_world_pos("Boss_jaw")
				ZombossAttackFXEmitters.spawn_orb_breath(boss.get_parent(), Vector2(clampf(bpos.x - 16.0, 910.0, 1020.0), boss.position.y), active_type)
			if not orb_spawned and prog >= 0.42:
				orb_spawned = true
				_clear_attack_telegraphs()
				var mpos := rig.get_track_world_pos("Boss_jaw") if rig != null else Vector2(980.0, boss.position.y)
				ZombossElementOrb.spawn_orb(boss.get_parent(), boss, active_type, head_row, Vector2(clampf(mpos.x - 36.0, 900.0, 995.0), boss.position.y), maxf(0.8, boss.custom_hp_mult * 0.55))
			if done: _enter_state("head_idle")
		"head_idle":
			if state_t >= 3.2: _enter_state("head_leave")
		"head_stunned":
			stun_rem -= delta
			if stun_rem <= 0.0: _enter_state("head_leave")
		"head_leave":
			if prog >= 0.35: _set_exposed(false)
			if done: _enter_state("idle")
	_sync_boss_anchor()


func _pick_next_action() -> void:
	if not _forced_queue.is_empty():
		var req: Dictionary = _forced_queue.pop_front() as Dictionary
		head_row = clampi(int(req.get("row", 2)), 0, GridManager.ROWS - 1)
		orb_type = str(req.get("orb_type", ""))
		_enter_state(str(req.get("action", "head_enter")))
		return
	head_row = randi() % GridManager.ROWS
	var cycle := ["spawn_zombie", "head_ice", "stomp", "head_fire", "rv_toss", "bungee_raid"]
	var act := str(cycle[_cycle_cursor % cycle.size()]); _cycle_cursor += 1
	if act == "head_ice": orb_type = "ice"; _enter_state("head_enter")
	elif act == "head_fire": orb_type = "fire"; _enter_state("head_enter")
	else: orb_type = ""; _enter_state(act)


func force_next_action(action: String, target_row: int = 2, p_orb_type: String = "") -> void:
	_forced_queue.append({"action": action, "row": target_row, "orb_type": p_orb_type})


func enter_head_stun(duration: float, kind: String = "freeze") -> void:
	stun_rem = maxf(stun_rem, duration)
	_enter_state("head_stunned")
	if boss != null and boss.get_parent() != null and DisplayServer.get_name() != "headless":
		FeedbackFX.spawn_floating_text(boss.get_parent(), boss.position + Vector2(0.0, -82.0), "冻结破防!" if kind == "freeze" else "灼烧硬直!", Color(0.55, 0.90, 1.0) if kind == "freeze" else Color(1.0, 0.56, 0.22), 18)


func on_damaged(amount: float) -> void:
	if boss == null or rig == null or amount <= 0.0: return
	var ratio := clampf(boss.current_health / maxf(1.0, ZombieAffix.get_effective_max_total_hp(boss)), 0.0, 1.0)
	rig.set_damage_stage(2 if ratio <= 0.33 else (1 if ratio <= 0.66 else 0))
	if driver != null and _driver_dmg_t <= 0.0 and driver.current_anim == "anim_drive":
		_driver_dmg_t = 0.65; driver.play_anim("anim_damage", false, 1.0)


func on_orb_countered(p_orb_type: String, exact: bool) -> void:
	if boss == null or not boss.is_active or not exact: return
	if p_orb_type == "ice":
		boss.take_damage(minf(maxf(1.0, ZombieAffix.get_effective_max_total_hp(boss)) * 0.08, 4500.0), "burn")
		if boss.is_active and head_exposed: enter_head_stun(2.5, "burn")
	elif p_orb_type == "fire" and head_exposed:
		enter_head_stun(6.5, "freeze")


static func on_death(zb: ZombieBase) -> void:
	var c := get_for(zb)
	if c == null: return
	c._clear_attack_telegraphs()
	c._clear_all_orbs(); ZombossHazards.cancel_for(zb)
	if zb.get_parent() != null:
		var live_rig := c.rig; var withdraw := c.head_exposed or c.state == "head_leave"
		c.rig = null; c.driver = null; c._forced_queue.clear()
		ZombossDefeatFX.spawn_defeat(zb.get_parent(), MECH_ORIGIN, live_rig, withdraw)


func _clear_all_orbs() -> void:
	if get_tree() == null: return
	for ov: Variant in get_tree().get_nodes_in_group(ZombossElementOrb.GROUP_NAME).duplicate():
		var orb := ov as ZombossElementOrb
		if orb != null and is_instance_valid(orb) and orb._get_boss() == boss:
			orb.is_active = false; orb.set_process(false); orb.queue_free()
