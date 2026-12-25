extends RefCounted

static func _check(r: Node, value: bool, label: String) -> void: r.call("_ok",value,"EARLY-BOSS "+label)
static func _node(col: int) -> MapNode: return RunData.ensure_map_initialized()[col][0] as MapNode
static func _start(act: int, diff: String) -> void:
	RunData.start_brain_run("ocd",["sunflower","peashooter","wallnut","snow_pea"],"day_frontyard",diff,60542)
	RunData.current_act=act
	RunData.current_map.clear()
	RunData.ensure_map_initialized()
static func run(r: Node) -> void:
	ZombieNaturalPool.set_test_override(0)
	for act in [1,2]:
		for seed in range(601,606):
			var layers:=MapGenerator.generate_run_map("day_frontyard",seed,"normal",act)
			var good:=layers.size()==13
			for col in [4,8]:
				for n: MapNode in layers[col]:
					var boss:=n.spawn_entries.filter(func(e:Dictionary)->bool: return bool(e.get("boss",false)))
					good=good and n.is_early_boss() and not n.is_act_boss() and boss.size()==1 and n.sub_waves==(2 if col==4 else 3)
					good=good and str(n.wave_mod.get("boss_id",""))==EarlyBossCatalog.sample_for(act,col)
					var batch:=WaveBatchSplitter.split_entries(n.spawn_entries,n.sub_waves)
					good=good and batch[-1].any(func(e:Dictionary)->bool: return bool(e.get("boss",false))) and not batch[0].any(func(e:Dictionary)->bool:return bool(e.get("boss",false)))
			var fin:=layers[12][0] as MapNode
			good=good and fin.is_act_boss() and bool(fin.wave_mod.get("absolute_base_stats",false))
			_check(r,good,"A%d seed %d four/eight/twelve topology" % [act,seed])
	for i in range(4):
		var act:=1+i/2
		var col:=4 if i%2==0 else 8
		_start(act,"normal")
		var n:=_node(col)
		RunData.select_pending_node(n)
		var gm:=await r.call("_spawn_game") as GameManager
		if gm==null: _check(r,false,"game setup");return
		gm.zombie_spawner.set_process(false);gm.wave_director.set_process(false)
		var entry: Dictionary=n.spawn_entries.filter(func(e:Dictionary)->bool:return bool(e.get("boss",false)))[0]
		gm.zombie_spawner._spawn_from_entry(entry)
		var z: ZombieBase=null
		for v in gm.get_tree().get_nodes_in_group("zombies"):
			if v is ZombieBase and EarlyBossCombat.is_sample(v): z=v;break
		var expected: Array[float]=[1250.05,1700.0,3517.5,4542.5]
		_check(r,z!=null and absf(z.current_health+z.current_armor_health-expected[i])<0.2,"actual HP %s" % str(entry["id"]))
		if z!=null:
			z.set_process(false)
			var plant:=DebugActions.place_plant_at(gm,Vector2i(5,z.row),"wallnut",1,false)
			if is_instance_valid(plant):
				z.position.x=plant.position.x+55
				plant.current_health=5000.0
				z.trait_state["early_cd"]=0.0
				if i==0:
					EarlyBossCombat.tick(z,0.01)
					_check(r,str(z.trait_state.get("early_pose",""))=="slam","bucket anticipates before heavy hit")
					EarlyBossCombat.tick(z,1.1)
					_check(r,plant.current_health<5000.0,"bucket heavy hit damages actual plant")
				elif i==1:
					EarlyBossCombat.tick(z,0.01)
					_check(r,str(z.trait_state.get("early_pose",""))=="charge","football windup")
					EarlyBossCombat.on_stun(z)
					_check(r,str(z.trait_state.get("early_pose",""))=="recover" and EarlyBossCombat.adjust_incoming(z,100.0)>100.0,"football interrupt vulnerability")
				elif i==2:
					EarlyBossCombat.frost_pulse(z)
					_check(r,EarlyBossCombat.interval_mult(plant)>1.20 and is_equal_approx(ElementStatusHelper.armor_mult(z,"burn"),1.35),"rime frost pulse and fire weakness")
				else:
					EarlyBossCombat.lay_trail(z)
					var ice_cell:=gm.grid_manager.get_cell(z.row,plant.grid_pos.x)
					_check(r,is_equal_approx(ElementStatusHelper.armor_mult(z,"spike"),3.0),"roller spike targets wheel")
					_check(r,EarlyBossCombat.iced(ice_cell) and EarlyBossCombat.interval_mult(plant)>1.1,"roller timed ice debuff")
			var total:=z.current_health+z.current_armor_health
			EarlyBossCombat.capped_hit(z,99999.0,"burn",0.38)
			_check(r,is_equal_approx(z.current_health+z.current_armor_health,total*0.62),"ash 38 percent cap "+str(entry["id"]))
			var before:=z.current_health+z.current_armor_health
			var pos:=z.position.x
			EarlyBossCombat.mower(z)
			_check(r,z.is_active and absf(before-z.current_health-z.current_armor_health-total*0.45)<0.3 and z.position.x<=1180.0,"mower 45 percent, not instant kill")
		await r.call("_free_game",gm)
	await tackle_art(r)
	await roller_art(r)
	await t1_early_art(r)
	# Settlement and persistence: early claim never advances acts, no duplicate on reload.
	_start(1,"hard")
	var n1:=_node(4);RunData.select_pending_node(n1)
	var slots:=RunData.card_slots
	var win:=TowerActConfig.finalize_battle_settlement(RunData,RunData.run_lives,0,false)
	_check(r,not win and RunData.current_act==1 and RunData.get_current_layer()==4 and not RunData.act_boss_pending_advance and not RunData.is_boss_completed(),"T1 stays in act")
	_check(r,RunData.card_slots==mini(slots+1,RunMetaHelper.get_card_slot_cap(RunData)) and BossCurseService.get_owned_curses(RunData).is_empty(),"T1 slot once and no curse")
	RunSaveService.save_run(RunData,"res://scenes/level_select.tscn")
	var resumed:=RunSaveService.load_into_run_data(RunData)
	_check(r,resumed!="" and RunData.get_current_layer()==4 and RunData.get_current_map_node().is_early_boss(),"reload early node and stage")
	var current_slots:=RunData.card_slots
	var tmp: Dictionary={}
	EarlyBossRewards.grant(RunData,RunData.get_current_map_node(),tmp,RunData.run_lives,RunData.run_lives,0)
	_check(r,RunData.card_slots==current_slots and str(tmp.get("early_reward_stage",""))=="done","duplicate grant rejected")
	for clean in [true,false]:
		_start(1,"hard");RunData.select_pending_node(_node(8))
		RunData.wave_start_lives=RunData.run_lives
		RunData.wave_mowers_used=0 if clean else 1
		TowerActConfig.finalize_battle_settlement(RunData,RunData.run_lives,0,false)
		_check(r,not RunData.act_boss_pending_advance and RunData.get_current_layer()==8,"T2 stays act clean="+str(clean))
		_check(r,("curse_tax_collector" in RunData.owned_items)==(not clean),"T2 curse clean="+str(clean))
		_check(r,EarlyBossRewards.move_to_item(RunData) and not EarlyBossRewards.move_to_item(RunData),"T2 advances reward step once")
	_start(2,"normal")
	RunMetaHelper.set_ascension(RunData,5)
	RunData.select_pending_node(_node(8));RunData.wave_start_lives=RunData.run_lives;RunData.wave_mowers_used=1
	TowerActConfig.finalize_battle_settlement(RunData,RunData.run_lives,0,false)
	_check(r,"curse_frost_shackle" in RunData.owned_items and not RunData.act_boss_pending_advance,"A5 normal receives curse only on non-clean T2")
	_start(1,"normal")
	RunData.select_pending_node(_node(12))
	TowerActConfig.finalize_battle_settlement(RunData,RunData.run_lives,0,false)
	_check(r,RunData.act_boss_pending_advance and RunData.is_boss_completed(),"T3 act advance unchanged")
	RunData.reset_run()
	ZombieNaturalPool.set_test_override(1)



