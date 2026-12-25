extends RefCounted
class_name ZombieExtendedTraits





static func is_flying(zb: Node) -> bool:
	if zb == null:
		return false
	var st: Variant = zb.get("trait_state")
	return st is Dictionary and bool((st as Dictionary).get("flying", false))


static func is_underground(zb: Node) -> bool:
	return ZombieDiggerTraits.is_underground(zb)


static func on_spawn(zb: ZombieBase) -> void :
	if zb == null or zb.zombie_data == null:
		return
	var tr: = zb.zombie_data.trait_id
	if tr == "balloon_fly":
		zb.trait_state["flying"] = true
		zb.trait_state["fly_hp"] = 20.0 * zb.custom_hp_mult
		zb.trait_state["bob_t"] = randf() * TAU
	elif tr == "ladder_place":
		zb.trait_state["ladder_placed"] = false
	elif tr == "pogo_bounce":
		zb.trait_state["has_pogo"] = true
		zb.trait_state["hop_t"] = 0.0
	elif tr == "dolphin_leap":
		zb.trait_state["has_dolphin"] = true
		Sfx.play("dolphin_appears", 0.06, -3.0)
	elif tr == "bobsled_slide":
		ZombieGadgetHelper.attach_sled_sprite(zb)
	else:
		ZombieSiegeTraits.on_spawn(zb, tr)
	ZombieDlcTraits.on_spawn(zb)


static func can_plant_target_zombie(plant: Node, zb: Node) -> bool:
	if zb == null or not is_instance_valid(zb):
		return false
	if is_underground(zb):
		var pd: = plant.get("plant_data") as PlantData if plant != null else null
		return pd != null and pd.plant_id in ["potato_mine", "spikeweed", "magnet_shroom", "cherry_bomb", "jalapeno", "ice_shroom"]
	if is_flying(zb):
		var pd2: = plant.get("plant_data") as PlantData if plant != null else null
		return pd2 != null and pd2.plant_id in ["cattail", "blover", "starfruit", "cherry_bomb", "jalapeno", "ice_shroom"]
	if ZombiePansidongRappler.is_high_telegraph(zb):
		return false
	if ZombossBattleController.is_zomboss(zb) and not ZombossBattleController.is_head_exposed(zb):
		return false
	return true


static func can_projectile_hit_zombie(proj: Node, zb: Node) -> bool:
	if zb == null or not is_instance_valid(zb) or is_underground(zb):
		return false
	if IZombiePotionCombat.is_cloaked(zb) and (proj == null or not bool(proj.get("is_lobbed"))):
		return false
	if is_flying(zb):
		var focused: = proj != null and bool(proj.get("is_focused"))
		var dt: = str(proj.get("damage_type_override")) if proj != null else ""
		var multi_dir: = proj != null and (proj.get("custom_dir") is Vector2) and (proj.get("custom_dir") as Vector2) != Vector2.ZERO
		return focused or multi_dir or dt in ["burn", "ice", "electric"]
	if ZombiePansidongRappler.is_high_telegraph(zb):
		return false
	if ZombossBattleController.is_zomboss(zb) and not ZombossBattleController.is_head_exposed(zb):
		return false
	return true


static func modify_incoming_damage(zb: ZombieBase, amount: float, damage_type: String) -> Variant:
	if zb.zombie_data.trait_id == "ladder_place" and zb.current_armor_health > 0.0:
		if damage_type in ["trap", "burn", "fume", "lob"]:
			return {"armor_dmg": 0.0, "hp_dmg": amount}
		return {"armor_dmg": amount, "hp_dmg": 0.0}
	return ZombieDlcTraits.modify_incoming_damage(zb, amount, damage_type)


static func on_damaged(zb: ZombieBase, hp_dmg: float, damage_type: String) -> void :
	if zb == null or zb.zombie_data == null or not zb.is_active:
		return
	var tr: = zb.zombie_data.trait_id
	if tr == "balloon_fly" and is_flying(zb):
		var fhp: = float(zb.trait_state.get("fly_hp", 0.0)) - maxf(hp_dmg, 24.0)
		zb.trait_state["fly_hp"] = fhp
		if fhp <= 0.0 or damage_type in ["burn", "electric", "ice"]:
			pop_balloon(zb, false)
	else:
		ZombieSiegeTraits.on_damaged(zb, tr, damage_type)
	ZombieDlcTraits.on_damaged(zb, hp_dmg, damage_type)
	TacticalItemCombat.on_zombie_hp_damaged(zb)


