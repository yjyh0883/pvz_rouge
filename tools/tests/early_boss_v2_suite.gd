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
	await roller_art(r)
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
	z.take_damage(100.0,"normal")
	_check(r,z.anim_sprite.animation=="roll","ordinary hit does not interrupt roll")
	EarlyBossCombat.tick(z,1.21)
	var cell:=gm.grid_manager.get_cell(z.row,p.grid_pos.x)
	_check(r,p.current_health<5000.0 and EarlyBossCombat.iced(cell),"real roll impact damages plant and lays ice")
	var deadline:=int(cell.get_meta("early_ice_until",0))
	EarlyBossCombat.tick(z,0.85)
	z.take_damage(z.current_armor_health+1.0,"normal")
	_check(r,z.current_armor_health<=0.0 and z.anim_sprite.animation=="wheel_break" and z.speed_factors.get_product()<1.0,"normal damage breaks wheel and slows")
	EarlyBossCombat.tick(z,0.65)
	_check(r,z.anim_sprite.animation=="damaged2","broken support wheel animation")
	var p2:=DebugActions.place_plant_at(gm,Vector2i(2,z.row),"wallnut",1,false)
	_check(r,is_instance_valid(p2),"second plant setup")
	if is_instance_valid(p2):
		p2.current_health=5000.0;z.position.x=p2.position.x+55;z.trait_state["early_cd"]=0.0
		var c2:=gm.grid_manager.get_cell(z.row,p2.grid_pos.x)
		_check(r,not EarlyBossCombat.tick(z,1.3) and p2.current_health==5000.0 and not EarlyBossCombat.iced(c2) and int(cell.get_meta("early_ice_until",0))==deadline,"broken wheel cannot crush or lay new ice; old trail kept")
	_check(r,ZombieFrostRoller.action(z)=="damaged2" and ZombieTraits.get_eat_anim(z)=="eat_broken","no intact pose after break")
	var parent:=z.get_parent()
	z.take_damage(z.current_health+1.0,"normal")
	var corpse:=parent.get_node_or_null("FrostRollerDeath") as AnimatedSprite2D
	_check(r,not z.is_active and corpse!=null and corpse.animation=="die","roller fatal hit uses broken vehicle death")
	await r.call("_free_game",gm)