# Actual roller state changes: damage, timer, armor break and no fresh ice.
static func roller_art(r: Node) -> void:
	_start(2,"normal")
	var n:=_node(8);RunData.select_pending_node(n)
	var gm:=await r.call("_spawn_game") as GameManager
	if gm==null: _check(r,false,"roller art game setup");return
	gm.zombie_spawner.set_process(false);gm.wave_director.set_process(false)
	var entry:Dictionary=n.spawn_entries.filter(func(e:Dictionary)->bool:return bool(e.get("boss",false)))[0]
	gm.zombie_spawner._spawn_from_entry(entry)
	var z:ZombieBase=null
	for v in gm.get_tree().get_nodes_in_group("zombies"):
		if v is ZombieBase and ZombieFrostRoller.is_roller(v): z=v;break
	if z==null: _check(r,false,"roller art spawn");await r.call("_free_game",gm);return
	z.set_process(false)
	var sf:=z.anim_sprite.sprite_frames
	_check(r,ZombieMarshalVisuals.asset_id(z)=="frost_ice_roller" and sf.has_animation("wheel_break") and sf.get_frame_count("roll")==12 and sf.get_frame_count("die")==12,"roller independent loaded atlas")
	var classic:=ZombieVisualAssets.get_zombie_frames("zomboni")
	_check(r,not classic.has_animation("wheel_break"),"classic ice vehicle art unchanged")
	var p:=DebugActions.place_plant_at(gm,Vector2i(5,z.row),"wallnut",1,false)
	if not is_instance_valid(p): _check(r,false,"roller test plant");await r.call("_free_game",gm);return
	p.current_health=5000.0;z.position.x=p.position.x+55;z.trait_state["early_cd"]=0.0
	EarlyBossCombat.tick(z,0.01)
	_check(r,z.anim_sprite.animation=="roll","roller uses windup")
	_check(r,gm.grid_manager.ice_trail_layer!=null and not gm.grid_manager.ice_trail_layer.get_row_segments(z.row).is_empty() and gm.grid_manager.ice_trail_layer.row_heavy_left_x[z.row]>=0.0,"roller lays continuous heavy grooved ice trail while intact")
	_check(r,is_zero_approx(ZombieTraits.adjust_slow_amount(z,0.5)),"intact heavy roller resists slow")
	z.take_damage(100.0,"normal")
	_check(r,z.anim_sprite.animation=="roll","ordinary hit does not interrupt roll")
	EarlyBossCombat.tick(z,1.21)
	var cell:=gm.grid_manager.get_cell(z.row,p.grid_pos.x)
	_check(r,p.current_health<5000.0 and EarlyBossCombat.iced(cell) and cell.get_node_or_null("EarlyIceTrail")!=null,"real roll impact damages plant and lays sealed frost overlay")
	var deadline:=int(cell.get_meta("early_ice_until",0))
	var trail_left:=gm.grid_manager.ice_trail_layer.row_trail_left_x[z.row]
	EarlyBossCombat.tick(z,0.85)
	z.take_damage(z.current_armor_health+1.0,"normal")
	_check(r,z.current_armor_health<=0.0 and z.anim_sprite.animation=="wheel_break" and z.speed_factors.get_product()<1.0 and EarlyBossCombat.adjust_incoming(z,100.0)>100.0 and ZombieTraits.adjust_slow_amount(z,0.5)>0.0,"normal damage breaks wheel, slows, opens vulnerability, removes slow immunity")
	EarlyBossCombat.tick(z,0.65)
	_check(r,z.anim_sprite.animation=="damaged2","broken support wheel animation")
	var p2:=DebugActions.place_plant_at(gm,Vector2i(2,z.row),"wallnut",1,false)
	_check(r,is_instance_valid(p2),"second plant setup")
	if is_instance_valid(p2):
		p2.current_health=5000.0;z.position.x=p2.position.x+55;z.trait_state["early_cd"]=0.0
		var c2:=gm.grid_manager.get_cell(z.row,p2.grid_pos.x)
		_check(r,not EarlyBossCombat.tick(z,1.3) and p2.current_health==5000.0 and not EarlyBossCombat.iced(c2) and int(cell.get_meta("early_ice_until",0))==deadline and is_equal_approx(gm.grid_manager.ice_trail_layer.row_trail_left_x[z.row],trail_left),"broken wheel cannot crush or lay new ice; old trail kept")
	_check(r,ZombieFrostRoller.action(z)=="damaged2" and ZombieTraits.get_eat_anim(z)=="eat_broken","no intact pose after break")
	var parent:=z.get_parent()
	z.take_damage(z.current_health+1.0,"normal")
	var corpse:=parent.get_node_or_null("FrostRollerDeath") as AnimatedSprite2D
	_check(r,not z.is_active and corpse!=null and corpse.animation=="die","roller fatal hit uses broken vehicle death")
	gm.grid_manager.ice_trail_layer.clear_all_trails()
	var dbg_r:=DebugActions.spawn_zombie_at(gm,gm.grid_manager.grid_to_world(1,6),1,"frost_ice_roller",1,"",false)
	var rz:ZombieBase=dbg_r[0] if not dbg_r.is_empty() else null
	if rz!=null:
		rz.set_process(false)
		EarlyBossCombat.tick(rz,0.01)
		_check(r,rz.is_boss and EarlyBossCombat.is_sample(rz) and gm.grid_manager.ice_trail_layer.row_heavy_left_x[1]>=0.0,"console roller auto-enables boss state and lays ice trail")
		rz.is_boss=false;gm.grid_manager.ice_trail_layer.clear_row_trail(1)
		EarlyBossCombat.tick(rz,0.01)
		_check(r,gm.grid_manager.ice_trail_layer.row_heavy_left_x[1]>=0.0,"non-boss roller still lays ice trail")
	else:
		_check(r,false,"console roller spawn")
	await r.call("_free_game",gm)

