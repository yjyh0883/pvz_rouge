extends RefCounted
class_name ZombieBoneLord

## Heavy Boss: real ordinary sword impacts earn stance; special attacks never
## come from the generic timed summon/stomp controller.
const ID := "baiguling_lord"
const MELEE := 82.0
const STANCE_CAP := 3
const WINDUP := 1.5
const RECOVER := .8
const STAGGER := 2.0

static func is_lord(zb: ZombieBase) -> bool:
	return zb != null and zb.zombie_data != null and zb.zombie_data.zombie_id == ID

static func armored(zb: ZombieBase) -> bool:
	return not zb.armor_broken and zb.current_armor_health>0.0

static func anim_name(zb: ZombieBase, base:String) -> String:
	var root:=base
	for ending in ["_armless","_dmg1","_dmg2","_alt"]:
		if root.ends_with(ending):root=root.trim_suffix(ending)
	return root+("_alt" if not armored(zb) and root!="armor_break" and root!="die" else "")+("_armless" if zb.arm_dropped and root!="die" else "")

static func _show(zb:ZombieBase, root:String, frame:int)->void:
	var sp:=zb.anim_sprite
	var anim:=anim_name(zb,root)
	zb.trait_state["lord_frame"]=frame
	if sp==null or sp.sprite_frames==null or not sp.sprite_frames.has_animation(anim):return
	if sp.animation!=anim:sp.play(anim)
	sp.pause()
	sp.set_frame_and_progress(clampi(frame,0,sp.sprite_frames.get_frame_count(anim)-1),0.0)

static func sync_damage(zb:ZombieBase)->bool:
	if not is_lord(zb) or not zb.trait_state.has("lord_pose"):return false
	_show(zb,str(zb.trait_state["lord_pose"]),int(zb.trait_state.get("lord_frame",0)))
	return true

static func _cell_target(grid:GridManager, cell:Vector2i)->PlantBase:
	if grid==null or cell.x<0 or cell.x>=GridManager.COLS or cell.y<0 or cell.y>=GridManager.ROWS:return null
	var p:=grid.get_bite_target_at(cell.y,cell.x) as PlantBase
	if not is_instance_valid(p) or not p.is_active or p.plant_data==null or p.plant_data.plant_type=="trap":return null
	return p

static func nearest(zb:ZombieBase)->Dictionary:
	var grid:=zb._get_grid_manager()
	if grid==null or zb.row<0 or zb.row>=GridManager.ROWS:return {}
	var choice:Dictionary={}
	var best:=INF
	for c in range(GridManager.COLS):
		var cell:=Vector2i(c,zb.row)
		var p:=_cell_target(grid,cell)
		if p==null:continue
		var dx:=zb.position.x-grid.grid_to_world(cell.y,cell.x).x
		if dx>=-12.0 and dx<best:
			best=dx;choice={"cell":cell,"plant":p,"dx":dx}
	return choice

static func _lord_phase(zb:ZombieBase)->int:
	var ctrl:=zb.get_node_or_null("BossFsmController") as BossFsmController
	return ctrl.get_phase() if ctrl!=null else (1 if armored(zb) else 2)

static func _clear_marks(zb:ZombieBase)->void:
	for n in zb.trait_state.get("lord_fx_marks",[]):
		if is_instance_valid(n):n.queue_free()
	zb.trait_state.erase("lord_fx_marks")
	zb.trait_state.erase("lord_cells")
	BossCinematicDirector.on_skill_cancel(zb,false)

static func cleanup(zb:ZombieBase)->void:
	if is_lord(zb):_clear_marks(zb)

static func _walk(zb:ZombieBase)->void:
	_clear_marks(zb)
	for key in ["lord_pose","lord_frame","lord_elapsed","lord_duration","lord_target","lord_hit","lord_interrupt_damage"]:
		zb.trait_state.erase(key)
	zb.is_eating=false;zb.current_target=null
	var sp:=zb.anim_sprite
	var n:=anim_name(zb,"walk")
	if sp!=null and sp.sprite_frames!=null and sp.sprite_frames.has_animation(n):
		if sp.animation!=n or not sp.is_playing():sp.play(n)
		zb._sync_anim_speed()

