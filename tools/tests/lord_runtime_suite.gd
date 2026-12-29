extends RefCounted
const ID:="baiguling_lord"

static func _wall(gm:GameManager,row:int,col:int)->PlantBase:
	var p:=(load("res://scenes/plants/wallnut.tscn") as PackedScene).instantiate() as PlantBase
	p.setup(DataRegistry.get_plant("wallnut"),1,0,0)
	assert(gm.grid_manager.place_plant(p,row,col))
	gm.add_child(p);p.set_process(false)
	p.current_health=10000.0
	return p

static func _corpse(gm:GameManager,df:SpriteFrames)->int:
	var count:=0
	for n in gm.get_children():
		if n is AnimatedSprite2D and n.sprite_frames==df and n.animation=="die":count+=1
	return count

static func _broken_pieces(gm:GameManager)->int:
	var count:=0
	for n in gm.get_children():
		if n is Sprite2D and n.texture!=null and "baiguling_lord_" in n.texture.resource_path and "_broken.png" in n.texture.resource_path:count+=1
	return count

static func run(r:Node)->void:
	var data:=DataRegistry.get_zombie(ID)
	var cfg:=load("res://resources/boss/a3_baiguling_lord.tres") as BossSkillConfig
	r.call("_ok",data!=null and ZombieSpawnRanks.classify(data)==ZombieSpawnRanks.Rank.T3 and ZombieSpawnRanks.classify(data,true)==ZombieSpawnRanks.Rank.T4 and not (ID in SquadPoolExtended.BOSS_ONLY_IDS) and ID in ZombieNaturalPool.AUTHORED_BOSS_IDS and cfg.skill_rotation==["bone_sweep","bone_dash_slash"] and cfg.summon_zombie_ids.is_empty(),"LORD-A: regular T3 elite & authored T4 boss, no summons")
	var sf:=ZombieVisualAssets.get_zombie_frames(ID)
	var count:=0
	for n in sf.get_animation_names():count+=sf.get_frame_count(n)
	var frame8:=sf.get_frame_texture("walk",8) as AtlasTexture if sf.get_frame_count("walk")>=9 else null
	r.call("_ok",count==252 and sf.get_animation_names().size()==23 and frame8!=null and frame8.region.position==Vector2(0,250),"LORD-B: exact approved 252 frames/23 actions, new multi-row atlas addressing")
	var df:=ZombieVisualAssets.get_death_frames(ID)
	r.call("_ok",df.get_animation_names().size()==1 and df.has_animation("die") and df.get_frame_count("die")==12,"LORD-C: unique armless unarmored death without helmet/head overlays")
	ZombieNaturalPool.set_test_override(0)
	RunData.start_brain_run("ocd",["wallnut"],"day_frontyard","normal",7815)
	var gm:=await r.call("_spawn_game") as GameManager
	if gm==null:
		r.call("_ok",false,"LORD-D: battle setup");ZombieNaturalPool.set_test_override(1);return
	gm.zombie_spawner.set_process(false)
	var p:=_wall(gm,2,5)
	var top:=_wall(gm,1,5)
	var bottom:=_wall(gm,3,5)
	var back:=_wall(gm,2,4)
	CheatPanel.execute_command("boss baiguling_lord 3")
	var z:ZombieBase
	for n in gm.get_tree().get_nodes_in_group("zombies"):
		if n is ZombieBase and ZombieBoneLord.is_lord(n):z=n;break
	r.call("_ok",z!=null and z.is_boss and ZombieNaturalPool.allows(ID),"LORD-D: F8 boss works and allowed in default pool")
	if z==null:
		await r.call("_free_game",gm);RunData.reset_run();ZombieNaturalPool.set_test_override(1);return
	z.set_process(false);z.position=p.position+Vector2(55,0);z.speed=0
	var ctrl:=z.get_node_or_null("BossFsmController") as BossFsmController
	r.call("_ok",ctrl!=null and ctrl.config.profile_id=="baiguling_lord","LORD-E: actual boss profile and standard HUD/FSM")
	if ctrl==null:
		await r.call("_free_game",gm);RunData.reset_run();ZombieNaturalPool.set_test_override(1);return
	ctrl.set_process(false);ctrl._process(.56);ctrl._process(30)
	r.call("_ok",ctrl.get_skills_cast_count()==0 and ctrl.get_state_id()=="advance","LORD-F: timed generic special cannot cast for lord")
	var hp:=p.current_health
	z._process(.01);z._process(.46)
	r.call("_ok",p.current_health==hp and z.anim_sprite.animation=="eat" and int(z.trait_state.get("lord_stance",0))==0,"LORD-G: basic attack windup, no premature stance or damage")
	z._process(.03)
	r.call("_ok",p.current_health<hp and z.anim_sprite.frame==5 and int(z.trait_state["lord_stance"])==1,"LORD-H: only F5 actual sword impact earns one stance")
	z._process(.6)
	for i in range(2):
		z._process(.01);z._process(.49);z._process(.6)
	r.call("_ok",int(z.trait_state["lord_stance"])==3 and ctrl.get_skills_cast_count()==0,"LORD-I: exactly three genuine hits build stance, not generic timer")
	var h0:=p.current_health;var h1:=top.current_health;var h2:=bottom.current_health;var h3:=back.current_health
	z._process(.01)
	r.call("_ok",z.anim_sprite.animation=="bone_sweep" and z.trait_state["lord_cells"].size()==3 and int(z.trait_state["lord_stance"])==0,"LORD-J: crowded same column telegraphs exactly three cells and spends stance")
	z._process(1.49)
	r.call("_ok",p.current_health==h0 and top.current_health==h1 and bottom.current_health==h2,"LORD-K: sweep telegraph is non-damaging")
	z._process(.02)
	r.call("_ok",z.anim_sprite.frame==6 and is_equal_approx(h0-p.current_health,200*z.custom_dmg_mult) and is_equal_approx(h1-top.current_health,140*z.custom_dmg_mult) and is_equal_approx(h2-bottom.current_health,140*z.custom_dmg_mult) and back.current_health==h3 and ctrl.get_skills_cast_count()==1,"LORD-L: F6 actual three marked tiles; no same-row rear plant or double cast")
	z._process(.9)
	z.trait_state["lord_stance"]=3;z._process(.01)
	var before:=p.current_health
	z.take_damage(ZombieBoneLord.interrupt_threshold(z)+1.0)
	r.call("_ok",z.anim_sprite.animation=="stance_break" and int(z.trait_state["lord_stance"])==0 and not z.trait_state.has("lord_cells"),"LORD-M: actual burst interrupts cast, clears warning/stance")
	z._process(1.0)
	r.call("_ok",z.anim_sprite.animation=="stance_break" and p.current_health==before,"LORD-N: two-second vulnerable stagger cannot cause old sweep")
	z._process(1.1)
	z.trait_state["lord_stance"]=3;z._process(.01)
	z.take_damage(z.current_armor_health+z.current_health*.55)
	r.call("_ok",z.armor_broken and z.arm_dropped and z.anim_sprite.animation=="armor_break_armless" and int(z.trait_state["lord_stance"])==0,"LORD-O: actual breaking armor+half HP cancels sweep and keeps left-arm state")
	z._process(2.1)
	z.position=p.position+Vector2(165,0)
	z.trait_state["lord_stance"]=3;z._process(.01)
	var x:=z.position.x;h0=p.current_health;h1=top.current_health;h2=bottom.current_health
	r.call("_ok",z.anim_sprite.animation=="bone_dash_slash_alt_armless" and z.trait_state["lord_cells"].size()==1,"LORD-P: armor broken cannot sweep, warns single tile dash accurately")
	z._process(1.49)
	r.call("_ok",z.position.x==x and p.current_health==h0,"LORD-Q: dash neither moves nor deals damage during windup")
	z._process(.02)
	r.call("_ok",z.anim_sprite.frame==5 and z.position.x<x and x-z.position.x<=GridManager.CELL_SIZE.x+.1 and z.position.x>=p.position.x+49 and is_equal_approx(h0-p.current_health,260*z.custom_dmg_mult) and top.current_health==h1 and bottom.current_health==h2,"LORD-R: F5 limited step never crosses plant, damage only selected lane")
	z._process(.9)
	z.position=p.position+Vector2(165,0);z.trait_state["lord_stance"]=3;z._process(.01)
	BossCrackTileService.clear_all(gm.grid_manager)
	var blocker:=_wall(gm,2,6)
	x=z.position.x;h0=p.current_health;var hb:=blocker.current_health
	z._process(1.52)
	r.call("_ok",z.position.x==x and p.current_health==h0 and blocker.current_health==hb,"LORD-S: new closer blocker cancels locked dash, no tunneling or retarget")
	var corpses:=_corpse(gm,df);var pieces:=_broken_pieces(gm)
	z.take_damage(999999.0)
	r.call("_ok",not z.is_active and _corpse(gm,df)==corpses+1 and _broken_pieces(gm)==pieces,"LORD-T: previously broken armor dies with one bare corpse and no additional armor")
	var intact:=(load("res://scenes/zombies/baiguling_lord.tscn") as PackedScene).instantiate() as ZombieBase
	intact.setup(data);intact.row=4;intact.position=gm.grid_manager.grid_to_world(4,7);gm.add_child(intact);intact.set_process(false)
	corpses=_corpse(gm,df);pieces=_broken_pieces(gm);intact.die()
	r.call("_ok",intact.arm_dropped and _corpse(gm,df)==corpses+1 and _broken_pieces(gm)==pieces+3,"LORD-U: direct full-armor death drops exactly three pieces, then single bare corpse")
	await r.call("_free_game",gm)
	RunData.reset_run();ZombieNaturalPool.set_test_override(1)