# Independent captain rig stays synchronized with the actual combat state.
static func tackle_art(r:Node) -> void:
	_start(1,"normal")
	var n:=_node(8);RunData.select_pending_node(n)
	var gm:=await r.call("_spawn_game") as GameManager
	if gm==null: _check(r,false,"captain art game setup");return
	gm.zombie_spawner.set_process(false);gm.wave_director.set_process(false)
	var entry:Dictionary=n.spawn_entries.filter(func(e:Dictionary)->bool:return bool(e.get("boss",false)))[0]
	gm.zombie_spawner._spawn_from_entry(entry)
	var z:ZombieBase=null
	for v in gm.get_tree().get_nodes_in_group("zombies"):
		if v is ZombieBase and ZombieTackleCaptain.is_captain(v): z=v;break
	if z==null: _check(r,false,"captain art spawn");await r.call("_free_game",gm);return
	z.set_process(false)
	var sf:=z.anim_sprite.sprite_frames
	var full:=true
	for action in ["walk","eat","charge","dash","recover"]:
		for variant in ["","_dmg1","_dmg2","_alt","_armless","_dmg1_armless","_dmg2_armless","_alt_armless"]:
			full=full and sf.has_animation(action+variant)
	_check(r,ZombieMarshalVisuals.asset_id(z)=="frontyard_tackle_captain" and full and sf.get_frame_count("die")==12,"captain independent all arm and helmet states")
	_check(r,not ZombieVisualAssets.get_zombie_frames("football").has_animation("charge_alt_armless"),"classic football art unchanged")
	_check(r,BossVisualFX.suppress_head_overlay(z),"captain generic crown and head orbits disabled")
	var crest:=z.get_node_or_null("BossCrest") as Control
	var hp_label:=z.get_node_or_null("BossHpLabel") as Label
	var top:=z.anim_sprite.position.y-z.anim_sprite.scale.y*120.0
	_check(r,z.health_bar.position==UnitLevelPlate.BOSS_BAR_POS+Vector2(0,-43) and z.health_bar.position.y+z.health_bar.size.y<top and crest!=null and crest.position.y+crest.size.y<top and hp_label!=null and hp_label.position.y+hp_label.size.y<top,"captain all plate widgets above entire helmet cell")
	var p:=DebugActions.place_plant_at(gm,Vector2i(5,z.row),"wallnut",1,false)
	if not is_instance_valid(p): _check(r,false,"captain test plant");await r.call("_free_game",gm);return
	# Exact 155px boundary, plus coarse frame to catch skipped collision.
	var cell_x:=gm.grid_manager.grid_to_world(z.row,p.grid_pos.x).x
	for dt:float in [1.0/60.0,1.0/30.0,0.6]:
		p.current_health=5000.0;z.position.x=cell_x+155.0;z.trait_state["early_cd"]=0.0
		EarlyBossCombat.tick(z,0.01);EarlyBossCombat.tick(z,1.31)
		for i in range(50):
			if str(z.trait_state.get("early_pose",""))!="dash":break
			EarlyBossCombat.tick(z,dt)
		var after:=p.current_health
		_check(r,after<5000.0 and is_equal_approx(z.position.x,cell_x+55.0) and str(z.trait_state.get("early_pose",""))=="recover","captain edge collision at dt="+str(dt))
		EarlyBossCombat.tick(z,0.5)
		_check(r,p.current_health==after,"captain dash hits once at dt="+str(dt))
		EarlyBossCombat.tick(z,0.6)
	# Coarse step would have jumped over plant from 80px to -20px.
	p.current_health=5000.0;z.position.x=cell_x+80.0
	z.trait_state["early_pose"]="dash";z.trait_state["early_timer"]=0.6;z.trait_state["early_dash_rem"]=100.0
	EarlyBossCombat.tick(z,0.6)
	_check(r,p.current_health<5000.0 and is_equal_approx(z.position.x,cell_x+55.0),"captain swept hit stops at plant, no tunneling")
	EarlyBossCombat.tick(z,1.01)
	p.current_health=5000.0;z.position.x=cell_x+156.0;z.trait_state["early_cd"]=0.0
	_check(r,not EarlyBossCombat.tick(z,0.01),"captain unchanged windup range")
	z.trait_state["early_pose"]="dash";z.trait_state["early_timer"]=0.6;z.trait_state["early_dash_rem"]=100.0
	EarlyBossCombat.tick(z,0.6)
	_check(r,p.current_health==5000.0 and is_equal_approx(z.position.x,cell_x+56.0),"captain dash does not extend hit or movement range")
	EarlyBossCombat.tick(z,1.01)
	p.current_health=5000;z.position.x=p.position.x+120;z.trait_state["early_cd"]=0.0
	EarlyBossCombat.tick(z,0.01)
	_check(r,z.anim_sprite.animation=="charge","captain proper charge windup")
	z.take_damage(300.0,"normal")
	_check(r,z.anim_sprite.animation=="charge_dmg1" and z.current_armor_health>0,"hit changes armor pose without cancelling windup")
	EarlyBossCombat.tick(z,1.31)
	_check(r,z.anim_sprite.animation=="dash_dmg1","charge leads to matching dash art")
	var from_x:=z.position.x
	EarlyBossCombat.tick(z,0.3);EarlyBossCombat.tick(z,0.05)
	_check(r,z.position.x<from_x and p.current_health<5000 and z.anim_sprite.animation=="recover_dmg1","dash actually moves and damages plant")
	EarlyBossCombat.tick(z,1.01)
	z.trait_state["early_cd"]=0.0
	EarlyBossCombat.tick(z,0.01)
	var armor:=z.current_armor_health
	z.strip_metal_armor(300.0,true);EarlyBossCombat.magnetic_interrupt(z)
	_check(r,absf(z.current_armor_health-(armor-300.0))<0.1 and z.anim_sprite.animation=="recover_dmg2","magnet removes 300, interrupts, no restored armor")
	EarlyBossCombat.tick(z,0.81)
	z.take_damage(z.current_armor_health+1.0,"normal")
	_check(r,z.current_armor_health==0.0 and z.anim_sprite.animation=="recover_alt","helmet break recovery never restores helmet")
	EarlyBossCombat.tick(z,0.65)
	z.take_damage(z.current_health*0.55,"normal")
	_check(r,z.is_active and z.arm_dropped and z.anim_sprite.animation=="walk_alt_armless","half health drops arm and keeps bare head")
	z.trait_state["early_cd"]=0.0
	EarlyBossCombat.tick(z,0.01)
	_check(r,z.anim_sprite.animation=="charge_alt_armless","second charge retains bare head and lost arm")
	EarlyBossCombat.on_stun(z)
	_check(r,z.anim_sprite.animation=="recover_alt_armless" and EarlyBossCombat.adjust_incoming(z,100.0)>100.0,"hard control cancels and exposes vulnerability")
	EarlyBossCombat.tick(z,0.35)
	z.is_eating=true;ZombieTackleCaptain.sync_damage(z)
	_check(r,z.anim_sprite.animation=="eat_alt_armless","contact pose retains damage state")
	var parent:=z.get_parent()
	z.take_damage(z.current_health+1.0,"normal")
	var corpse:=parent.get_node_or_null("TackleCaptainDeath") as AnimatedSprite2D
	_check(r,not z.is_active and corpse!=null and corpse.animation=="die","fatal hit uses captain forward death action")
	var brushed:=DebugActions.spawn_zombie_at(gm,Vector2(900,gm.grid_manager.grid_to_world(2,7).y),2,"frontyard_tackle_captain",1,"",false)
	_check(r,brushed.size()==1 and brushed[0].is_boss and EarlyBossCombat.is_sample(brushed[0]) and ZombieTackleCaptain.is_captain(brushed[0]),"debug brush spawns early boss captain as boss with charge skill")
	await r.call("_free_game",gm)

