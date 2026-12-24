extends Node2D
class_name ZombossElementOrb

## 僵王博士吐出的元素巨球（冰球 / 火球）：
## - 原版克制：火爆辣椒秒融冰球 / 寒冰菇秒灭防冻火球，并联动打断僵王
## - 肉鸽兜底：自身带可击破血条，反向元素弹道造成 2.5x 伤害

const GROUP_NAME := "zomboss_orbs"
const FORM_DURATION := 0.90
const ROLL_SPEED := 162.0
const ORB_HIT_X := 44.0
const ORB_HIT_Y := 48.0

var orb_type: String = "ice"
var row: int = 2
var max_hp: float = 380.0
var current_hp: float = 380.0
var is_active: bool = true
var owner_boss: WeakRef = null
var _forming: bool = true
var _form_t: float = 0.0
var _form_fx_t: float = 0.0
var _trail_t: float = 0.0
var _ground_t: float = 0.0
var _crushed_cols: Dictionary = {}
var _hit_proj_ids: Dictionary = {}
var _reanim: ZombossReanimPlayer = null


static func spawn_orb(parent: Node, p_boss: ZombieBase, p_type: String, p_row: int, start_pos: Vector2, hp_scale: float = 1.0) -> ZombossElementOrb:
	if parent == null:
		return null
	var orb := ZombossElementOrb.new()
	orb.name = "Zomboss%sOrb" % ("Ice" if p_type == "ice" else "Fire")
	orb.orb_type = p_type
	orb.row = clampi(p_row, 0, GridManager.ROWS - 1)
	orb.owner_boss = weakref(p_boss) if p_boss != null else null
	orb.max_hp = maxf(240.0, 380.0 * hp_scale)
	orb.current_hp = orb.max_hp
	orb.position = start_pos
	orb.z_index = 6
	parent.add_child(orb)
	return orb


func _ready() -> void:
	add_to_group(GROUP_NAME)
	_reanim = ZombossReanimPlayer.new()
	_reanim.name = "OrbReanim"
	_reanim.manual_tick = true
	var jp := "res://assets/zombies/dr_zomboss/reanim_iceball.json" if orb_type == "ice" else "res://assets/zombies/dr_zomboss/reanim_fireball.json"
	_reanim.load_reanim(jp)
	_reanim.render_scale = Vector2(0.86, 0.86)
	_reanim.position = Vector2(-86.0, -96.0)
	_reanim.play_anim("anim_form", false, 1.33)
	add_child(_reanim)
	Sfx.play("boss_charge", 0.05, -2.0)
	if DisplayServer.get_name() != "headless" and get_parent() != null:
		var col := Color(0.45, 0.88, 1.0) if orb_type == "ice" else Color(1.0, 0.45, 0.16)
		var hint := "冰球! 辣椒秒化" if orb_type == "ice" else "火球! 寒冰菇秒灭"
		FeedbackFX.spawn_floating_text(get_parent(), position + Vector2(0.0, -78.0), hint, col, 16)


func _process(delta: float) -> void:
	if not is_active:
		return
	if _reanim != null:
		_reanim.advance_time(delta)
	if _forming:
		_form_t += delta
		_form_fx_t += delta
		if _form_fx_t >= 0.09 and get_parent() != null:
			_form_fx_t = 0.0
			ZombossAttackFXEmitters.spawn_orb_form_tick(get_parent(), position, orb_type)
		if _form_t >= FORM_DURATION:
			_forming = false
			if _reanim != null:
				_reanim.play_anim("anim_role", true, 1.55)
			if get_parent() != null:
				ZombossAttackFXEmitters.spawn_orb_roll_trail(get_parent(), position, orb_type, true)
			Sfx.play("boss_boulder", 0.04, -2.0)
	else:
		position.x -= ROLL_SPEED * delta
		RoofLayoutHelper.sync_entity_y(self, _get_grid(), row)
		_trail_t += delta
		_ground_t += delta
		if _trail_t >= 0.08 and get_parent() != null:
			_trail_t = 0.0
			var stamp := _ground_t >= 0.14
			if stamp: _ground_t = 0.0
			ZombossAttackFXEmitters.spawn_orb_roll_trail(get_parent(), position, orb_type, stamp)
		_check_crush_plants()
	_check_projectile_hits()
	if position.x < 75.0:
		_despawn(false)
		return
	if DisplayServer.get_name() != "headless":
		queue_redraw()


func _get_grid() -> GridManager:
	var tree := get_tree()
	return tree.get_first_node_in_group("grid_manager") as GridManager if tree != null else null


func _get_boss() -> ZombieBase:
	if owner_boss == null:
		return null
	var obj: Object = owner_boss.get_ref()
	return obj as ZombieBase if (obj != null and is_instance_valid(obj)) else null