static func pop_balloon(zb: ZombieBase, blown_away: bool = false) -> void :
	if zb == null or not zb.is_active or not is_flying(zb):
		return
	zb.trait_state["flying"] = false
	Sfx.play("balloon_pop", 0.08, -2.0)
	if blown_away:
		zb.is_active = false
		var tw: = zb.create_tween().set_parallel(true)
		tw.tween_property(zb, "position:x", zb.position.x + 220.0, 0.42)
		tw.tween_property(zb, "modulate:a", 0.0, 0.42)
		tw.chain().tween_callback( func() -> void :
			if is_instance_valid(zb):
				ZombieSiegeTraits.emit_zombie_died(zb)
				zb.queue_free()
		)
		return
	zb.speed = 21.0 * zb.custom_speed_mult
	ZombieGadgetHelper.begin_balloon_pop(zb)
	var grid: = zb._get_grid_manager()
	if grid != null:
		var col: = clampi(int((zb.position.x - GridManager.GRID_START_X) / GridManager.CELL_SIZE.x), 0, GridManager.COLS - 1)
		if grid.get_terrain_at(zb.row, col) == TerrainRule.TerrainType.WATER:
			zb.take_damage(9999.0, "water")


static func strip_metal_tool(zb: ZombieBase) -> bool:
	if zb == null or zb.zombie_data == null or not zb.is_active:
		return false
	var tr: = zb.zombie_data.trait_id
	if tr == "pogo_bounce" and bool(zb.trait_state.get("has_pogo", false)):
		zb.trait_state["has_pogo"] = false
		zb.trait_state["vaulting"] = false
		zb.speed = 26.0 * zb.custom_speed_mult
		if zb.anim_sprite != null:
			zb.anim_sprite.position = zb._base_sprite_pos
			zb.anim_sprite.play(ZombieDamageVisuals.get_anim_name(zb, "walk_alt"))
		return true
	if tr == "digger_tunnel" and bool(zb.trait_state.get("has_pickaxe", false)):
		zb.trait_state["has_pickaxe"] = false
		if ZombieDiggerTraits.is_underground(zb):
			ZombieDiggerTraits.begin_emerge(zb, true)
		else:
			var cur_ph: = str(zb.trait_state.get("digger_phase", "surface_left"))
			ZombieDiggerTraits._play_digger_anim(zb, "emerge" if cur_ph == "emerge" else ("dizzy" if cur_ph == "dizzy" else ("eat" if zb.is_eating else "walk")))
		return true
	return false


static func on_armor_broken(zb: ZombieBase) -> bool:
	if zb == null or zb.zombie_data == null:
		return false
	var tr: = zb.zombie_data.trait_id
	if tr == "ladder_place":
		zb.trait_state["ladder_placed"] = true
		zb.speed = 21.0 * zb.custom_speed_mult
		ZombieDamageVisuals.play_preserve_progress(zb.anim_sprite, ZombieDamageVisuals.get_anim_name(zb, "eat_alt" if zb.is_eating else "walk_alt"))
		return true
	if tr == "bobsled_slide":
		ZombieGadgetHelper.remove_sled_sprite(zb)
		zb.speed = 21.0 * zb.custom_speed_mult
		ZombieDamageVisuals.play_preserve_progress(zb.anim_sprite, ZombieDamageVisuals.get_anim_name(zb, "eat" if zb.is_eating else "walk_alt"))
		return true
	return tr == "catapult_siege"


static func get_walk_anim(zb: ZombieBase) -> String:
	var tr: = zb.zombie_data.trait_id if zb.zombie_data != null else ""
	match tr:
		"balloon_fly": return "walk" if is_flying(zb) else "walk_alt"
		"ladder_place": return "walk_alt" if bool(zb.trait_state.get("ladder_placed", false)) else "walk"
		"pogo_bounce": return "walk" if bool(zb.trait_state.get("has_pogo", false)) else "walk_alt"
		"dolphin_leap":
			if not bool(zb.trait_state.get("has_dolphin", false)):
				return "walk_alt"
			if bool(zb.get_meta("_water_submerged", false)) and zb.anim_sprite != null and zb.anim_sprite.sprite_frames != null and zb.anim_sprite.sprite_frames.has_animation("swim"):
				return "swim"
			return "walk"
		"bobsled_slide": return "walk" if zb.current_armor_health > 0.0 else "walk_alt"
		"face_changer": return ZombieAcrobatTraits.get_mask_anim(zb, "walk")
		"tanghulu_throw": return ZombieGardenTanghulu.get_walk_anim(zb)
		_: return ZombieSiegeTraits.get_walk_anim(zb, tr)


