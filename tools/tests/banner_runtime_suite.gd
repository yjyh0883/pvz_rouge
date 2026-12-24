extends RefCounted

const ID := "baiguling_banner"

static func _ordinary(gm: GameManager, id: String, row: int, pos: Vector2) -> ZombieBase:
	var z := (load("res://scenes/zombies/%s.tscn" % id) as PackedScene).instantiate() as ZombieBase
	z.setup(DataRegistry.get_zombie(id)); z.row=row; z.position=pos
	gm.add_child(z); z.set_process(false)
	return z

static func _corpse_count(gm: GameManager, df: SpriteFrames) -> int:
	var count := 0
	for n in gm.get_children():
		if n is AnimatedSprite2D and n.animation == "die" and n.sprite_frames == df:
			count += 1
	return count

static func run(r: Node) -> void:
	var sf := ZombieVisualAssets.get_zombie_frames(ID)
	var count := 0
	for n in sf.get_animation_names(): count += sf.get_frame_count(n)
	r.call("_ok",count == 68 and sf.get_frame_count("walk") == 16 and sf.get_frame_count("eat") == 8 and sf.get_frame_count("die") == 12, "BANNER-A: approved 68 frames and 12-frame death")
	r.call("_ok", sf.get_frame_count("walk_armless")==16 and sf.get_frame_count("eat_armless")==8 and ResourceLoader.exists("res://assets/zombies/parts/baiguling_banner_arm.png"), "BANNER-B: permanent armless walk/eat and independent debris")
	var df := ZombieVisualAssets.get_death_frames(ID)
	var die_tex := df.get_frame_texture("die",0) as AtlasTexture if df.has_animation("die") else null
	r.call("_ok",die_tex != null and die_tex.get_size()==Vector2(310,244) and df.get_frame_count("die")==12 and not df.has_animation("lost_head_walk") and not df.has_animation("lost_head_eat") and not df.has_animation("head_drop"), "BANNER-C: baked V3 death only, no old head or stagger")
	r.call("_ok",sf!=ZombieVisualAssets.get_zombie_frames("baiguling_marshal") and df!=ZombieVisualAssets.get_death_frames("baiguling_marshal"), "BANNER-D: boss visual isolation")
	ZombieNaturalPool.set_test_override(0)
	RunData.start_brain_run("ocd",["wallnut"],"day_frontyard","normal",4372)
	var gm := await r.call("_spawn_game") as GameManager
	if gm == null:
		r.call("_ok",false,"BANNER-E: battle setup");ZombieNaturalPool.set_test_override(1);return
	gm.zombie_spawner.set_process(false)
	CheatPanel.execute_command("spawn baiguling_banner 3 1")
	var z: ZombieBase = null
	for n in gm.get_tree().get_nodes_in_group("zombies"):
		var v := n as ZombieBase
		if v != null and v.zombie_data.zombie_id == ID and not v.is_boss: z=v;break
	r.call("_ok",z!=null and ZombieNaturalPool.allows(ID),"BANNER-E: F8 spawn and allowed in default pool")
	if z == null:
		await r.call("_free_game",gm);RunData.reset_run();ZombieNaturalPool.set_test_override(1);return
	z.set_process(false); z.position=gm.grid_manager.grid_to_world(2,6);z.speed=0.0
	r.call("_ok",z.anim_sprite.sprite_frames==sf and z.zombie_data.trait_id=="soul_haste" and not BoneMarshalBattle.is_marshal(z),"BANNER-F: ordinary instance uses own assets and trait")
	z.take_damage(z.current_health*0.55)
	r.call("_ok",z.current_health>0.0 and z.arm_dropped and z.anim_sprite.animation=="walk_armless","BANNER-G: half HP drops arm and switches actual walking pose")
	z.is_eating=true;ZombieDamageVisuals.sync_damage_state(z)
	r.call("_ok",z.anim_sprite.animation=="eat_armless","BANNER-H: damaged melee uses armless poses")
	var near := _ordinary(gm,"basic",2,z.position+Vector2(120,0))
	var far := _ordinary(gm,"basic",2,z.position+Vector2(300,0))
	var other := _ordinary(gm,"basic",1,z.position+Vector2(30,-100))
	var near_speed:=near.speed_factors.get_product()
	var far_speed:=far.speed_factors.get_product()
	var other_speed:=other.speed_factors.get_product()
	var before := _corpse_count(gm,df)
	z.take_damage(z.current_health+1000.0)
	r.call("_ok",not z.is_active and _corpse_count(gm,df)==before+1,"BANNER-I: one actual V3 corpse at normal death")
	r.call("_ok",is_equal_approx(near.speed_factors.get_product(),near_speed*1.2) and is_equal_approx(far.speed_factors.get_product(),far_speed) and is_equal_approx(other.speed_factors.get_product(),other_speed),"BANNER-J: unchanged same-lane 240px soul haste, no remote/other lane buff")
	var lethal := _ordinary(gm,ID,4,gm.grid_manager.grid_to_world(4,6))
	before=_corpse_count(gm,df)
	lethal.take_damage(9999.0)
	r.call("_ok",lethal.arm_dropped and not lethal.is_active and _corpse_count(gm,df)==before+1,"BANNER-K: lethal from full HP still starts armless, one corpse")
	await r.call("_free_game",gm)
	RunData.reset_run();ZombieNaturalPool.set_test_override(1)
