extends Node2D
class_name BoneMarshalBattle

## Bounded bone economy and three mutually dependent battlefield actions.
const ID := "baiguling_banner"
const SKILLS := ["bone_barricade", "bone_shatter", "bone_salvage"]
const STOCK_CAP := 4
const WALL_HP := 240.0
const RADIUS := 340.0
const REGEN_INTERVAL := 12.0
const SHIELD_SECONDS := 5.0
const SHIELD_CAP := 280.0

var boss: ZombieBase
var stock: int = 2
var walls: Array[BoneMarshalBarricade] = []
var regen_t: float = REGEN_INTERVAL
var shield: float = 0.0
var shield_t: float = 0.0
var marked_wall: BoneMarshalBarricade
var marked_plant: Node2D


static func is_marshal(zb: ZombieBase) -> bool:
	return zb != null and zb.is_boss and zb.zombie_data != null and zb.zombie_data.zombie_id == ID


static func get_for(zb: ZombieBase) -> BoneMarshalBattle:
	return zb.get_node_or_null("BoneMarshalBattle") as BoneMarshalBattle if is_marshal(zb) else null


static func ensure(zb: ZombieBase) -> BoneMarshalBattle:
	if not is_marshal(zb):
		return null
	var existing := get_for(zb)
	if existing != null:
		return existing
	var state := BoneMarshalBattle.new()
	state.name = "BoneMarshalBattle"
	state.boss = zb
	zb.add_child(state)
	return state


static func normalize_skill(zb: ZombieBase, sid: String) -> String:
	if not is_marshal(zb):
		return sid
	match sid:
		"bone_banner_rally": return "bone_barricade"
		"elemental_barrage": return "bone_shatter"
		"summon_squad": return "bone_salvage"
	return sid if sid in SKILLS else "bone_barricade"


func _ready() -> void:
	z_index = 6
	EventBus.zombie_died.connect(_on_zombie_died)


func _exit_tree() -> void:
	if EventBus.zombie_died.is_connected(_on_zombie_died):
		EventBus.zombie_died.disconnect(_on_zombie_died)
	clear_all()


func _process(delta: float) -> void:
	if not is_instance_valid(boss) or not boss.is_active:
		clear_all()
		set_process(false)
		return
	regen_t -= delta
	if regen_t <= 0.0:
		regen_t = REGEN_INTERVAL
		stock = mini(STOCK_CAP, stock+1)
	if shield_t > 0.0:
		shield_t = maxf(0.0, shield_t-delta)
		if shield_t <= 0.0: shield = 0.0
	_prune()
	queue_redraw()


func _on_zombie_died(dead: Node) -> void:
	if dead == boss:
		clear_all();return
	var z := dead as ZombieBase
	if not is_instance_valid(boss) or not boss.is_active or z == null or z.is_boss or z.zombie_data == null:
		return
	if maxi(int(z.get_meta("spawn_rank", -1)), int(ZombieSpawnRanks.classify(z.zombie_data))) >= 3:
		return
	if abs(z.row-boss.row) <= 1 and z.global_position.distance_to(boss.global_position) <= RADIUS:
		stock = mini(STOCK_CAP,stock+1)
		queue_redraw()


func clear_all() -> void:
	clear_mark()
	for w in walls:
		if is_instance_valid(w): w.deactivate()
	walls.clear()
	shield = 0.0; shield_t = 0.0


func clear_mark() -> void:
	BossFxChoreographer.clear_marshal_shatter_mark(boss)
	if is_instance_valid(marked_wall): marked_wall.marked_target = null
	marked_wall = null; marked_plant = null


func _prune() -> void:
	for i in range(walls.size()-1,-1,-1):
		if not is_instance_valid(walls[i]) or not walls[i].is_active:
			walls.remove_at(i)


func _wall_in_row(r: int) -> bool:
	for w in walls:
		if is_instance_valid(w) and w.is_active and w.row == r: return true
	return false