static func get_eat_anim(zb: ZombieBase) -> String:
	if zb.zombie_data != null and zb.zombie_data.trait_id == "ladder_place" and bool(zb.trait_state.get("ladder_placed", false)):
		return "eat_alt"
	if zb.zombie_data != null and zb.zombie_data.trait_id == "digger_tunnel":
		return ZombieDiggerTraits.get_eat_anim(zb)
	if zb.zombie_data != null and zb.zombie_data.trait_id == "face_changer":
		return ZombieAcrobatTraits.get_mask_anim(zb, "eat")
	if zb.zombie_data != null and zb.zombie_data.trait_id == "tanghulu_throw":
		return ZombieGardenTanghulu.get_eat_anim(zb)
	return "eat"


static func on_before_bite(zb: ZombieBase, plant: Node) -> Variant:
	var tr: = zb.zombie_data.trait_id
	if tr == "balloon_fly" and is_flying(zb):
		var b_pd: = plant.get("plant_data") as PlantData
		var b_cell: = ZombieGadgetHelper.get_plant_cell(zb, plant)
		var main_p: Node = b_cell.current_plant if (b_cell != null and is_instance_valid(b_cell.current_plant) and bool(b_cell.current_plant.get("is_active"))) else null
		var main_pd: = main_p.get("plant_data") as PlantData if main_p != null else null
		var blk_id: = b_pd.plant_id if (b_pd != null and b_pd.plant_id in ["tall_nut", "giant_wallnut"]) else (main_pd.plant_id if (main_pd != null and main_pd.plant_id in ["tall_nut", "giant_wallnut"]) else "")
		if blk_id != "":
			pop_balloon(zb, false)
			if not zb.is_hidden_in_fog() and zb.get_parent() != null:
				FeedbackFX.spawn_hit_spark(zb.get_parent(), zb.position + Vector2(-12.0, -36.0), Color(1.0, 0.86, 0.34))
				FeedbackFX.shake_node(zb.get_parent(), 2.8, 0.14)
				ZombieSpecialTraits._spawn_tag_popup(zb, "巨坚果拦气球!" if blk_id == "giant_wallnut" else "高坚果拦气球!", Color(1.0, 0.86, 0.32))
		return true
	if tr == "pogo_bounce" and bool(zb.trait_state.get("has_pogo", false)):
		var pd: = plant.get("plant_data") as PlantData
		if pd != null and pd.plant_id in ["tall_nut", "giant_wallnut"]:
			zb.trait_state["has_pogo"] = false
			zb.speed = 26.0 * zb.custom_speed_mult
			if zb.anim_sprite != null: zb.anim_sprite.play(ZombieDamageVisuals.get_anim_name(zb, "walk_alt"))
			ZombieSpecialTraits._spawn_tag_popup(zb, "碰壁坠棒!", Color(1.0, 0.85, 0.3))
			return false
		ZombieGadgetHelper.start_vault(zb, plant.position.x - 54.0, 0.78, 56.0, "jump", "boing", false)
		return true
	if tr == "ladder_place" and zb.current_armor_health > 0.0 and not bool(zb.trait_state.get("ladder_placed", false)):
		var lpd: = plant.get("plant_data") as PlantData
		if ZombieGadgetHelper.is_defensive_ladder_target(lpd):
			var lcell: = ZombieGadgetHelper.get_plant_cell(zb, plant)
			if lcell == null or not ZombieGadgetHelper.is_cell_ladder_valid(lcell):
				ZombieGadgetHelper.place_ladder_on_cell(zb, plant)
				return true
	if tr == "dolphin_leap" and bool(zb.trait_state.get("has_dolphin", false)):
		var dpd: = plant.get("plant_data") as PlantData
		zb.trait_state["has_dolphin"] = false
		zb.speed = 21.0 * zb.custom_speed_mult
		if dpd != null and dpd.plant_id in ["tall_nut", "giant_wallnut"]:
			if zb.anim_sprite != null: zb.anim_sprite.play(ZombieDamageVisuals.get_anim_name(zb, "walk_alt"))
			ZombieSpecialTraits._spawn_tag_popup(zb, "高坚果拦豚!", Color(1.0, 0.85, 0.3))
			return false
		ZombieGadgetHelper.start_vault(zb, plant.position.x - 62.0, 0.56, 44.0, "jump", "dolphin_before_jumping")
		return true
	if tr == "bobsled_slide" and zb.current_armor_health > 0.0:
		var bpd: = plant.get("plant_data") as PlantData
		if bpd != null and bpd.plant_id == "spikeweed":
			zb.current_armor_health = 0.0;zb.armor_broken = true;on_armor_broken(zb);zb.take_damage(120.0, "spike")
			return true
	var siege_res: Variant = ZombieSiegeTraits.on_before_bite(zb, plant, tr)
	if siege_res != null:
		return siege_res
	if not (tr in ["ice_crusher", "catapult_siege", "gargantuar_smash", "digger_tunnel"]):
		var cell: = ZombieGadgetHelper.get_plant_cell(zb, plant)
		if cell != null and ZombieGadgetHelper.is_cell_ladder_valid(cell):
			var cid: = cell.get_instance_id()
			var climbed: Array = zb.trait_state.get("climbed_cells", []) as Array
			if not (cid in climbed):
				climbed.append(cid);zb.trait_state["climbed_cells"] = climbed
				ZombieGadgetHelper.start_vault(zb, plant.position.x - 54.0, 0.32, 34.0, "", "", false)
				return true
	return ZombieDlcTraits.on_before_bite(zb, plant)


