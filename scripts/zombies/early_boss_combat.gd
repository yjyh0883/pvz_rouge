extends RefCounted
class_name EarlyBossCombat

const ASH_CAP: float = 0.50
const COB_CAP: float = 0.55
const MOWER_CAP: float = 0.65
const ACT3_SOFT_ARMOR_THRESHOLD: float = 35.0
const ACT3_SOFT_ARMOR_REDUCTION: float = 6.0
const ACT3_SOFT_ARMOR_MIN_RATIO: float = 0.45

static func is_sample(z: ZombieBase) -> bool:
	return z!=null and z.zombie_data!=null and EarlyBossCatalog.is_sample(z.zombie_data.zombie_id)
static func has_boss_cap(z: ZombieBase) -> bool:
	return is_sample(z) and z.is_boss
static func id(z: ZombieBase) -> String: return z.zombie_data.zombie_id if is_sample(z) else ""
static func is_metal(z: ZombieBase) -> bool: return id(z) in ["frontyard_bucket_breaker","frontyard_tackle_captain"]
static func nearest_contact(z: ZombieBase, reach: float) -> Dictionary:
	var grid:=z._get_grid_manager()
	if grid==null: return {}
	var best: Dictionary={}
	var dx_best:=reach
	for c in range(GridManager.COLS):
		var p:=grid.get_bite_target_at(z.row,c) as PlantBase
		if not is_instance_valid(p) or not p.is_active or p.plant_data==null or p.plant_data.plant_type=="trap": continue
		var cell_x:=grid.grid_to_world(z.row,c).x
		var dx:=z.position.x-cell_x
		if dx>=-12.0 and dx<=dx_best: best={"plant":p,"cell_x":cell_x}; dx_best=dx
	return best
static func nearest(z: ZombieBase, reach: float) -> PlantBase:
	return nearest_contact(z,reach).get("plant") as PlantBase
static func warn(z: ZombieBase, text: String, reach: float) -> void:
	if z.get_parent()==null or z.is_hidden_in_fog(): return
	if ZombieFrostRoller.is_roller(z) and text=="碾压": ZombieFrostRoller.on_roll_warn(z, reach); return
	if ZombieTackleCaptain.is_captain(z) and text=="冲锋": ZombieTackleCaptain.on_charge_warn(z, reach); return
	FeedbackFX.spawn_ring_burst(z.get_parent(),z.position+Vector2(-reach*0.5,20),Color(1.0,0.45,0.12,0.75),reach*0.6,0.8)
static func begin(z: ZombieBase, pose: String, duration: float, reach: float) -> void:
	z.is_eating=false; z.current_target=null
	z.trait_state["early_pose"]=pose; z.trait_state["early_timer"]=duration
	var b:=z.is_boss
	z.trait_state["early_cd"]=(9.0 if b else 11.0) if pose=="charge" else ((10.0 if b else 12.0) if pose=="roll" else ((7.0 if b else 8.5) if pose=="frost" else (1.8 if b else 2.4)))
	warn(z,"霜息" if pose=="frost" else ("冲锋" if pose=="charge" else ("碾压" if pose=="roll" else "重击")),reach)
	if ZombieFrostRoller.is_roller(z): ZombieFrostRoller.sync_damage(z)
	elif ZombieTackleCaptain.is_captain(z): ZombieTackleCaptain.begin_pose(z,duration)
	elif ZombieEarlyBossVisuals.is_early_humanoid(z): ZombieEarlyBossVisuals.begin_pose(z,duration)
	elif z.anim_sprite!=null and z.anim_sprite.sprite_frames!=null and z.anim_sprite.sprite_frames.has_animation("eat"): z.anim_sprite.play("eat")