func _closest_plant(r: int, front_x: float, reach: float = 10000.0) -> Node2D:
	var grid := boss._get_grid_manager()
	if grid == null: return null
	var best: Node2D
	var best_dx := reach
	for c in range(GridManager.COLS):
		var p := grid.get_bite_target_at(r,c) as Node2D
		if p == null or not is_instance_valid(p) or not bool(p.get("is_active")): continue
		var pd := p.get("plant_data") as PlantData
		if pd != null and pd.plant_type == "trap": continue
		var dx := front_x-p.global_position.x
		if dx > 0.0 and dx < best_dx:
			best = p;best_dx = dx
	return best


func _anchor_for(r: int) -> ZombieBase:
	if r == boss.row: return boss
	var anchor: ZombieBase
	for n in ZombieSpatialCache.get_near_rows(get_tree(), boss.row, 1):
		var z := n as ZombieBase
		if z == null or not is_instance_valid(z) or not z.is_active or z.is_boss or z.row != r: continue
		if z.global_position.distance_to(boss.global_position) > RADIUS: continue
		if anchor == null or z.global_position.x < anchor.global_position.x: anchor = z
	return anchor


func _placement(r: int) -> Variant:
	var grid := boss._get_grid_manager()
	if grid == null or _wall_in_row(r): return null
	var anchor := _anchor_for(r)
	if anchor == null: return null
	var ax := anchor.global_position.x
	var x := minf(ax-130.0,grid.to_global(Vector2(GridManager.GRID_START_X+GridManager.COLS*GridManager.CELL_SIZE.x,0)).x-8.0)
	var p := _closest_plant(r,ax)
	if p != null: x = maxf(x,p.global_position.x+32.0)
	if x > ax-26.0 or x < grid.to_global(Vector2(GridManager.GRID_START_X+20.0,0)).x: return null
	var y := grid.to_global(grid.grid_to_world(r,0)).y
	var cell := grid.get_cell_at_world(grid.to_local(Vector2(x,y)))
	if cell != null and cell.terrain_type == TerrainRule.TerrainType.WATER: return null
	return Vector2(x,y)


func _candidate_rows(phase: int) -> Array[int]:
	var rows: Array[int] = [boss.row]
	if phase >= 2:
		for dr in [-1,1]:
			if boss.row+dr >= 0 and boss.row+dr < GridManager.ROWS: rows.append(boss.row+dr)
	return rows


func can_build(phase: int) -> bool:
	_prune()
	if stock <= 0 or walls.size() >= (2 if phase >= 2 else 1): return false
	for r in _candidate_rows(phase):
		if _placement(r) != null: return true
	return false


func can_shatter() -> bool:
	_prune()
	for w in walls:
		var a := _anchor_for(w.row)
		if a != null and a.global_position.x > w.global_position.x+20.0 and _closest_plant(w.row,w.global_position.x,360.0) != null: return true
	return false


func eligible(sid: String, phase: int) -> bool:
	_prune()
	match sid:
		"bone_barricade": return can_build(phase)
		"bone_shatter": return can_shatter()
		"bone_salvage": return not walls.is_empty() and shield <= 0.0
	return false


func build(phase: int) -> int:
	_prune()
	var made := 0
	var limit := 2 if phase >= 2 else 1
	for r in _candidate_rows(phase):
		if stock <= 0 or walls.size() >= limit: break
		var pos_v: Variant = _placement(r)
		if pos_v == null: continue
		var wall := BoneMarshalBarricade.new()
		wall.row = r;wall.max_health = WALL_HP;wall.current_health = WALL_HP
		boss.get_parent().add_child(wall)
		wall.global_position = pos_v as Vector2
		walls.append(wall)
		stock -= 1;made += 1
	if made > 0:
		_popup("白骨拒马 ×%d" % made);BossFxChoreographer.on_marshal_barricades(boss, walls)
	return made


func prepare(sid: String) -> void:
	clear_mark()
	if sid != "bone_shatter": return
	_prune()
	for w in walls:
		var a := _anchor_for(w.row)
		var p := _closest_plant(w.row,w.global_position.x,360.0)
		if p != null and a != null and a.global_position.x > w.global_position.x+20.0:
			marked_wall = w;marked_plant = p
			w.marked_target = p;BossFxChoreographer.on_marshal_shatter_mark(boss, w, p)
			_popup("碎骨预警！")
			return