static func process_state(zb: ZombieBase, delta: float) -> Variant:
	var tr: = zb.zombie_data.trait_id
	if tr == "balloon_fly":
		if ZombieGadgetHelper.tick_balloon_pop(zb, delta):
			return true
		if is_flying(zb) and zb.anim_sprite != null:
			var bt: = float(zb.trait_state.get("bob_t", 0.0)) + delta * 3.4
			zb.trait_state["bob_t"] = bt
			zb.anim_sprite.position.y = zb._base_sprite_pos.y - 26.0 + sin(bt) * 5.0
		return false
	if float(zb.trait_state.get("place_ladder_t", 0.0)) > 0.0:
		var lt: = float(zb.trait_state["place_ladder_t"]) - delta
		zb.trait_state["place_ladder_t"] = lt
		if lt <= 0.0 and zb.anim_sprite != null: zb.anim_sprite.play(ZombieDamageVisuals.get_anim_name(zb, "walk_alt"))
		return true
	if tr == "dolphin_leap":
		var on_w: = ZombieGadgetHelper.is_on_water_or_puddle(zb)
		var has_d: = bool(zb.trait_state.get("has_dolphin", false))
		zb.speed_factors.set_factor("dolphin_water", 3.1 if (on_w and has_d) else 1.0)
		if has_d and not zb.is_eating and not bool(zb.trait_state.get("vaulting", false)) and zb.anim_sprite != null and zb.anim_sprite.sprite_frames != null:
			var want: = "swim" if (bool(zb.get_meta("_water_submerged", false)) and zb.anim_sprite.sprite_frames.has_animation("swim")) else "walk"
			if zb.anim_sprite.animation != want:
				zb.anim_sprite.play(want)
	elif tr == "bobsled_slide":
		ZombieGadgetHelper.sync_bobsled_sled(zb)
	elif tr == "pogo_bounce" and bool(zb.trait_state.get("has_pogo", false)) and not bool(zb.trait_state.get("vaulting", false)) and zb.anim_sprite != null:
		var ht: = float(zb.trait_state.get("hop_t", 0.0)) + delta * 5.0
		zb.trait_state["hop_t"] = ht
		zb.anim_sprite.position.y = zb._base_sprite_pos.y - absf(sin(ht)) * 10.0
	var dlc_state: Variant = ZombieDlcTraits.process_state(zb, delta)
	if dlc_state != null:
		return dlc_state
	return ZombieSiegeTraits.process_state(zb, delta, tr)


static func adjust_slow_amount(zb: ZombieBase, amount: float) -> Variant:
	var tr: = zb.zombie_data.trait_id
	if tr in ["catapult_siege", "dr_zomboss"]: return 0.0
	if tr == "gargantuar_smash": return amount * 0.5
	if tr == "ladder_place" and zb.current_armor_health > 0.0 and not (zb._last_damage_type in ["lob", "fume"]): return 0.0
	if tr == "bobsled_slide" and zb.current_armor_health > 0.0 and ZombieGadgetHelper.is_on_ice(zb): return 0.0
	return ZombieDlcTraits.adjust_slow_amount(zb, amount)