static func recover(z: ZombieBase, duration: float) -> void:
	z.trait_state["early_pose"]="recover"; z.trait_state["early_timer"]=duration
	z.is_eating=false; z.current_target=null
	if ZombieFrostRoller.is_roller(z): ZombieFrostRoller.sync_damage(z)
	elif ZombieTackleCaptain.is_captain(z): ZombieTackleCaptain.begin_pose(z,duration)
	elif ZombieEarlyBossVisuals.is_early_humanoid(z): ZombieEarlyBossVisuals.begin_pose(z,duration)
static func finish(z: ZombieBase) -> void:
	z.trait_state.erase("early_pose"); z.trait_state.erase("early_timer"); z.trait_state.erase("roller_break"); z.trait_state.erase("captain_visual_duration"); z.trait_state.erase("early_visual_duration"); z.is_eating=false; z.current_target=null
	if z.anim_sprite!=null: z.anim_sprite.play(ZombieTraits.get_walk_anim(z)); z._sync_anim_speed()
static func on_stun(z: ZombieBase) -> void:
	if not is_sample(z): return
	var pose:=str(z.trait_state.get("early_pose",""))
	if pose in ["slam","roll","frost","charge","dash"]:
		if pose in ["charge","dash"]:
			z.trait_state["early_vulnerability_until"]=BattleClock.now_ms()+1500
			z.stun_timer=maxf(z.stun_timer,1.5)
		recover(z,0.3)
static func break_armor(z: ZombieBase) -> void:
	if not is_sample(z): return
	if id(z) in ["frontyard_bucket_breaker","frontyard_tackle_captain"]:
		z.speed_factors.set_factor("early_armor_break",1.20)
	if id(z) in ["frontyard_tackle_captain","frontyard_bucket_breaker","frost_rime_guard"]: z.trait_state["helmet_lost"]=true
	if ZombieFrostRoller.is_roller(z):
		z.speed_factors.set_factor("early_armor_break",0.80); z.trait_state["roller_break"]=true
		ZombieFrostRoller.on_armor_broken(z)
	recover(z,1.2 if id(z)=="frontyard_bucket_breaker" else 0.6)
static func magnetic_interrupt(z: ZombieBase) -> void:
	if not is_metal(z): return
	if str(z.trait_state.get("early_pose","")) in ["slam","charge","dash"]: recover(z,0.8)
static func adjust_incoming(z: ZombieBase, amount: float) -> float:
	var out: float = amount * 1.2 if is_sample(z) and BattleClock.now_ms() < int(z.trait_state.get("early_vulnerability_until", 0)) else amount
	if z != null and z.is_boss and z.zombie_data != null and z.zombie_data.zombie_id in ["baiguling_lord", "red_eye_tyrant"] and out > 0.0 and out < ACT3_SOFT_ARMOR_THRESHOLD:
		out = maxf(out * ACT3_SOFT_ARMOR_MIN_RATIO, out - ACT3_SOFT_ARMOR_REDUCTION)
	return out
static func limit_damage(z: ZombieBase, armor: float, body: float, cap: float) -> Vector2:
	if not has_boss_cap(z) or cap<=0.0: return Vector2(armor,body)
	var max_total:=ZombieAffix.get_effective_max_total_hp(z)
	var total:=minf(max_total*cap,maxf(0.0,armor+body))
	var a:=minf(total,z.current_armor_health)
	return Vector2(a,total-a)
static func capped_hit(z: Node, amount: float, kind: String, cap: float) -> void:
	if not is_instance_valid(z): return
	if z is ZombieBase and has_boss_cap(z): z.set_meta("early_boss_damage_cap",cap)
	z.call("take_damage",amount,kind)
	if is_instance_valid(z) and z.has_meta("early_boss_damage_cap"):z.remove_meta("early_boss_damage_cap")
static func mower(z: ZombieBase) -> void:
	if not has_boss_cap(z): return
	capped_hit(z,999999.0,"normal",MOWER_CAP)
	if is_instance_valid(z) and z.is_active:
		z.position.x=minf(1180.0,z.position.x+350.0)
		z.apply_stun(2.5,"mower")
		z.stun_timer=maxf(z.stun_timer,2.5)
		recover(z,0.3)