func shatter(phase: int) -> bool:
	# Strictly bound to the telegraphed wall and target. No retarget on break.
	var w := marked_wall;var p := marked_plant
	clear_mark();_prune()
	if not is_instance_valid(w) or not w.is_active or not is_instance_valid(p) or not bool(p.get("is_active")):
		_popup("碎骨中断");BossCinematicDirector.on_counter_parry(boss.get_parent(), boss.position, Vector2i(-1, -1), "碎骨破招!");return false
	var a := _anchor_for(w.row)
	if a == null or a.global_position.x <= w.global_position.x+20.0 or int((p.get("grid_pos") as Vector2i).y) != w.row or p.global_position.x >= w.global_position.x or w.global_position.x-p.global_position.x > 360.0:
		_popup("碎骨中断");return false
	var origin := w.position
	var dest := p.position
	w.deactivate()
	_prune()
	if DisplayServer.get_name() != "headless":
		FeedbackFX.spawn_ring_burst(boss.get_parent(), origin, Color(0.69,0.92,0.93,0.9), 45.0,0.25)
		FeedbackFX.spawn_ring_burst(boss.get_parent(), dest, Color(1.0,0.62,0.25,0.9), 38.0,0.26)
	p.call("take_damage", 140.0 if phase >= 3 else 100.0, boss);BossCinematicDirector.on_plant_hit(boss, p, not is_instance_valid(p) or not bool(p.get("is_active")), Color(0.60, 0.94, 0.91));BossFxChoreographer.on_marshal_shatter_fire(boss, origin, dest)
	_popup("碎骨破城！")
	return true


func salvage() -> float:
	_prune()
	if walls.is_empty() or shield > 0.0: return 0.0
	var value := 0.0;var w_pos: Array[Vector2] = []
	for w in walls:
		w_pos.append(w.position);value += w.current_health*0.65;w.deactivate()
	walls.clear();BossFxChoreographer.on_marshal_salvage(boss, w_pos)
	shield = minf(SHIELD_CAP,minf(boss.zombie_data.max_health*boss.custom_hp_mult*0.15,value))
	shield_t = SHIELD_SECONDS if shield > 0.0 else 0.0
	if shield > 0.0: _popup("残阵骨甲 +%d" % int(shield))
	return shield


static func absorb(zb: ZombieBase, amount: float, damage_type: String) -> float:
	var state := get_for(zb)
	if state == null or state.shield <= 0.0 or amount <= 0.0 or damage_type == "execute": return amount
	var absorbed := minf(amount,state.shield)
	state.shield -= absorbed
	if state.shield <= 0.0: state.shield_t = 0.0
	state.queue_redraw()
	return amount-absorbed


func execute(sid: String, phase: int) -> void:
	match sid:
		"bone_barricade": build(phase)
		"bone_shatter": shatter(phase)
		"bone_salvage": salvage()


func _popup(msg: String) -> void:
	if is_instance_valid(boss) and boss.get_parent() != null:
		FeedbackFX.spawn_floating_text(boss.get_parent(),boss.position+Vector2(0,-86),msg,Color(0.60,0.94,0.91),16)


func _draw() -> void:
	if not is_instance_valid(boss) or not boss.is_active: return
	for i in range(STOCK_CAP):
		var c := Vector2(-21+14*i,-111)
		draw_circle(c,5.5,Color(0.14,0.11,0.16))
		draw_circle(c,4.0,Color(0.76,0.94,0.85) if i < stock else Color(0.34,0.32,0.35))
	if shield > 0.0:
		draw_arc(Vector2(0,-23),52.0,0,TAU,36,Color(0.57,0.94,0.84,0.62),3.0,true)
		draw_rect(Rect2(-30,-104,60,4),Color(0.12,0.10,0.13,0.9))
		draw_rect(Rect2(-30,-104,60.0*shield/SHIELD_CAP,4),Color(0.58,0.94,0.87))