static func t1_early_art(r: Node) -> void:
	for cfg in [[1, "frontyard_bucket_breaker", "slam", "bucket", "BucketBreakerDeath"], [2, "frost_rime_guard", "frost", "frost_bucket", "RimeGuardDeath"]]:
		var act := int(cfg[0]); var zid := str(cfg[1]); var skill := str(cfg[2]); var classic_id := str(cfg[3]); var death_name := str(cfg[4])
		_start(act, "normal")
		var n := _node(4); RunData.select_pending_node(n)
		var gm := await r.call("_spawn_game") as GameManager
		if gm == null: _check(r, false, zid + " art game setup"); return
		gm.zombie_spawner.set_process(false); gm.wave_director.set_process(false)
		var entry: Dictionary = n.spawn_entries.filter(func(e: Dictionary) -> bool: return bool(e.get("boss", false)))[0]
		gm.zombie_spawner._spawn_from_entry(entry)
		var z: ZombieBase = null
		for v in gm.get_tree().get_nodes_in_group("zombies"):
			if v is ZombieBase and v.zombie_data != null and v.zombie_data.zombie_id == zid: z = v; break
		if z == null: _check(r, false, zid + " spawn"); await r.call("_free_game", gm); return
		z.set_process(false)
		var sf := z.anim_sprite.sprite_frames
		var full := sf != null and sf.get_frame_count("die") == 12
		for act_n in ["walk", "eat", skill, "recover"]:
			for v in ["", "_dmg1", "_dmg2", "_alt", "_armless", "_dmg1_armless", "_dmg2_armless", "_alt_armless"]:
				full = full and sf.has_animation(act_n + v)
		var top := z.anim_sprite.position.y - z.anim_sprite.scale.y * 100.0
		_check(r, ZombieMarshalVisuals.asset_id(z) == zid and full, zid + " independent atlas all variants + 12f die")
		_check(r, not ZombieVisualAssets.get_zombie_frames(classic_id).has_animation(skill + "_alt_armless"), classic_id + " classic unchanged")
		_check(r, BossVisualFX.suppress_head_overlay(z) and z.health_bar.position.y + z.health_bar.size.y < top, zid + " plate above head & no crown")
		z.take_damage(z.current_armor_health + 1.0, "normal")
		_check(r, z.current_armor_health <= 0.0 and z.anim_sprite.animation == "recover_alt", zid + " break switches to recover_alt")
		EarlyBossCombat.tick(z, 2.0)
		z.take_damage(z.current_health * 0.55, "normal")
		_check(r, z.is_active and z.arm_dropped and z.anim_sprite.animation == "walk_alt_armless", zid + " half HP drops arm cleanly")
		var parent := z.get_parent()
		z.take_damage(z.current_health + 1.0, "normal")
		var corpse := parent.get_node_or_null(death_name) as AnimatedSprite2D
		_check(r, not z.is_active and corpse != null and corpse.animation == "die", zid + " custom forward die")
		await r.call("_free_game", gm)