func _check_crush_plants() -> void:
	var grid := _get_grid()
	if grid == null:
		return
	var sx := RoofLayoutHelper.get_start_x(grid)
	var cw := RoofLayoutHelper.get_cell_size(grid).x
	var col := clampi(int((position.x - sx) / cw), 0, GridManager.COLS - 1)
	if position.x < sx or position.x > sx + float(GridManager.COLS) * cw:
		return
	if _crushed_cols.has(col):
		return
	_crushed_cols[col] = true
	if ZombossHazards.crush_cell(grid, row, col, _get_boss(), orb_type):
		if get_parent() != null:
			ZombossAttackFXEmitters.spawn_orb_crush(get_parent(), position, orb_type)
			if DisplayServer.get_name() != "headless":
				FeedbackFX.shake_node(get_parent() as Node2D, 3.8, 0.16)
		Sfx.play("zomboni_crush", 0.06, -3.0)


func _check_projectile_hits() -> void:
	var tree := get_tree()
	if tree == null:
		return
	for pv: Variant in tree.get_nodes_in_group("projectiles").duplicate():
		var p := pv as Node2D
		if p == null or not is_instance_valid(p) or p.is_queued_for_deletion():
			continue
		var pid := p.get_instance_id()
		if _hit_proj_ids.has(pid):
			continue
		if absf(p.position.x - position.x) > ORB_HIT_X or absf(p.position.y - position.y) > ORB_HIT_Y:
			continue
		var dmg := float(p.get("damage")) if p.get("damage") != null else 20.0
		var dtype := str(p.get("damage_type_override")) if p.get("damage_type_override") != null else ""
		var slow_v := float(p.get("slow_effect")) if p.get("slow_effect") != null else 0.0
		var is_fire := dtype == "burn" or bool(p.get_meta("is_fireball", false))
		var is_ice := dtype == "ice" or slow_v > 0.0 or bool(p.get_meta("element_frost", false))
		var mult := 2.5 if ((orb_type == "ice" and is_fire) or (orb_type == "fire" and is_ice)) else 1.0
		_hit_proj_ids[pid] = true
		var pierce := int(p.get("pierce_remaining")) if p.get("pierce_remaining") != null else 0
		if pierce > 0:
			p.set("pierce_remaining", pierce - 1)
		else:
			p.queue_free()
		take_orb_damage(dmg * mult, "burn" if is_fire else ("ice" if is_ice else "normal"))
		if not is_active:
			return


func take_orb_damage(amount: float, _dtype: String = "normal") -> void:
	if not is_active or amount <= 0.0:
		return
	current_hp = maxf(0.0, current_hp - amount)
	if DisplayServer.get_name() != "headless" and get_parent() != null:
		FeedbackFX.spawn_hit_spark(get_parent(), position, Color(0.65, 0.92, 1.0) if orb_type == "ice" else Color(1.0, 0.60, 0.25))
	if current_hp <= 0.0:
		_notify_boss_counter(false)
		_despawn(true)


func neutralize_by_counter(counter_kind: String) -> bool:
	if not is_active:
		return false
	var matched := (orb_type == "ice" and counter_kind == "flame") or (orb_type == "fire" and counter_kind == "freeze")
	if not matched:
		return false
	var label := "辣椒融冰!" if orb_type == "ice" else "寒冰灭火!"
	if DisplayServer.get_name() != "headless" and get_parent() != null:
		BossCinematicDirector.on_counter_parry(get_parent(), position, Vector2i(-1, -1), label)
	_notify_boss_counter(true)
	_despawn(true, true)
	return true


func _notify_boss_counter(was_exact_counter: bool) -> void:
	var zb := _get_boss()
	if zb == null:
		return
	var ctrl := zb.get_node_or_null("ZombossBattleController")
	if ctrl != null and ctrl.has_method("on_orb_countered"):
		ctrl.call("on_orb_countered", orb_type, was_exact_counter)


func _despawn(with_fx: bool, was_countered: bool = false) -> void:
	if not is_active:
		return
	is_active = false
	remove_from_group(GROUP_NAME)
	if with_fx and get_parent() != null:
		ZombossAttackFXEmitters.spawn_orb_death(get_parent(), position, orb_type, was_countered)
	queue_free()


func _draw() -> void:
	if DisplayServer.get_name() == "headless" or not is_active:
		return
	var w := 64.0; var h := 7.0; var x0 := -w * 0.5; var y0 := -76.0
	draw_rect(Rect2(x0 - 1.0, y0 - 1.0, w + 2.0, h + 2.0), Color(0.08, 0.06, 0.09, 0.88))
	var ratio := clampf(current_hp / maxf(1.0, max_hp), 0.0, 1.0)
	var col := Color(0.40, 0.88, 1.0) if orb_type == "ice" else Color(1.0, 0.46, 0.16)
	draw_rect(Rect2(x0, y0, w * ratio, h), col)
