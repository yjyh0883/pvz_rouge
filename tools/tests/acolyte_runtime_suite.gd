extends RefCounted
const ID := "baiguling_acolyte"

static func _plant(gm: GameManager,id: String,row:int,col:int) -> PlantBase:
	var p:=(load("res://scenes/plants/%s.tscn" % id) as PackedScene).instantiate() as PlantBase
	p.setup(DataRegistry.get_plant(id),1,0,0)
	assert(gm.grid_manager.place_plant(p,row,col))
	gm.add_child(p);p.set_process(false)
	return p

static func _spawn(gm: GameManager,row:int) -> ZombieBase:
	var z:=(load("res://scenes/zombies/%s.tscn"%ID) as PackedScene).instantiate() as ZombieBase
	z.setup(DataRegistry.get_zombie(ID));z.row=row
	z.position=gm.grid_manager.grid_to_world(row,7)
	gm.add_child(z);z.set_process(false)
	return z

static func _crown_debris(gm:GameManager)->int:
	var count:=0
	var part:=ZombieDamageVisuals.get_broken_armor_texture(ID)
	for n in gm.get_children():
		for prop in n.get_property_list():
			if prop.name=="tex" and n.get("tex")==part:
				count+=1;break
	return count

static func _corpses(gm:GameManager,df:SpriteFrames)->int:
	var count:=0
	for n in gm.get_children():
		if n is AnimatedSprite2D and n.sprite_frames==df and n.animation=="die": count+=1
	return count

static func _start(z:ZombieBase, delta:float=.01)->void:
	z.trait_state["bone_flame_cd"]=0.0
	z._process(delta)