static func _begin(zb:ZombieBase,pose:String,dur:float,target:Dictionary={})->void:
	_clear_marks(zb)
	var st:=zb.trait_state
	st["lord_pose"]=pose;st["lord_elapsed"]=0.0;st["lord_duration"]=dur;st["lord_hit"]=false
	st["lord_target"]=target
	st["lord_interrupt_damage"]=0.0
	zb.is_eating=pose=="eat";zb.current_target=target.get("plant") if zb.is_eating else null
	_show(zb,pose,0)

static func _mark(zb:ZombieBase,cells:Array[Vector2i])->void:
	zb.trait_state["lord_cells"]=cells
	if zb.is_hidden_in_fog() or zb.get_parent()==null:return
	BossCinematicDirector.on_skill_prepare(zb,str(zb.trait_state.get("lord_pose","bone_sweep")),null,_lord_phase(zb))
	Sfx.play("boss_charge",.04,-2.0)

static func interrupt_threshold(zb:ZombieBase)->float:
	return clampf(ZombieAffix.get_effective_max_total_hp(zb)*.07,120.0,550.0)

static func on_damage(zb:ZombieBase,amount:float)->void:
	if not is_lord(zb) or not zb.is_active or zb.current_health<=0.0 or amount<=0.0:return
	BossPatrolInterruptHelper.on_damage_taken(zb,amount)
	var st:=zb.trait_state
	if str(st.get("lord_pose","")) not in ["bone_sweep","bone_dash_slash"] or bool(st.get("lord_hit",false)):return
	st["lord_interrupt_damage"]=float(st.get("lord_interrupt_damage",0.0))+amount
	if float(st["lord_interrupt_damage"])>=interrupt_threshold(zb):
		st["lord_stance"]=0;BossFxChoreographer.on_lord_stance_changed(zb,0);BossControlService.clear_phase_unstoppable(zb)
		BossCinematicDirector.on_skill_cancel(zb,true)
		_begin(zb,"stance_break",STAGGER)

static func begin_armor_break(zb:ZombieBase,suppress_pop:bool)->bool:
	if not is_lord(zb):return false
	BossPatrolInterruptHelper.on_armor_broken(zb)
	var interrupted:=str(zb.trait_state.get("lord_pose","")) in ["bone_sweep","bone_dash_slash"] and not bool(zb.trait_state.get("lord_hit",false))
	zb.trait_state["lord_stance"]=0;BossFxChoreographer.on_lord_stance_changed(zb,0)
	if suppress_pop:_walk(zb);return true
	if interrupted:BossCinematicDirector.on_skill_cancel(zb,true)
	_begin(zb,"armor_break",STAGGER if interrupted else .8)
	return true

static func _select_special(zb:ZombieBase,target:Dictionary)->void:
	var grid:=zb._get_grid_manager()
	var cell:Vector2i=target["cell"]
	var cells:Array[Vector2i]=[]
	var count:=0
	for rr in range(maxi(0,cell.y-1),mini(GridManager.ROWS,cell.y+2)):
		var c:=Vector2i(cell.x,rr);cells.append(c)
		if _cell_target(grid,c)!=null:count+=1
	var sweep:=armored(zb) and float(target["dx"])<=MELEE+40.0 and count>=2
	var pose:="bone_sweep" if sweep else "bone_dash_slash"
	zb.trait_state["lord_stance"]=0;BossFxChoreographer.on_lord_stance_changed(zb,0)
	_begin(zb,pose,WINDUP+RECOVER,target)
	if not sweep:cells=[cell]
	_mark(zb,cells)

