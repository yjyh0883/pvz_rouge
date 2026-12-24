extends RefCounted

static func corpse_for(gm: Node, id: String) -> AnimatedSprite2D:
	for child in gm.get_children():
		if child is AnimatedSprite2D and str(child.get_meta("duck_death_id", "")) == id: return child
	return null

static func run(r: Node) -> void:
	ZombieNaturalPool.set_test_override(0)
	for i in range(ZombieDuckTube.IDS.size()):
		var id: String = ZombieDuckTube.IDS[i]
		var data := DataRegistry.get_zombie(id) as ZombieData
		var sf := ZombieVisualAssets.get_zombie_frames(id)
		var resolved := ZombieNaturalPool.resolve_id(id)
		r.call("_ok",resolved=="dolphin_rider" and ZombieNaturalPool.is_original(resolved),"DUCK %s classic substitution is original dolphin, not an expansion" % id)
		r.call("_ok", data != null and data.lane_affinity == "water" and not ZombieNaturalPool.allows(id) and int(ZombieSpawnRanks.classify(data)) == i, "DUCK %s water-only, classic pool excluded, expected rank" % id)
		r.call("_ok", sf.has_animation("walk") and sf.has_animation("swim") and sf.has_animation("eat") and sf.has_animation("eat_land") and sf.get_frame_count("swim") >= 29 and sf.get_frame_texture("swim",0).get_size() == Vector2(224,192), "DUCK %s sourced walk/swim/bite sheets" % id)
		r.call("_ok", sf.get_frame_count("die")==19 and not sf.get_animation_loop("die") and sf.get_frame_duration("die",18)==7.0 and sf.has_animation("die_land"), "DUCK %s source death timing and land collapse" % id)
		if i>0: r.call("_ok", sf.has_animation("swim_alt") and sf.has_animation("walk_alt") and sf.has_animation("eat_alt") and sf.has_animation("eat_land_alt"), "DUCK %s full bare-head fallback states" % id)
	ZombieNaturalPool.set_test_override(1)
	r.call("_ok", ZombieNaturalPool.allows("duck_tube") and ZombieNaturalPool.allows("duck_bucket"), "DUCK manual expanded pool restores aquatic options")
	ZombieNaturalPool.set_test_override(0)
	RunData.start_brain_run("ocd", ["wallnut","lily_pad","magnet_shroom"],"day_frontyard","normal",78213)
	var gm := await r.call("_spawn_game") as GameManager
	if gm == null:
		r.call("_ok",false,"DUCK battle setup")
		ZombieNaturalPool.set_test_override(1);return
	gm.zombie_spawner.set_process(false)
	gm.wave_director.set_process(false)
	gm.grid_manager.apply_terrain_preset("pool_canal", {})
	for c in range(GridManager.COLS): gm.grid_manager.get_cell(2,c).set_terrain_type(TerrainRule.TerrainType.WATER)
	var road := Vector2(GridManager.GRID_START_X+GridManager.CELL_SIZE.x*GridManager.COLS+12.0,gm.grid_manager.grid_to_world(2,4).y)
	for i in range(ZombieDuckTube.IDS.size()):
		var id: String = ZombieDuckTube.IDS[i]
		var testpos := gm.grid_manager.grid_to_world(2,3+i)
		var zs := DebugActions.spawn_zombie_at(gm,road,2,id)
		if zs.is_empty(): r.call("_ok",false,"DUCK F8 spawn "+id);continue
		var z := zs[0]
		z.set_process(false)
		z._process_movement(0.0)
		r.call("_ok", str(z.anim_sprite.animation)=="swim" and ZombieDuckTube.in_pool(z) and not z.shadow_sprite.visible, "DUCK %s right-side summon starts directly inside water" % id)
		var denied := DebugActions.spawn_zombie_at(gm,Vector2(850,gm.grid_manager.grid_to_world(0,0).y),0,id)
		r.call("_ok",denied.is_empty(),"DUCK %s land row rejected" % id)
		z.position = testpos
		z._process_movement(0.0)
		r.call("_ok", str(z.anim_sprite.animation)=="swim" and bool(z.get_meta("_water_submerged",false)) and not z.shadow_sprite.visible and z.anim_sprite.material == null and is_equal_approx(z.anim_sprite.position.y,z._base_sprite_pos.y+ZombieDuckTube.WATER_RENDER_Y), "DUCK %s water selects swim art with calibrated vertical offset" % id)
		z._stop_eating()
		var cellpos := Vector2i(3+i,2)
		var pad := DebugActions.place_plant_at(gm,cellpos,"lily_pad",1,false) if not gm.grid_manager.get_cell(2,3+i).has_carrier() else null
		var plant := DebugActions.place_plant_at(gm,cellpos,"wallnut",1,false)
		r.call("_ok",plant!=null,"DUCK %s legal lily/wallnut placement" % id)
		if plant != null:
			z.position = plant.position + Vector2(25,0)
			z._process_movement(0.0)
			var hp := plant.current_health
			var eat_ok := z.is_eating and str(z.anim_sprite.animation)=="eat"
			for k in range(3): z._process_movement(0.51)
			r.call("_ok",eat_ok and plant.current_health < hp,"DUCK %s water bite actually damages plant" % id)
			if i==2:
				var magnet := DebugActions.place_plant_at(gm,Vector2i(3+i,1),"magnet_shroom",1,false)
				var target := magnet.call("_find_metal_zombie") as Node2D if magnet != null else null
				r.call("_ok",target==z,"DUCK bucket selected by real magnet")
				if target==z: magnet.call("_strip_target",z,1)
				r.call("_ok",z.armor_broken and z.current_armor_health<=0.0,"DUCK bucket magnet removes full metal armor")
			elif i==1: z.strip_metal_armor(z.current_armor_health)
			if i>0: r.call("_ok",str(z.anim_sprite.animation)=="eat_alt" and bool(z.trait_state.get("helmet_lost",false)),"DUCK %s armor break while eating never restores helmet" % id)
			z._stop_eating()
			plant.die()
		if is_instance_valid(pad) and pad.is_active: pad.die()
		await gm.get_tree().process_frame
		z.position = road
		z._process_movement(0.0)
		var suffix := "_alt" if i>0 else ""
		r.call("_ok",str(z.anim_sprite.animation)=="swim"+suffix and ZombieDuckTube.in_pool(z) and not z.shadow_sprite.visible,"DUCK %s dry right edge is clamped to pool, never walks" % id)
		z.position = testpos
		z._process_movement(0.0)
		r.call("_ok",str(z.anim_sprite.animation)=="swim"+suffix,"DUCK %s re-enters water without restoring armor" % id)
		z.take_damage(99999.0)
		var corpse := corpse_for(gm,id)
		r.call("_ok",corpse != null and str(corpse.animation)=="die" and bool(corpse.get_meta("duck_death_water",false)) and not z.is_active and is_equal_approx(corpse.position.y,testpos.y+(z._base_sprite_pos.y+ZombieDuckTube.WATER_RENDER_Y)*z.scale.y),"DUCK %s water death uses supplied sinking frames" % id)
		if corpse != null:
			z.die()
			var count:=0
			for child in gm.get_children():
				if str(child.get_meta("duck_death_id",""))==id:count+=1
			r.call("_ok",count==1,"DUCK %s no duplicate corpse" % id)
			corpse.queue_free()
		await gm.get_tree().process_frame
		var zz := DebugActions.spawn_zombie_at(gm,road,2,id)
		if not zz.is_empty():
			zz[0].set_process(false);zz[0].take_damage(99999.0)
			var land_death := corpse_for(gm,id)
			r.call("_ok",land_death!=null and str(land_death.animation)=="die" and bool(land_death.get_meta("duck_death_water",false)),"DUCK %s right-road summon dies in water, never land" % id)
			if land_death!=null:land_death.queue_free()
			await gm.get_tree().process_frame
	# Strict water-only branch: debug console refuses land and never increments queue.
	var edge := GridManager.GRID_START_X + GridManager.CELL_SIZE.x * GridManager.COLS
	var before := gm.zombie_spawner.total_spawn_count
	var cmd := CheatConsoleHelper._spawn_debug(gm,"duck_tube",1,1)
	r.call("_ok",gm.zombie_spawner.total_spawn_count==before and cmd.contains("泳道"),"DUCK F8 land row rejected without queue increment")
	for id in ["duck_cone","duck_bucket"]:
		var q:=DebugActions.spawn_zombie_at(gm,Vector2(edge+0.5,road.y),2,id)
		if q.is_empty(): r.call("_ok",false,"DUCK armor lethal spawn "+id);continue
		var z:=q[0]
		z.set_process(false)
		z.take_damage(99999.0)
		var cx:=corpse_for(gm,id)
		r.call("_ok",z.armor_broken and z.current_armor_health<=0 and cx!=null and bool(cx.get_meta("duck_death_water",false)) and is_equal_approx(cx.position.y,road.y+(z._base_sprite_pos.y+ZombieDuckTube.WATER_RENDER_Y)*z.scale.y),"DUCK %s lethal armor break uses calibrated water death" % id)
		if cx!=null:cx.queue_free()
		await gm.get_tree().process_frame
	# Natural expanded spawn always rewrites dry explicit row to a validated pool.
	var routed := ZombieDuckTube.prepare_spawn_entry(gm.grid_manager,{"id":"duck_bucket","row":0})
	r.call("_ok", int(routed.get("row",-1))==2 and (routed.get("spawn_pos") as Vector2).x<edge,"DUCK natural expanded chooses true pool position")
	var disabled := ZombieDuckTube.prepare_spawn_entry(gm.grid_manager,{"id":"duck_bucket","row":0,"debug_spawn":true})
	r.call("_ok",disabled.is_empty(),"DUCK debug entry cannot bypass lane restriction")
	# The actual natural spawner must honor the prepared wet row and coordinates.
	var live_before := gm.get_tree().get_nodes_in_group("zombies").size()
	gm.zombie_spawner._spawn_from_entry({"id":"duck_bucket","row":0,"affix":""})
	var routed_unit: ZombieBase
	for child in gm.get_tree().get_nodes_in_group("zombies"):
		if child is ZombieBase and child.zombie_data.zombie_id=="duck_bucket" and child.is_active: routed_unit=child
	r.call("_ok",gm.get_tree().get_nodes_in_group("zombies").size()>live_before and routed_unit!=null and routed_unit.row==2 and ZombieDuckTube.in_pool(routed_unit) and str(routed_unit.anim_sprite.animation)=="swim","DUCK real spawner relocates dry request to swim inside pool")
	if is_instance_valid(routed_unit): routed_unit.take_damage(99999.0)
	await gm.get_tree().process_frame
	var swimmer:=DebugActions.spawn_zombie_at(gm,Vector2(edge-30,road.y),2,"duck_tube")[0]
	swimmer.set_process(false);swimmer.apply_wind_pushback(1000.0)
	r.call("_ok",ZombieDuckTube.in_pool(swimmer),"DUCK knockback never pushes onto dry lane")
	var mower: LawnMower
	for child in gm.get_children():
		if child is LawnMower and child.row==2 and not child.is_running: mower=child;break
	if mower==null:
		mower=LawnMower.new();mower.row=2;mower.position=Vector2(LawnMower.REST_X,road.y);gm.add_child(mower)
	var lives_before := gm.lives
	swimmer.position.x=GridManager.GRID_START_X-0.5
	swimmer._process_movement(0.0)
	r.call("_ok",not swimmer.is_active and mower.is_running and gm.lives==lives_before,"DUCK left pool edge activates cleaner and does not consume a life")
	for child in gm.get_children():
		if child is LawnMower and child.row==2:child.queue_free()
	await gm.get_tree().process_frame
	var breach := DebugActions.spawn_zombie_at(gm,Vector2(250,road.y),2,"duck_tube")[0]
	breach.set_process(false)
	breach.position.x=GridManager.GRID_START_X-0.5
	breach._process_movement(0.0)
	r.call("_ok",not breach.is_active and gm.lives==lives_before-1,"DUCK without cleaner resolves breach at pool exit, never walks on land")
	await gm.get_tree().process_frame
	gm.grid_manager.apply_terrain_preset("standard",{})
	var fallback := ZombieDuckTube.prepare_spawn_entry(gm.grid_manager,{"id":"duck_tube"})
	r.call("_ok",str(fallback.get("id"))=="polevault" and DebugActions.spawn_zombie_at(gm,Vector2(700,road.y),2,"duck_tube").is_empty(),"DUCK no-pool encounters and debug never create duck")
	await r.call("_free_game",gm)
	RunData.reset_run()
	ZombieNaturalPool.set_test_override(1)
