extends RefCounted
class_name ZombieBoneAcolyte

## Bone flame is a telegraphed, bounded chain across contiguous exposed
## plants of one species, not a summon, global debuff or random backline hit.
const ID := "baiguling_acolyte"
const CAST := "bone_flame"
const MIN_REACH := 72.0
const MAX_REACH := 330.0
const WINDUP := 0.8
const RECOVERY := 0.6
const COOLDOWN := 6.0
const DAMAGE := [70.0, 55.0, 40.0]
const NEIGHBORS := [Vector2i(-1,0), Vector2i(0,-1), Vector2i(0,1), Vector2i(1,0)]

static func is_acolyte(zb: ZombieBase) -> bool:
	return zb != null and zb.zombie_data != null and zb.zombie_data.zombie_id == ID

static func crown_stage(zb: ZombieBase) -> int:
	if zb.armor_broken or zb.current_armor_health <= 0.0: return 3
	var ratio := zb.current_armor_health / maxf(1.0, zb.zombie_data.armor_health * zb.custom_hp_mult)
	return 2 if ratio < .33 else (1 if ratio < .66 else 0)

static func anim_name(zb: ZombieBase, base: String) -> String:
	var root := base
	for ending in ["_armless","_dmg1","_dmg2","_alt"]:
		if root.ends_with(ending): root = root.trim_suffix(ending)
	var suffix: String = ["","_dmg1","_dmg2","_alt"][crown_stage(zb)]
	return root + suffix + ("_armless" if zb.arm_dropped else "")

static func _exposed(grid: GridManager, cell: Vector2i) -> PlantBase:
	if grid == null or cell.x < 0 or cell.x >= GridManager.COLS or cell.y < 0 or cell.y >= GridManager.ROWS: return null
	var p := grid.get_bite_target_at(cell.y,cell.x) as PlantBase
	if not is_instance_valid(p) or not p.is_active or p.plant_data == null or p.plant_data.plant_type == "trap": return null
	return p

static func choose_chain(zb: ZombieBase) -> Array[Dictionary]:
	var grid := zb._get_grid_manager()
	var out: Array[Dictionary] = []
	if grid == null or zb.row < 0 or zb.row >= GridManager.ROWS or crown_stage(zb) == 3: return out
	var nearest: PlantBase = null
	var best := INF
	var cell := Vector2i(-1,zb.row)
	for col in range(GridManager.COLS):
		var c := Vector2i(col,zb.row)
		var p := _exposed(grid,c)
		if p == null: continue
		var dx := zb.position.x-grid.grid_to_world(c.y,c.x).x
		if dx >= -12.0 and dx < best:
			best=dx;nearest=p;cell=c
	# A close defender stops the spell rather than being bypassed.
	if nearest == null or best < MIN_REACH or best > MAX_REACH: return out
	var species := nearest.plant_data.plant_id
	var seen: Array[PlantBase] = [nearest]
	out.append({"cell":cell,"plant":nearest,"species":species})
	# Each hop is adjacent to the preceding plant. Different species, shells,
	# open gaps and duplicate cells of the same giant plant break the chain.
	while out.size() < DAMAGE.size() + BiomeEnvCombatHooks.get_bone_acolyte_extra_chain(zb):
		var found := false
		for offset: Vector2i in NEIGHBORS:
			var next_cell := cell+offset
			var p := _exposed(grid,next_cell)
			if p == null or p in seen or p.plant_data.plant_id != species: continue
			seen.append(p);out.append({"cell":next_cell,"plant":p,"species":species})
			cell=next_cell;found=true;break
		if not found: break
	return out

static func _show(zb: ZombieBase, frame: int) -> void:
	var sp := zb.anim_sprite
	var name := anim_name(zb,CAST)
	if sp == null or sp.sprite_frames == null or not sp.sprite_frames.has_animation(name): return
	if sp.animation != name: sp.play(name)
	sp.pause()
	sp.set_frame_and_progress(clampi(frame,0,sp.sprite_frames.get_frame_count(name)-1),0.0)
	zb.trait_state["bone_flame_frame"]=frame

static func sync_damage(zb: ZombieBase) -> bool:
	if not is_acolyte(zb) or not zb.trait_state.has("bone_flame_path") or crown_stage(zb)==3: return false
	_show(zb,int(zb.trait_state.get("bone_flame_frame",0)))
	return true

static func cancel_cast(zb: ZombieBase) -> void:
	if not is_acolyte(zb) or not zb.trait_state.has("bone_flame_path"): return
	zb.trait_state.erase("bone_flame_path")
	zb.trait_state.erase("bone_flame_elapsed")
	zb.trait_state.erase("bone_flame_frame")
	var sp:=zb.anim_sprite
	if sp != null and sp.sprite_frames != null:
		var name:=anim_name(zb,"eat" if zb.is_eating else "walk")
		if sp.sprite_frames.has_animation(name): sp.play(name)