static func hit_plant(z: ZombieBase, reach: float, amount: float) -> bool:
	return apply_plant_hit(z,nearest(z,reach),amount)
static func apply_plant_hit(z: ZombieBase, p: PlantBase, amount: float) -> bool:
	if not is_instance_valid(p) or not p.is_active: return false
	z.set_meta("_is_melee_crush", true); p.take_damage(HeavyOrdnanceService.cap_defender_crush_damage(p, amount),z)
	if is_instance_valid(z): z.remove_meta("_is_melee_crush")
	if is_instance_valid(p) and z.get_parent()!=null and not z.is_hidden_in_fog(): FeedbackFX.spawn_ring_burst(z.get_parent(),p.position,Color(1,0.5,0.25,0.7),56.0,0.3)
	return true

# Sweep actual traveled distance, including the final partial frame. Stop at
# the first contact cell; do not extend range, tunnel through or hit twice.
static func dash_step(z: ZombieBase, delta: float, previous_timer: float) -> void:
	var st:=z.trait_state
	var remaining:=maxf(0.0,float(st.get("early_dash_rem",100.0)))
	var step:=minf(220.0*maxf(0.0,minf(delta,previous_timer)),remaining)
	var from_x:=z.position.x
	var end_x:=maxf(40.0,from_x-step)
	var contact:=nearest_contact(z,55.0+maxf(0.0,from_x-end_x)+0.001)
	if not contact.is_empty():
		z.position.x=clampf(float(contact["cell_x"])+55.0,end_x,from_x)
		st["early_dash_rem"]=maxf(0.0,remaining-(from_x-z.position.x))
		var target_p:=contact["plant"] as PlantBase
		if apply_plant_hit(z,target_p,z.zombie_data.attack_damage*z.custom_dmg_mult*(1.6 if z.is_boss else 1.35)):
			if ZombieTackleCaptain.is_captain(z): ZombieTackleCaptain.on_dash_hit(z,target_p)
			recover(z,1.0);return
	if ZombieTackleCaptain.is_captain(z): ZombieTackleCaptain.on_dash_step(z,delta)
	z.position.x=end_x
	st["early_dash_rem"]=maxf(0.0,remaining-step)
	if z.position.x<=40.0 or float(st["early_dash_rem"])<=0.001 or previous_timer-delta<=0.0: recover(z,1.0)
static func tick(z: ZombieBase, delta: float) -> bool:
	if ZombieFrostRoller.is_roller(z): ZombieFrostRoller.tick_trail(z, delta)
	if not is_sample(z): return false
	var st:=z.trait_state
	var typ:=id(z)
	var pose:=str(st.get("early_pose",""))
	st["early_cd"]=maxf(0.0,float(st.get("early_cd",2.0))-delta)
	if pose!="":
		var rem:=float(st.get("early_timer",0.0))-delta
		st["early_timer"]=rem
		if ZombieFrostRoller.is_roller(z): ZombieFrostRoller.tick_pose(z,pose,rem)
		elif ZombieTackleCaptain.is_captain(z): ZombieTackleCaptain.tick_pose(z,rem)
		elif ZombieEarlyBossVisuals.is_early_humanoid(z): ZombieEarlyBossVisuals.tick_pose(z,rem)
		if pose=="dash":
			dash_step(z,delta,rem+delta)
			return true
		if rem>0.0:return true
		match pose:
			"recover": finish(z); return true
			"slam": hit_plant(z,70.0,(200.0 if z.is_boss else 140.0)*z.custom_dmg_mult);recover(z,0.8)
			"charge":
				st["early_pose"]="dash";st["early_timer"]=0.6;st["early_dash_rem"]=100.0
				if ZombieTackleCaptain.is_captain(z): ZombieTackleCaptain.begin_pose(z,0.6)
			"frost":
				if z.current_armor_health>0.0: frost_pulse(z)
				recover(z,0.5)
			"roll":
				var rec:=ZombieFrostRoller.on_roll_impact(z) if ZombieFrostRoller.is_roller(z) else 0.8
				recover(z,rec)
		return true
	if typ=="frontyard_bucket_breaker" and z.current_armor_health>0.0 and nearest(z,65.0)!=null:
		begin(z,"slam",1.0,70.0); return true
	if float(st["early_cd"])>0.0: return false
	if typ=="frontyard_tackle_captain" and nearest(z,155.0)!=null:
		begin(z,"charge",1.3,150.0);return true
	if typ=="frost_rime_guard" and z.current_armor_health>0.0 and z.position.x<1130.0:
		begin(z,"frost",0.7,280.0);return true
	if typ=="frost_ice_roller" and z.current_armor_health>0.0 and nearest(z,85.0)!=null:
		begin(z,"roll",1.2,ZombieFrostRoller.ROLL_REACH);return true
	return false

