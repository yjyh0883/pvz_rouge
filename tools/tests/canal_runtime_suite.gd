extends RefCounted

const DIVER := "canal_diver"
const SAILOR := "canal_sailor"
const HARPOON := "canal_harpooner"
const NETTER := "canal_netter"


static func run(r: Node) -> void:
	var counts := {DIVER: 208, SAILOR: 128, HARPOON: 64, NETTER: 56}
	for id: String in counts:
		var art := ZombieVisualAssets.get_zombie_frames(id)
		var count := 0
		for anim in art.get_animation_names():
			count += art.get_frame_count(anim)
		r.call("_ok", count == counts[id] and art.get_frame_texture("walk", 0).get_height() == 180, "CANAL-A: %s final atlas frame count and walk height" % id, str(count))
	var sailor_art := ZombieVisualAssets.get_zombie_frames(SAILOR)
	var big := sailor_art.get_frame_texture("anchor_smash", 0)
	r.call("_ok", big.get_size() == Vector2(304, 244) and sailor_art.has_animation("anchor_break_armless"), "CANAL-B: complete anchor uses a separate uncropped skill atlas")
	var diver_art := ZombieVisualAssets.get_zombie_frames(DIVER)
	r.call("_ok", diver_art.has_animation("dive_loop_alt_armless") and diver_art.get_frame_count("eat") == 12 and diver_art.get_frame_count("eat_alt") == 12, "CANAL-C: helmet and bare head, including underwater armless variations")
	RunData.start_brain_run("ocd", ["wallnut"], "day_frontyard", "normal", 2438)
	var gm := await r.call("_spawn_game") as GameManager
	if gm == null:
		r.call("_ok", false, "CANAL-D: battle setup")
		return
	var sp := gm.get_tree().get_first_node_in_group("zombie_spawner") as ZombieSpawner
	sp.set_process(false)
	var plant := _plant(gm, 0, 4)
	var z := _spawn(gm, DIVER, 0, plant.position.x + 25.0)
	var hp := plant.current_health
	z._process(0.01)
	r.call("_ok", z.is_eating and z.anim_sprite.animation == "eat" and ZombieCanalCombatVisuals.melee_sfx(z) == "hit_metal", "CANAL-D: armored contact is helmet knock, not chomp sound")
	z._process(0.25)
	r.call("_ok", plant.current_health == hp and z.anim_sprite.frame < 6, "CANAL-E: headbutt is in windup before contact")
	z._process(0.26)
	r.call("_ok", absf(hp - plant.current_health - 50.0) < 0.1 and z.anim_sprite.frame == 6, "CANAL-F: headbutt impact aligns with original 50 damage")
	hp = plant.current_health
	z.strip_metal_armor(z.current_armor_health)
	r.call("_ok", z.armor_broken and z.anim_sprite.animation == "eat_alt" and ZombieCanalCombatVisuals.melee_sfx(z) == "zombie_chomp", "CANAL-G: broken helmet switches to bare-head bite")
	z._process(0.51)
	r.call("_ok", absf(hp - plant.current_health - 50.0) < 0.1 and z.anim_sprite.animation == "eat_alt", "CANAL-H: naked bite retains cadence and damage")
	z.take_damage(120.0)
	z._process(0.1)
	r.call("_ok", z.arm_dropped and z.anim_sprite.animation == "eat_alt_armless", "CANAL-I: broken and armless head never restores old pose")
	z.take_damage(5000.0)
	var live_corpse := false
	for n in gm.get_children():
		if n is AnimatedSprite2D and str(n.get_meta("canal_death_id","")) == DIVER and n.animation == "death_forward_alt": live_corpse = true
	r.call("_ok", live_corpse, "CANAL-J: broken helmet uses dedicated armless head-drop forward collapse")
	var other := _plant(gm, 1, 4)
	var sail := _spawn(gm, SAILOR, 1, other.position.x + 25.0)
	var sh := other.current_health
	sail._process(0.01)
	sail._process(0.51)
	r.call("_ok", sail.anim_sprite.animation == "eat" and sail.anim_sprite.frame == 4 and absf(sh - other.current_health - 55.0) < 0.1 and ZombieCanalCombatVisuals.melee_sfx(sail) == "gargantuar_thump", "CANAL-K: anchor swing uses anchor sound and original contact damage")
	sail._process(0.51)
	sail._process(0.51)
	r.call("_ok", sail.anim_sprite.animation == "anchor_smash" and sail.anim_sprite.frame == 4 and absf(sh - other.current_health - 165.0) < 0.1, "CANAL-L: third strike uses smash visual but does not inflate damage")
	sh = other.current_health
	sail.strip_metal_armor(sail.current_armor_health)
	r.call("_ok", sail.anim_sprite.animation == "anchor_break" and sail.speed_factors.get_product() >= 1.35, "CANAL-M: anchor break uses its full visual and original rage")
	sail._process(0.39)
	r.call("_ok", sail.anim_sprite.frame < 4 and other.current_health == sh and bool(sail.trait_state.get("canal_anchor_pop", false)), "CANAL-N: anchor remains until break impact")
	sail._process(0.02)
	r.call("_ok", sail.anim_sprite.frame >= 4 and not bool(sail.trait_state.get("canal_anchor_pop", true)), "CANAL-O: debris pops only on break frame")
	sail._process(0.41)
	r.call("_ok", sail.anim_sprite.animation == "eat_alt" and ZombieCanalCombatVisuals.melee_sfx(sail) == "zombie_chomp", "CANAL-P: broken sailor resumes bare melee")
	sail._process(0.51)
	r.call("_ok", absf(sh - other.current_health - 55.0) < 0.1, "CANAL-Q: sailor damage unchanged after break")
	var h_target := _plant(gm, 3, 4)
	var harpoon := _spawn(gm, HARPOON, 3, h_target.position.x + 120.0)
	harpoon.trait_state["harpoon_cd"] = 0.0
	harpoon._process(0.01)
	harpoon.take_damage(160.0)
	r.call("_ok", harpoon.arm_dropped and harpoon.anim_sprite.animation == "harpoon_thrust_armless", "CANAL-R: harpooner immediately selects single-hand thrust when disarmed")
	var hh := h_target.current_health
	harpoon._process(0.36)
	r.call("_ok", absf(hh - h_target.current_health - 90.0) < 0.1 and harpoon.anim_sprite.animation == "harpoon_thrust_armless", "CANAL-S: armless harpoon still strikes once for original damage")
	gm.grid_manager.apply_terrain_preset("pool_canal", {})
	var wc := gm.grid_manager.get_cell(2, 4)
	var pool_tile := wc.get_node_or_null("TileBrickSprite") as Sprite2D if wc != null else null
	gm.set_meta("active_terrain_preset", "pool_canal")
	if wc != null: wc.set_terrain_type(TerrainRule.TerrainType.WATER)
	r.call("_ok", pool_tile == null or not pool_tile.visible, "CANAL-Z: pool lane hides individual water tile borders")
	var swim := _spawn(gm, DIVER, 2, gm.grid_manager.grid_to_world(2, 7).x)
	swim._process(0.01)
	r.call("_ok", swim.anim_sprite.animation == "dive_enter", "CANAL-T: water entry selects actual dive pose")
	swim._process(0.70)
	r.call("_ok", swim.anim_sprite.animation == "dive_loop" and swim.speed_factors.get_product() >= 1.15, "CANAL-U: water loop retains original +18 percent speed")
	swim.strip_metal_armor(swim.current_armor_health)
	swim._process(0.02)
	r.call("_ok", swim.anim_sprite.animation == "dive_loop_alt", "CANAL-V: helmet breaking underwater keeps underwater state")
	swim.row = 4
	swim.position.y = gm.grid_manager.grid_to_world(4, 7).y
	swim._process(0.01)
	r.call("_ok", swim.anim_sprite.animation == "dive_exit_alt", "CANAL-W: leaving water uses bare-head exit")
	swim._process(0.70)
	r.call("_ok", swim.anim_sprite.animation == "walk_alt" and swim.speed_factors.get_product() <= 1.02, "CANAL-X: after surfacing land movement is unchanged")
	var water_fx_ok := true
	for cid: String in ZombieCanalCombatVisuals.BAKED_IDS:
		var cz := _spawn(gm, cid, 2, gm.grid_manager.grid_to_world(2, 7).x)
		cz._process(0.05)
		var cz_sh := cz.get_node_or_null("Shadow") as CanvasItem
		var has_rip := cz.get_node_or_null("WaterRipple") != null
		if cz.anim_sprite == null or cz.anim_sprite.material == null or not has_rip or (cz_sh != null and cz_sh.visible):
			water_fx_ok = false
		cz.queue_free()
	r.call("_ok", water_fx_ok, "CANAL-Y: all canal zombies apply waterline body_clip, ripple and hide shadow in water lanes")
	await r.call("_free_game", gm)
	RunData.reset_run()


static func _plant(gm: GameManager, row: int, col: int) -> PlantBase:
	var p := (load("res://scenes/plants/wallnut.tscn") as PackedScene).instantiate() as PlantBase
	p.setup(DataRegistry.get_plant("wallnut"), 1, 0, 0)
	assert(gm.grid_manager.place_plant(p, row, col))
	gm.add_child(p)
	p.set_process(false)
	return p


static func _spawn(gm: GameManager, id: String, row: int, x: float) -> ZombieBase:
	var z := (load("res://scenes/zombies/%s.tscn" % id) as PackedScene).instantiate() as ZombieBase
	z.setup(DataRegistry.get_zombie(id))
	z.row = row
	z.custom_speed_mult = 0.0
	z.position = Vector2(x, gm.grid_manager.grid_to_world(row, 0).y)
	gm.add_child(z)
	z.set_process(false)
	return z
