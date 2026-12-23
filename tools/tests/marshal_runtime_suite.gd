extends RefCounted

const ID := "baiguling_banner"

static func _wallnut(gm: GameManager, row: int, col: int) -> PlantBase:
	var p := (load("res://scenes/plants/wallnut.tscn") as PackedScene).instantiate() as PlantBase
	p.setup(DataRegistry.get_plant("wallnut"),1,0,0)
	assert(gm.grid_manager.place_plant(p,row,col))
	gm.add_child(p);p.set_process(false)
	return p


static func _ordinary(gm: GameManager,id: String,row: int,pos: Vector2) -> ZombieBase:
	var z := (load("res://scenes/zombies/%s.tscn" % id) as PackedScene).instantiate() as ZombieBase
	z.setup(DataRegistry.get_zombie(id)); z.row=row;z.position=pos
	gm.add_child(z);z.set_process(false)
	return z


static func _cast(ctrl: BossFsmController,sid: String) -> void:
	ctrl.fsm.request_state("skill_cast",{"skill_id":sid})
	ctrl._process(0.0)


static func _execute(ctrl: BossFsmController) -> void:
	ctrl._process(ctrl.config.prepare_duration+0.01)


static func _recover(ctrl: BossFsmController) -> void:
	ctrl._process(ctrl.config.recover_duration+0.02)