static func frost_pulse(z: ZombieBase) -> void:
	var grid:=z._get_grid_manager()
	if grid==null: return
	var dur_ms:=3500 if z.is_boss else 2800
	var slow_val:=0.22 if z.is_boss else 0.18
	for n in grid.get_all_plants():
		var p:=n as PlantBase
		if not is_instance_valid(p) or not p.is_active: continue
		var dy:=absi(p.grid_pos.y-z.row)
		var dx:=z.position.x-p.position.x
		if dy<=1 and dx>=-12.0 and dx<=(400.0 if dy==0 else 200.0):
			p.set_meta("early_frost_until",BattleClock.now_ms()+dur_ms)
			p.set_meta("early_frost_slow",slow_val)
			FeedbackFX.spawn_ring_burst(p.get_parent(),p.position,Color(0.55,0.87,1.0,0.75),30.0,0.4)
static func lay_trail(z: ZombieBase) -> void:
	var grid:=z._get_grid_manager()
	if grid==null:return
	var dur_ms:=10000 if z.is_boss else 7000
	var col:=clampi(int(floor((z.position.x-GridManager.GRID_START_X)/GridManager.CELL_SIZE.x)),0,GridManager.COLS-1)
	var lawn_right:=GridManager.GRID_START_X+float(GridManager.COLS)*GridManager.CELL_SIZE.x
	var laid:=false
	var left_c:=col
	for c in [col,maxi(0,col-1)]:
		var cell:=grid.get_cell(z.row,c)
		if cell==null or cell.terrain_type==TerrainRule.TerrainType.WATER: continue
		cell.set_meta("early_ice_until",BattleClock.now_ms()+dur_ms)
		left_c=mini(left_c,c); laid=true
		ZombieFrostRoller.attach_seal_overlay(cell, float(dur_ms)/1000.0)
	if laid and grid.ice_trail_layer!=null:
		var left_x:=GridManager.GRID_START_X+float(left_c)*GridManager.CELL_SIZE.x
		grid.ice_trail_layer.extend_row_heavy_trail(z.row,left_x,lawn_right)

static func iced(cell: Node) -> bool: return cell!=null and BattleClock.now_ms()<int(cell.get_meta("early_ice_until",0))
static func interval_mult(p: Node) -> float:
	if p==null:return 1.0
	var slow:=float(p.get_meta("early_frost_slow",0.22)) if BattleClock.now_ms()<int(p.get_meta("early_frost_until",0)) else 0.0
	if p.is_inside_tree():
		var grid:=p.get_tree().get_first_node_in_group("grid_manager") as GridManager
		var gp: Vector2i=p.get("grid_pos")
		if grid!=null and iced(grid.get_cell(gp.y,gp.x)): slow=maxf(slow,0.15)
	return 1.0/maxf(0.78,1.0-slow)
static func blocks_plant(cell: Node,pd: PlantData) -> bool:
	return iced(cell) and not bool(cell.get("is_occupied")) and pd!=null and pd.cell_slot=="main" and pd.plant_id not in ["cherry_bomb","jalapeno","squash","potato_mine"]