static func process_state(zb: ZombieBase, delta: float) -> bool:
	if not zb.is_active or zb.is_stunned: return false
	if crown_stage(zb)==3:
		cancel_cast(zb);return false
	var st:=zb.trait_state
	st["bone_flame_cd"]=maxf(0.0,float(st.get("bone_flame_cd",2.0))-delta)
	if st.has("bone_flame_path"):
		var prev:=float(st.get("bone_flame_elapsed",0.0))
		var t:=prev+delta
		st["bone_flame_elapsed"]=t
		if prev < WINDUP and t >= WINDUP:
			_show(zb,4)
			_resolve(zb,st["bone_flame_path"])
		elif t < WINDUP+RECOVERY:
			_show(zb,mini(3,int(t/WINDUP*4.0)) if t < WINDUP else mini(7,4+int((t-WINDUP)/RECOVERY*4.0)))
		if t>=WINDUP+RECOVERY: cancel_cast(zb)
		return true
	if zb.is_eating or float(st["bone_flame_cd"])>0.0: return false
	var path:=choose_chain(zb)
	if path.is_empty():
		st["bone_flame_cd"]=0.4
		return false
	st["bone_flame_cd"]=COOLDOWN
	st["bone_flame_path"]=path
	st["bone_flame_elapsed"]=0.0
	_show(zb,0)
	if not zb.is_hidden_in_fog() and zb.get_parent()!=null:
		for entry in path:
			var p:PlantBase=entry["plant"]
			FeedbackFX.spawn_ring_burst(zb.get_parent(),p.position+Vector2(0,-12),Color(.35,.91,1.0,.85),54.0,WINDUP)
	return true

static func _resolve(zb: ZombieBase, path: Array) -> int:
	if path.is_empty() or not zb.is_active or crown_stage(zb)==3: return 0
	var grid:=zb._get_grid_manager()
	if grid==null: return 0
	var head:Dictionary=path[0]
	if not is_instance_valid(head.get("plant")): return 0
	var start:Vector2i=head["cell"]
	var dx:=zb.position.x-grid.grid_to_world(start.y,start.x).x
	if start.y!=zb.row or dx<MIN_REACH or dx>MAX_REACH: return 0
	# An inserted close defender also cancels the original first target.
	var now:=choose_chain(zb)
	if now.is_empty() or now[0].get("plant")!=head.get("plant") or now[0].get("cell")!=start: return 0
	var hit:Array[PlantBase]=[]
	for entry:Dictionary in path:
		var c:Vector2i=entry["cell"]
		var v:Variant=entry["plant"]
		if not is_instance_valid(v): break
		var p:=_exposed(grid,c)
		if p==null or p!=v or p.plant_data.plant_id!=entry["species"] or p in hit: break
		hit.append(p)
		if hit.size() >= DAMAGE.size() + BiomeEnvCombatHooks.get_bone_acolyte_extra_chain(zb): break
	# Validate entire prefix before applying damage: a lethal first hit may
	# remove its cell, but does not eliminate an already-connected hop.
	var cast_offset:=Vector2(-63,-50)
	if zb.anim_sprite!=null and zb.anim_sprite.flip_h: cast_offset.x=-cast_offset.x
	var origin:=zb.position+cast_offset*zb.scale
	for i in range(hit.size()):
		var p:=hit[i]
		if not is_instance_valid(p) or not p.is_active: break
		var impact:=p.position+Vector2(0,-15)
		_flame_link(zb,origin,impact)
		p.take_damage(float(DAMAGE[mini(i, DAMAGE.size() - 1)])*zb.custom_dmg_mult,zb)
		origin=impact
	return hit.size()

static func _flame_link(zb: ZombieBase, a: Vector2, b: Vector2) -> void:
	if zb.get_parent()==null or zb.is_hidden_in_fog() or DisplayServer.get_name()=="headless": return
	var line:=Line2D.new()
	line.z_index=12;line.width=4.0;line.default_color=Color(.4,1,.92,.94)
	var midpoint:=a.lerp(b,.5)+Vector2(0,-18)
	line.points=PackedVector2Array([a,midpoint,b])
	zb.get_parent().add_child(line)
	FeedbackFX.spawn_ring_burst(zb.get_parent(),b,Color(.44,1,.88,.92),45.0,.4)
	var tw:=line.create_tween()
	tw.tween_property(line,"modulate:a",0.0,.32)
	tw.tween_callback(line.queue_free)

static func spawn_death(zb: ZombieBase) -> bool:
	if not is_acolyte(zb) or zb.get_parent()==null: return false
	if not zb.arm_dropped:
		zb.arm_dropped=true
		ZombieDeathFX.spawn_arm_drop(zb.get_parent(),zb.position,zb._get_base_tint(),ID,zb.scale)
	var df:=ZombieVisualAssets.get_death_frames(ID)
	if not df.has_animation("die"): return false
	# A lethal HP-only hit may leave armor alive. Visually break the crown once
	# before spawning the bare-head corpse; the normal armor-break path already
	# produced debris when the crown was depleted.
	if crown_stage(zb)<3:
		ZombieDeathFX.spawn_armor_pop(zb.get_parent(),zb.position,ID,zb._get_base_tint(),zb.scale)
	var name: String = "die"
	var sp:=AnimatedSprite2D.new()
	sp.name="AcolyteDeath"
	sp.sprite_frames=df;sp.z_index=4;sp.modulate=zb._get_base_tint()
	var layout:=ZombieVisualAssets.get_sprite_layout(ID)
	sp.scale=(layout.get("scale",Vector2(.78,.78)) as Vector2)*zb.scale
	sp.flip_h=zb.anim_sprite.flip_h if zb.anim_sprite!=null else false
	var pos:=zb._base_sprite_pos
	if sp.flip_h: pos.x=-pos.x
	sp.position=zb.position+pos*zb.scale
	zb.get_parent().add_child(sp)
	sp.animation_finished.connect(func():
		if is_instance_valid(sp):
			var tw:=sp.create_tween()
			tw.tween_interval(.30);tw.tween_property(sp,"modulate:a",0.0,.35);tw.tween_callback(sp.queue_free)
	)
	sp.play(name)
	if zb._last_damage_type=="ice": FeedbackFX.spawn_ring_burst(zb.get_parent(),zb.position,Color(.5,.92,1,.92),54.0,.32)
	return true