static func _resolve(zb:ZombieBase,pose:String)->bool:
	var grid:=zb._get_grid_manager()
	if grid==null:return false
	var st:=zb.trait_state
	if pose=="bone_sweep":
		if not armored(zb):return false
		var hit:Array[PlantBase]=[]
		for cell:Vector2i in st.get("lord_cells",[]):
			var p:=_cell_target(grid,cell)
			if p==null or p in hit:continue
			hit.append(p)
			p.take_damage((200.0 if cell.y==zb.row else 140.0)*zb.custom_dmg_mult,zb)
		return not hit.is_empty()
	# The dash and ordinary strike keep the exact target locked: inserting a
	# new wall, shoveling or moving it cancels without striking the replacement.
	var raw:Dictionary=st.get("lord_target",{})
	var v:Variant=raw.get("plant")
	if not is_instance_valid(v):return false
	var now:=nearest(zb)
	if now.is_empty() or now.get("plant")!=v or now.get("cell")!=raw.get("cell"):return false
	var dx:=float(now["dx"])
	var p:=v as PlantBase
	if pose=="eat":
		if dx>MELEE or not zb.is_eating:return false
		zb.set_meta("_is_real_bite",true);p.take_damage(zb.zombie_data.attack_damage*zb.custom_dmg_mult*BrainTraitService.get_zombie_bite_mult(),zb)
		if is_instance_valid(zb):zb.remove_meta("_is_real_bite")
		st["lord_stance"]=mini(STANCE_CAP,int(st.get("lord_stance",0))+1);BossFxChoreographer.on_lord_stance_changed(zb,int(st["lord_stance"]))
		return true
	if dx>GridManager.CELL_SIZE.x+MELEE:return false
	# Step no more than one tile, stop to the right of the first obstruction.
	var dash_from:=zb.position
	var step:=clampf(dx-52.0,0.0,GridManager.CELL_SIZE.x)
	zb.position.x-=step;ZombieSpatialCache.invalidate()
	p.take_damage(260.0*zb.custom_dmg_mult,zb);BossFxChoreographer.on_lord_dash_slash(zb,dash_from,zb.position,p.position)
	return true

static func _record_skill(zb:ZombieBase,pose:String)->void:
	var ctrl:=zb.get_node_or_null("BossFsmController") as BossFsmController
	if ctrl!=null:
		ctrl.skills_cast_count+=1
		ctrl._last_skill_id=pose;ctrl._last_skill_ms=BattleClock.now_ms()
	if zb.get_parent()!=null and not zb.is_hidden_in_fog():Sfx.play("gargantuar_thump",.06,-2.0)

static func process_state(zb:ZombieBase,delta:float)->bool:
	if not is_lord(zb) or not zb.is_active or zb.is_stunned:return false
	var st:=zb.trait_state
	var pose:=str(st.get("lord_pose",""))
	if pose!="":
		var elapsed:=float(st.get("lord_elapsed",0.0))
		var dur:=float(st.get("lord_duration",1.0))
		var t:=elapsed+delta;st["lord_elapsed"]=t
		if pose in ["armor_break","stance_break"]:
			_show(zb,pose,mini(7,int(t*(10.0 if pose=="armor_break" else 11.0))))
			if t>=dur:_walk(zb)
			return true
		if pose=="eat" and not zb.is_eating:_walk(zb);return false
		var impact:=dur*.5 if pose=="eat" else WINDUP
		var hit_frame:=6 if pose=="bone_sweep" else 5
		var total_frames:=12 if pose=="bone_sweep" else 10
		if not bool(st.get("lord_hit",false)) and t>=impact:
			_show(zb,pose,hit_frame);st["lord_hit"]=true
			_resolve(zb,pose)
			if pose!="eat":_record_skill(zb,pose);BossCinematicDirector.on_skill_execute(zb,pose,null,_lord_phase(zb))
			_clear_marks(zb)
		elif t<dur:
			if pose!="eat" and t<impact:BossCinematicDirector.on_skill_prepare_progress(zb,clampf(t/maxf(.01,impact),0.0,1.0),_lord_phase(zb))
			var f:=mini(hit_frame-1,int(t/impact*hit_frame)) if t<impact else mini(total_frames-1,hit_frame+int((t-impact)/maxf(.01,dur-impact)*(total_frames-hit_frame)))
			_show(zb,pose,f)
		if t>=dur:_walk(zb)
		return true
	var in_grace: bool = BossPatrolHelper.consume_grace_timer(zb, delta)
	var target:=nearest(zb)
	if not target.is_empty():
		var dx:=float(target["dx"])
		if not in_grace and int(st.get("lord_stance",0))>=STANCE_CAP and dx<=GridManager.CELL_SIZE.x+MELEE:
			_select_special(zb,target);return true
		if dx<=MELEE:
			var dur:=zb.zombie_data.attack_cooldown*(1.0 if armored(zb) else .72)/maxf(.1,IZombiePotionCombat.bite_speed(zb))
			_begin(zb,"eat",dur,target);return true
	_walk(zb)
	return false