static func run(r:Node)->void:
	var data:=DataRegistry.get_zombie(ID)
	r.call("_ok",data!=null and data.trait_id=="bone_flame_chain" and data.armor_health==360.0 and ZombieSpawnRanks.classify(data)==ZombieSpawnRanks.Rank.T2,"ACOLYTE-A: data and T2 reinforced rank")
	var sf:=ZombieVisualAssets.get_zombie_frames(ID)
	var total_frames:=0
	for n in sf.get_animation_names():total_frames+=sf.get_frame_count(n)
	var valid:=total_frames==252 and sf.get_animation_names().size()==23
	for root in ["walk","eat","bone_flame"]:
		for suffix in ["","_dmg1","_dmg2","_alt"]:
			if root=="bone_flame" and suffix=="_alt":continue
			for arm in ["","_armless"]:
				valid=valid and sf.has_animation(root+suffix+arm)
	r.call("_ok",valid,"ACOLYTE-B: all crown / armless locomotion and cast groups")
	var df:=ZombieVisualAssets.get_death_frames(ID)
	r.call("_ok",df.has_animation("die") and df.get_frame_count("die")==12 and df.get_animation_names().size()==1 and not sf.has_animation("die_helmet") and not sf.has_animation("die_dmg1") and not sf.has_animation("die_dmg2"),"ACOLYTE-C: only one bare-head 12-frame death, no crowned or duplicate heads")
	ZombieNaturalPool.set_test_override(0)
	RunData.start_brain_run("ocd",["wallnut","sunflower"],"day_frontyard","normal",3812)
	var gm:=await r.call("_spawn_game") as GameManager
	if gm==null:
		r.call("_ok",false,"ACOLYTE-D: battle setup");ZombieNaturalPool.set_test_override(1);return
	gm.zombie_spawner.set_process(false)
	var p1:=_plant(gm,"wallnut",2,5)
	var p2:=_plant(gm,"wallnut",2,4)
	var p3:=_plant(gm,"wallnut",2,3)
	var p4:=_plant(gm,"wallnut",2,2)
	var different:=_plant(gm,"sunflower",1,5)
	CheatPanel.execute_command("spawn baiguling_acolyte 3 1")
	var z:ZombieBase
	for n in gm.get_tree().get_nodes_in_group("zombies"):
		if n is ZombieBase and ZombieBoneAcolyte.is_acolyte(n):z=n;break
	r.call("_ok",z!=null and ZombieNaturalPool.allows(ID),"ACOLYTE-D: F8 spawn and allowed in default pool")
	if z==null:
		await r.call("_free_game",gm);RunData.reset_run();ZombieNaturalPool.set_test_override(1);return
	z.set_process(false);z.position=p1.position+Vector2(220,0);z.speed=0
	var path:=ZombieBoneAcolyte.choose_chain(z)
	r.call("_ok",path.size()==3 and path[0].plant==p1 and path[1].plant==p2 and path[2].plant==p3,"ACOLYTE-E: exact contiguous exposed same-species cap three")
	var h1:=p1.current_health;var h2:=p2.current_health;var h3:=p3.current_health;var h4:=p4.current_health;var hd:=different.current_health
	_start(z)
	r.call("_ok",z.anim_sprite.animation=="bone_flame" and z.anim_sprite.frame==0 and p1.current_health==h1,"ACOLYTE-F: real windup frame zero; no early damage")
	z._process(.79)
	r.call("_ok",p1.current_health==h1 and z.anim_sprite.frame==3,"ACOLYTE-G: windup remains non-damaging")
	z._process(.02)
	r.call("_ok",is_equal_approx(h1-p1.current_health,70.0*z.custom_dmg_mult) and is_equal_approx(h2-p2.current_health,55.0*z.custom_dmg_mult) and is_equal_approx(h3-p3.current_health,40.0*z.custom_dmg_mult) and p4.current_health==h4 and different.current_health==hd,"ACOLYTE-H: exact 70/55/40 damage once, no fourth or other species")
	r.call("_ok",z.anim_sprite.frame==4,"ACOLYTE-H2: actual release synchronized to frame four")
	h1=p1.current_health
	z._process(.3);z._process(.5)
	r.call("_ok",p1.current_health==h1 and not z.trait_state.has("bone_flame_path"),"ACOLYTE-I: recovery no repeats and resume walk")
	_start(z)
	z.take_damage(150.0)
	r.call("_ok",z.anim_sprite.animation=="bone_flame_dmg1" and z.anim_sprite.frame==0,"ACOLYTE-J: light crown damage preserves active cast frame")
	z.apply_stun(.8,"butter");z._process(.1)
	r.call("_ok",not z.trait_state.has("bone_flame_path") and p1.current_health==h1,"ACOLYTE-K: actual stun interrupts without damage")
	z.is_stunned=false;z.stun_timer=0.0;z._sync_anim_speed()
	_start(z)
	p1.die()
	z._process(.82)
	r.call("_ok",p2.current_health==h2-55.0*z.custom_dmg_mult,"ACOLYTE-L: removed locked start never retargets next plant")
	z._process(.7)
	z.position=p2.position+Vector2(220,0)
	_start(z)
	z.take_damage(z.current_armor_health+z.current_health*.55)
	r.call("_ok",z.armor_broken and z.arm_dropped and not z.trait_state.has("bone_flame_path") and z.anim_sprite.animation=="walk_alt_armless","ACOLYTE-M: crown breaks cast instantly, armless bare visual")
	h2=p2.current_health
	z._process(.9)
	r.call("_ok",p2.current_health==h2 and ZombieBoneAcolyte.choose_chain(z).is_empty(),"ACOLYTE-N: no spells after crown removal")
	z.position=p2.position+Vector2(24,0);z._process(.01);z._process(.7)
	r.call("_ok",z.is_eating and z.anim_sprite.animation=="eat_alt_armless" and p2.current_health<h2,"ACOLYTE-O: bare zombie performs real ordinary melee")
	var debris_before:=_crown_debris(gm)
	var corpse_before:=_corpses(gm,df)
	z.take_damage(9999.0)
	r.call("_ok",not z.is_active and _corpses(gm,df)==corpse_before+1 and _crown_debris(gm)==debris_before,"ACOLYTE-P: bare death adds one corpse and no second crown")
	var intact:=_spawn(gm,4)
	debris_before=_crown_debris(gm);corpse_before=_corpses(gm,df)
	intact.die()
	r.call("_ok",not intact.is_active and intact.arm_dropped and _corpses(gm,df)==corpse_before+1 and _crown_debris(gm)==debris_before+1,"ACOLYTE-Q: intact crown death throws one broken crown then plays bare-head corpse")
	var protected:=_plant(gm,"wallnut",0,4)
	var neighbor:=_plant(gm,"wallnut",0,3)
	var caster:=_spawn(gm,0)
	caster.position=protected.position+Vector2(220,0);caster.speed=0
	_start(caster)
	var shell:=_plant(gm,"pumpkin",0,4)
	var hp0:=protected.current_health;var hp1:=neighbor.current_health;var hs:=shell.current_health
	caster._process(.82);caster._process(.7)
	r.call("_ok",protected.current_health==hp0 and neighbor.current_health==hp1 and shell.current_health==hs,"ACOLYTE-R: inserted pumpkin invalidates original lock without retarget")
	var shell_path:=ZombieBoneAcolyte.choose_chain(caster)
	r.call("_ok",shell_path.size()==1 and shell_path[0].plant==shell,"ACOLYTE-S: fresh cast sees exposed pumpkin, cannot chain through to protected wallnuts")
	_start(caster);caster._process(.82)
	r.call("_ok",shell.current_health<hs and protected.current_health==hp0 and neighbor.current_health==hp1,"ACOLYTE-T: actual new cast hits shell only")
	var pieces:=true
	for part in ["arm","head","dmg1","dmg2","broken"]:
		pieces=pieces and ResourceLoader.exists("res://assets/zombies/parts/baiguling_acolyte_%s.png"%part)
	r.call("_ok",pieces,"ACOLYTE-U: dedicated head/arm and damaged crown debris")
	await r.call("_free_game",gm)
	RunData.reset_run();ZombieNaturalPool.set_test_override(1)
