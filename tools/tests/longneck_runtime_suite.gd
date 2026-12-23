extends RefCounted

const ID := "baiguling_skull"

static func _plant(gm: GameManager,id: String,row: int,col: int) -> PlantBase:
	var p := (load("res://scenes/plants/%s.tscn" % id) as PackedScene).instantiate() as PlantBase
	p.setup(DataRegistry.get_plant(id),1,0,0)
	assert(gm.grid_manager.place_plant(p,row,col))
	gm.add_child(p);p.set_process(false)
	return p

static func _z(gm: GameManager,row: int,col: int) -> ZombieBase:
	var z := (load("res://scenes/zombies/baiguling_skull.tscn") as PackedScene).instantiate() as ZombieBase
	z.setup(DataRegistry.get_zombie(ID));z.row=row;z.position=gm.grid_manager.grid_to_world(row,col)
	gm.add_child(z);z.set_process(false)
	return z

static func run(r: Node) -> void:
	var sf := ZombieVisualAssets.get_zombie_frames(ID)
	var cnt := 0
	var combos := true
	for a in sf.get_animation_names(): cnt+=sf.get_frame_count(a)
	for suff in ["","_dmg1","_dmg2","_alt","_armless","_dmg1_armless","_dmg2_armless","_alt_armless"]:
		for base in ["walk","eat","eat_near"]: combos=combos and sf.has_animation(base+suff)
	r.call("_ok",cnt==320 and sf.get_animation_names().size()==30 and combos,"NECK-A: 320 frames, all eight armor/arm combinations and two distinct bites")
	ZombieNaturalPool.set_test_override(0)
	RunData.start_brain_run("ocd",["wallnut"],"day_frontyard","normal",19702)
	var gm := await r.call("_spawn_game") as GameManager
	if gm == null:
		r.call("_ok",false,"NECK-B: battle setup");ZombieNaturalPool.set_test_override(1);return
	gm.zombie_spawner.set_process(false)
	CheatPanel.execute_command("spawn baiguling_skull 1 1")
	var z: ZombieBase
	for n in gm.get_tree().get_nodes_in_group("zombies"):
		if n is ZombieBase and ZombieLongneck.is_longneck(n): z=n;break
	r.call("_ok",z!=null and not ZombieNaturalPool.allows(ID),"NECK-B: F8 actual spawn while excluded from default pool")
	if z==null:
		await r.call("_free_game",gm);RunData.reset_run();ZombieNaturalPool.set_test_override(1);return
	z.set_process(false);z.position=gm.grid_manager.grid_to_world(0,5);z.speed=0.0
	var front := _plant(gm,"wallnut",0,4)
	var rear := _plant(gm,"wallnut",0,3)
	var near_hp := front.current_health
	var rear_hp := rear.current_health
	var hit := z.zombie_data.attack_damage*z.custom_dmg_mult*BrainTraitService.get_zombie_bite_mult()
	z._process(.01);z._process(.15)
	r.call("_ok",z.is_eating and z.current_target==rear and str(z.anim_sprite.animation)=="eat" and rear.current_health==rear_hp,"NECK-C: one-cell gap selects rear over close low wall, no early damage")
	z._process(.14)
	r.call("_ok",z.anim_sprite.frame==4 and is_equal_approx(rear_hp-rear.current_health,hit) and front.current_health==near_hp,"NECK-D: long neck strikes rear at F04, bypasses ordinary wall")
	z._process(.25)
	var z2 := _z(gm,1,5)
	var tall := _plant(gm,"tall_nut",1,4)
	var rear2 := _plant(gm,"wallnut",1,3)
	var th := tall.current_health
	var rh := rear2.current_health
	z2._process(.01);z2._process(.29)
	r.call("_ok",z2.current_target==tall and z2.anim_sprite.animation=="eat_near" and tall.current_health<th and rear2.current_health==rh,"NECK-E: intervening tall-nut is bitten instead, rear safe")
	# An adjacent ordinary plant alone must never be bitten or traversed.
	var z3 := _z(gm,2,5)
	var low := _plant(gm,"wallnut",2,4)
	z3.position=low.position+Vector2(40,0)
	var x := z3.position.x;var lh := low.current_health
	z3._process(1.0)
	r.call("_ok",not z3.is_eating and is_equal_approx(z3.position.x,x) and low.current_health==lh,"NECK-F: body stops at low close plant without eating or passing through")
	# Tall-nut placed during a real long attack cancels the already locked far bite.
	var z4 := _z(gm,3,5)
	var far := _plant(gm,"wallnut",3,3)
	var fh := far.current_health
	z4._process(.01);z4._process(.1)
	var late := _plant(gm,"tall_nut",3,4)
	var lth := late.current_health
	z4._process(.2)
	r.call("_ok",far.current_health==fh and late.current_health==lth,"NECK-G: newly placed tall obstacle cancels current long impact, no retarget damage")
	z4._process(.25);z4._process(.01);z4._process(.29)
	r.call("_ok",late.current_health<lth and far.current_health==fh,"NECK-H: next attack selects tall plant, not the rear")
	var z5 := _z(gm,4,5)
	var giant := _plant(gm,"giant_wallnut",4,3)
	var far5 := _plant(gm,"wallnut",4,2)
	var gh := giant.current_health;var far5h := far5.current_health
	z5._process(.01);z5._process(.29)
	r.call("_ok",z5.current_target==giant and z5.anim_sprite.animation=="eat_near" and giant.current_health<gh and far5.current_health==far5h,"NECK-I: double-width giant-wallnut footprint intercepts and is bitten once")
	# Existing armor state and same attack progress retained across half health / shell break.
	z.take_damage(205.0)
	r.call("_ok",ZombieLongneck.anim_name(z,"walk")=="walk_dmg1","NECK-J: first armor damage stage")
	z.arm_dropped=true
	r.call("_ok",ZombieLongneck.anim_name(z,"eat")=="eat_dmg1_armless","NECK-K: helmet damage survives arm loss")
	z.take_damage(z.current_armor_health+1.0)
	r.call("_ok",z.armor_broken and str(z.anim_sprite.animation)=="helmet_break_armless","NECK-L: broken shell uses armless baked break once")
	z._process(.7)
	r.call("_ok",z.anim_sprite.animation=="walk_alt_armless","NECK-M: naked same-head state after shell break")
	var df := ZombieVisualAssets.get_death_frames(ID)
	r.call("_ok",df.has_animation("die_helmet") and df.has_animation("die_dmg2") and not df.has_animation("lost_head_walk"),"NECK-N: single forward collapse, four current-helmet deaths")
	z2.die()
	var body := gm.get_node_or_null("LongneckDeath") as AnimatedSprite2D
	r.call("_ok",body!=null and body.animation=="die_helmet" and body.sprite_frames==df,"NECK-O: actual armored death chooses baked helmet corpse without duplicate head")
	await r.call("_free_game",gm);RunData.reset_run();ZombieNaturalPool.set_test_override(1)