static func _drop_remaining_armor(zb:ZombieBase)->void:
	# Unbroken direct-death or a lethal hit before the baked F2 armor-break.
	for part in [{"id":"helmet_broken","offset":Vector2(-5.55,-77.24),"travel":Vector2(-42,-24)},{"id":"shoulder_left_broken","offset":Vector2(-12.45,-43.08),"travel":Vector2(-55,-15)},{"id":"shoulder_right_broken","offset":Vector2(20.56,-42.31),"travel":Vector2(52,-18)}]:
		var tex:=ZombieDamageVisuals.get_part_texture("baiguling_lord_"+str(part["id"]))
		if tex==null:continue
		var node:=Sprite2D.new()
		node.texture=tex;node.scale=Vector2(.78,.78)*zb.scale;node.z_index=6
		node.position=zb.position+(part["offset"] as Vector2)*zb.scale
		zb.get_parent().add_child(node)
		var start:=node.position
		var mid:=start+(part["travel"] as Vector2)*zb.scale
		var end:=Vector2(mid.x,zb.position.y+34.0*zb.scale.y)
		var tw:=node.create_tween()
		tw.tween_property(node,"position",mid,.22)
		tw.tween_property(node,"position",end,.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_interval(.12);tw.tween_property(node,"modulate:a",0.0,.3);tw.tween_callback(node.queue_free)

static func spawn_death(zb:ZombieBase)->bool:
	if not is_lord(zb) or zb.get_parent()==null:return false
	var df:=ZombieVisualAssets.get_death_frames(ID)
	if not df.has_animation("die"):return false
	if not zb.arm_dropped:
		zb.arm_dropped=true;ZombieDeathFX.spawn_arm_drop(zb.get_parent(),zb.position,zb._get_base_tint(),ID,zb.scale)
	if armored(zb) or (str(zb.trait_state.get("lord_pose",""))=="armor_break" and float(zb.trait_state.get("lord_elapsed",0.0))<.2):_drop_remaining_armor(zb)
	var sp:=AnimatedSprite2D.new()
	sp.name="BoneLordDeath";sp.sprite_frames=df;sp.z_index=4;sp.modulate=zb._get_base_tint()
	var layout:=ZombieVisualAssets.get_sprite_layout(ID)
	sp.scale=(layout.get("scale",Vector2(.78,.78)) as Vector2)*zb.scale
	sp.flip_h=zb.anim_sprite.flip_h if zb.anim_sprite!=null else false
	var pos:=zb._base_sprite_pos
	if sp.flip_h:pos.x=-pos.x
	sp.position=zb.position+pos*zb.scale
	zb.get_parent().add_child(sp)
	sp.animation_finished.connect(func():
		if is_instance_valid(sp):
			var tw:=sp.create_tween()
			tw.tween_interval(.3);tw.tween_property(sp,"modulate:a",0.0,.35);tw.tween_callback(sp.queue_free)
	)
	sp.play("die")
	if zb._last_damage_type=="ice":FeedbackFX.spawn_ring_burst(zb.get_parent(),zb.position,Color(.5,.92,1,.92),54.0,.32)
	return true