static func run(r: Node) -> void:
	var cfg := load("res://resources/boss/a3_baiguling_marshal.tres") as BossSkillConfig
	var end_cfg := load("res://resources/boss/a3_baiguling_ending.tres") as BossSkillConfig
	r.call("_ok", cfg.summon_zombie_ids.is_empty() and end_cfg.summon_zombie_ids.is_empty() and cfg.skill_rotation == end_cfg.skill_rotation and cfg.skill_rotation == ["bone_barricade","bone_shatter","bone_salvage"], "MARSHAL-A: both normal and ending boss configs remove summon/old rally")
	ZombieNaturalPool.set_test_override(0)
	RunData.start_brain_run("ocd",["wallnut"],"day_frontyard","normal",8042)
	var gm := await r.call("_spawn_game") as GameManager
	if gm == null:
		r.call("_ok",false,"MARSHAL-B: battle setup");ZombieNaturalPool.set_test_override(1);return
	gm.zombie_spawner.set_process(false)
	var p := _wallnut(gm,2,4)
	var p2 := _wallnut(gm,1,4)
	CheatPanel.execute_command("boss baiguling_banner 3")
	var boss: ZombieBase
	for n in gm.get_tree().get_nodes_in_group("zombies"):
		var z := n as ZombieBase
		if BoneMarshalBattle.is_marshal(z): boss=z;break
	r.call("_ok",boss != null and not ZombieNaturalPool.allows(ID),"MARSHAL-B: F8 summons boss while natural pool still original-only")
	if boss == null:
		await r.call("_free_game",gm);RunData.reset_run();ZombieNaturalPool.set_test_override(1);return
	boss.set_process(false);boss.position=p.position+Vector2(230,0);boss.speed=0.0
	var ctrl := boss.get_node_or_null("BossFsmController") as BossFsmController
	var b := BoneMarshalBattle.get_for(boss)
	r.call("_ok", ctrl != null and b != null and b.stock == 2 and ctrl.config.profile_id == "baiguling_marshal","MARSHAL-C: actual F8 profile, initial two bone orders")
	if b == null or ctrl == null:
		await r.call("_free_game",gm);RunData.reset_run();ZombieNaturalPool.set_test_override(1);return
	ctrl.set_process(false);b.set_process(false)
	var ordinary := _ordinary(gm,ID,4,Vector2(900,gm.grid_manager.grid_to_world(4,0).y))
	r.call("_ok", not BoneMarshalBattle.is_marshal(ordinary) and BoneMarshalBattle.get_for(ordinary)==null and ordinary.zombie_data.trait_id=="soul_haste" and ordinary.anim_sprite.sprite_frames != boss.anim_sprite.sprite_frames,"MARSHAL-D: regular flag bearer has original behavior and sprite")
	var ally := _ordinary(gm,"basic",1,p2.position+Vector2(230,0))
	ctrl._process(0.56)
	var zcount := gm.get_tree().get_nodes_in_group("zombies").size()
	_cast(ctrl,"bone_barricade")
	r.call("_ok",b.walls.size()==0 and b.stock==2 and str(boss.anim_sprite.animation).begins_with("bone_barricade"),"MARSHAL-E: real pre-cast changes animation but not resources yet")
	_execute(ctrl)
	r.call("_ok",b.walls.size()==1 and b.stock==1 and b.walls[0].current_health==240.0 and gm.get_tree().get_nodes_in_group("zombies").size()==zcount and not b.walls[0].is_in_group("zombies"),"MARSHAL-F: P1 builds one 240 HP non-zombie obstacle for one bone")
	var live_wall := b.walls[0]
	var bullet := (load("res://scenes/projectile/pea.tscn") as PackedScene).instantiate() as ProjectileBase
	bullet.row=2;bullet.damage=30.0;bullet.position=live_wall.position+Vector2(-90.0,0.0)
	gm.add_child(bullet);bullet.set_process(false);bullet.speed=360.0
	var boss_hp := boss.current_health
	bullet._process(0.5)
	r.call("_ok", bullet.is_queued_for_deletion() and is_equal_approx(live_wall.current_health,210.0) and boss.current_health==boss_hp,"MARSHAL-F2: actual pea hits live constructed barricade and not the boss")
	_recover(ctrl)
	var hp := p.current_health
	_cast(ctrl,"bone_shatter")
	var marked := b.marked_wall
	r.call("_ok",marked!=null and marked.marked_target==p and p.current_health==hp,"MARSHAL-G: shatter telegraphs exact wall and nearest plant")
	if is_instance_valid(marked): marked.take_damage(1000.0)
	_execute(ctrl)
	r.call("_ok",p.current_health==hp and b.walls.is_empty(),"MARSHAL-H: destroy marked wall cancels damage without retarget")
	_recover(ctrl)
	var corpse := _ordinary(gm,"basic",2,boss.position+Vector2(50,0))
	var start_stock := b.stock
	corpse.take_damage(10000.0)
	r.call("_ok",b.stock==mini(4,start_stock+1),"MARSHAL-I: nearby actual ordinary death yields one bone")
	var far := _ordinary(gm,"basic",4,Vector2(210,gm.grid_manager.grid_to_world(4,0).y))
	start_stock=b.stock;far.take_damage(10000.0)
	r.call("_ok",b.stock==start_stock,"MARSHAL-J: distant death grants no bone")
	b.stock=4;b._process(12.1)
	r.call("_ok",b.stock==4,"MARSHAL-K: bone stock capped at four")
	b.stock=0;b.regen_t=0.1;b._process(0.2)
	r.call("_ok",b.stock==1,"MARSHAL-L: empty stock regenerates slowly without troop summons")
	b.stock=4;ctrl.phase=2
	_cast(ctrl,"bone_barricade");_execute(ctrl);_recover(ctrl)
	r.call("_ok",b.walls.size()==2 and b.walls[0].row!=b.walls[1].row and b.stock==2,"MARSHAL-M: P2 builds two lanes only with live escorts")
	var stuck := b.stock
	r.call("_ok",b.build(2)==0 and b.stock==stuck,"MARSHAL-N: cap prevents excess walls and failed cast does not spend")
	hp = p.current_health
	ctrl.phase=3
	_cast(ctrl,"bone_shatter")
	_execute(ctrl)
	r.call("_ok",is_equal_approx(hp-p.current_health,140.0) and b.walls.size()==1,"MARSHAL-O: P3 shatter executes exactly once for 140 and consumes wall")
	_recover(ctrl)
	var bhp := boss.current_health
	_cast(ctrl,"bone_salvage");_execute(ctrl)
	r.call("_ok",b.walls.is_empty() and b.shield>0.0 and b.shield<=280.0 and boss.current_health==bhp,"MARSHAL-P: remaining wall converts into capped temporary bone shield without HP heal")
	_recover(ctrl)
	var sh := b.shield
	boss.take_damage(sh*0.5)
	r.call("_ok",boss.current_health==bhp and b.shield<sh and b.shield>0.0,"MARSHAL-Q: actual HP damage absorbed by temporary shield")
	b._process(5.1)
	r.call("_ok",b.shield==0.0 and b.stock<=4 and boss.current_health==bhp,"MARSHAL-R: shield expires, no permanent HP or stack")
	b.stock=2
	b.build(2)
	r.call("_ok",b.walls.size()>0,"MARSHAL-S: wall rebuild after temporary armor")
	var before_count := gm.get_tree().get_nodes_in_group("zombies").size()
	_cast(ctrl,"summon_squad");_execute(ctrl);_recover(ctrl)
	r.call("_ok",gm.get_tree().get_nodes_in_group("zombies").size()==before_count and b.walls.is_empty(),"MARSHAL-T: legacy summon ID aliases salvage, never summons new attackers")
	b.shield=0;b.shield_t=0;b.stock=2
	b.build(2)
	var expiring := b.walls[0]
	expiring._process(18.1)
	r.call("_ok",not expiring.is_active and not expiring.is_in_group("marshal_barricades"),"MARSHAL-V: obstacle expires and immediately stops catching fire")
	b.stock=2
	_cast(ctrl,"bone_barricade")
	ctrl._process(ctrl.config.prepare_duration*0.5)
	var cast_f := boss.anim_sprite.frame
	boss.take_damage(boss.current_health-ZombieAffix.get_effective_max_hp(boss)*0.45)
	r.call("_ok",boss.arm_dropped and boss.is_active and boss.anim_sprite.animation=="bone_barricade_armless" and boss.anim_sprite.frame==cast_f,"MARSHAL-W: dropping to half health mid-cast switches to armless sprite in place")
	_execute(ctrl);_recover(ctrl)
	var df := ZombieVisualAssets.get_death_frames("baiguling_marshal")
	r.call("_ok",df.get_frame_count("die")==12 and not df.has_animation("head_drop") and not df.has_animation("lost_head_walk"),"MARSHAL-X: baked forward collapse already includes its only head")
	b.stock=2;b.build(2)
	boss.take_damage(boss.current_health+b.shield+10000.0)
	var corpses := 0
	for n in gm.get_children():
		if n is AnimatedSprite2D and n.animation=="die" and n.sprite_frames==df: corpses+=1
	r.call("_ok",corpses==1,"MARSHAL-Y: actual death leaves one armless forward corpse")
	r.call("_ok",b.walls.is_empty() and b.shield==0.0 and not boss.is_active and ally.speed_factors.get_product()<=1.01,"MARSHAL-U: boss death removes all obstacles and shield, no death rally")
	await r.call("_free_game",gm)
	RunData.reset_run();ZombieNaturalPool.set_test_override(1)
