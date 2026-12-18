extends RefCounted
class_name TravelBoardRestore

## 跨关草坪阵容安全恢复（绕过紫卡升级前置、屏蔽种植副作用、剥离园艺临时状态、零 Autoload 静态引用）

const SLOT_PRIORITY := {"carrier": 0, "main": 1, "shell": 2}


static func restore(gm: Node, rd: Node, snapshot: Array, dr: Node) -> Dictionary:
	var result := {"restored": 0, "relocated": [] as Array[Dictionary], "skipped_cap": 0}
	if gm == null or gm.get("grid_manager") == null or dr == null or snapshot.is_empty():
		return result
	var grid := gm.get("grid_manager") as Node
	var sorted: Array[Dictionary] = []
	for item in snapshot:
		if item is Dictionary:
			sorted.append((item as Dictionary).duplicate(true))
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(SLOT_PRIORITY.get(str(a.get("slot", "main")), 1)) < int(SLOT_PRIORITY.get(str(b.get("slot", "main")), 1))
	)
	var deck_map := _build_deck_map(rd)
	var reloc: Array[Dictionary] = []
	for raw_e in sorted:
		var entry := sync_entry_with_deck(raw_e, deck_map)
		var pid := str(entry.get("plant_id", ""))
		var pd := dr.call("get_plant", pid) as PlantData
		if pd == null:
			continue
		var r := int(entry.get("row", 0))
		var c := int(entry.get("col", 0))
		var slot := str(entry.get("slot", "main"))
		var cell := grid.call("get_cell", r, c) as Node if grid.has_method("get_cell") else null
		if not can_place_restored(cell, pd, slot):
			reloc.append(entry)
			continue
		var cap_chk := BrainTraitService.can_place_more_plants(gm, pd)
		if not bool(cap_chk.get("ok", true)):
			result["skipped_cap"] = int(result["skipped_cap"]) + 1
			continue
		if place_single_entry(gm, rd, entry, r, c, dr) != null:
			result["restored"] = int(result["restored"]) + 1
		else:
			reloc.append(entry)
	result["relocated"] = reloc
	return result


static func can_place_restored(cell: Node, pd: PlantData, slot: String = "main") -> bool:
	if cell == null or pd == null:
		return false
	var terrain := int(cell.get("terrain_type"))
	if terrain == TerrainRule.TerrainType.GRAVE:
		return false
	if slot == "carrier" or CarrierHelper.is_carrier_data(pd):
		if bool(cell.call("has_carrier")):
			return false
		if pd.plant_id == "lily_pad":
			return not (terrain in [TerrainRule.TerrainType.GRAVE, TerrainRule.TerrainType.LAVA_TILE])
		if pd.plant_id == "flower_pot":
			return terrain != TerrainRule.TerrainType.WATER and terrain != TerrainRule.TerrainType.GRAVE
		return false
	if slot == "shell" or CellSlotHelper.is_shell_data(pd):
		if bool(cell.call("has_shell")):
			return false
		if terrain == TerrainRule.TerrainType.WATER:
			return str(cell.call("get_carrier_id")) == "lily_pad" or ("aquatic" in pd.tags)
		return true
	if CellSlotHelper.is_upgrade_card(pd):
		if bool(cell.get("is_occupied")):
			return false
		if terrain == TerrainRule.TerrainType.WATER:
			return str(cell.call("get_carrier_id")) == "lily_pad" or ("aquatic" in pd.tags)
		return true
	return CarrierHelper.can_place_in_cell(cell, pd)


static func place_single_entry(gm: Node, rd: Node, raw_entry: Dictionary, row: int, col: int, dr: Node) -> Node:
	if gm == null or gm.get("grid_manager") == null or dr == null:
		return null
	var entry := sync_entry_with_deck(raw_entry, _build_deck_map(rd))
	var pid := str(entry.get("plant_id", ""))
	var pd := dr.call("get_plant", pid) as PlantData
	var grid := gm.get("grid_manager") as Node
	var cell := grid.call("get_cell", row, col) as Node if grid.has_method("get_cell") else null
	if pd == null or cell == null:
		return null
	var scene_path := "res://scenes/plants/%s.tscn" % pid
	if not ResourceLoader.exists(scene_path):
		return null
	var ps := load(scene_path) as PackedScene
	if ps == null:
		return null
	var plant := ps.instantiate() as PlantBase
	if plant == null:
		return null
	plant.is_imitater_copy = bool(entry.get("is_imitater", false))
	plant.imitater_bonus_mult = maxf(1.0, float(entry.get("imitater_bonus", 1.0)))
	plant.inscription = str(entry.get("inscription", ""))
	plant.set_meta("restored_travel_plant", true)
	plant.setup(pd, int(entry.get("star", 1)), int(cell.get("terrain_type")), int(entry.get("exp", 0)))
	var slot := str(entry.get("slot", "main"))
	if slot == "carrier" or CarrierHelper.is_carrier_data(pd):
		cell.call("place_carrier", plant)
	elif slot == "shell" or CellSlotHelper.is_shell_data(pd):
		cell.call("place_shell", plant)
	else:
		cell.call("place_plant", plant)
	gm.add_child(plant)
	_apply_post_spawn_state(plant, entry)
	return plant


static func _apply_post_spawn_state(plant: PlantBase, entry: Dictionary) -> void:
	if plant == null:
		return
	var hp_ratio := clampf(float(entry.get("hp_ratio", 1.0)), 0.05, 1.0)
	plant.max_effective_health = plant.get_effective_stat("max_health")
	plant.current_health = clampf(plant.max_effective_health * hp_ratio, 1.0, plant.max_effective_health)
	plant.eco_status = ""
	plant.eco_cold_exposure = 0.0
	for mk in ["_zen_water_t", "_zen_fert_t", "_zen_cleanse_t", "want_fert", "_zen_need_kind", "absorbed_dmg", "last_moved_ms", "oc_until_ms"]:
		if plant.has_meta(mk):
			plant.remove_meta(mk)
	plant._update_health_bar()
	plant.refresh_damage_visuals()
	var st: Dictionary = entry.get("state", {}) as Dictionary if entry.get("state") is Dictionary else {}
	var pid := plant.plant_data.plant_id if plant.plant_data else ""
	if pid == "sun_shroom" and bool(st.get("is_grown", false)):
		plant.set("is_grown", true)
		plant.set("grow_timer", 0.0)
		if plant.anim_sprite != null and plant.anim_sprite.sprite_frames != null and plant.anim_sprite.sprite_frames.has_animation("big"):
			plant.anim_sprite.play("big")
	elif pid == "lily_pad" and st.has("carrier_shield_hp"):
		plant.set("carrier_shield_hp", maxf(0.0, float(st["carrier_shield_hp"])))
	elif pid == "sea_shroom" and st.has("dehydrate_timer"):
		plant.set("dehydrate_timer", float(st["dehydrate_timer"]))
	elif pid == "chomper" and st.has("is_chewing"):
		plant.set("is_chewing", bool(st["is_chewing"]))
		plant.set("chew_timer", maxf(0.0, float(st.get("chew_timer", 0.0))))
	elif pid == "magnet_shroom" and st.has("held_count"):
		plant.set("held_count", int(st["held_count"]))
		plant.set("digest_timer", maxf(0.0, float(st.get("digest_timer", 0.0))))


static func _build_deck_map(rd: Node) -> Dictionary:
	var out: Dictionary = {}
	if rd == null or not (rd.get("deck") is Array):
		return out
	for sv in (rd.get("deck") as Array):
		var ns := PlantGrowthService.normalize_slot(sv as Dictionary)
		out[str(ns["plant_id"])] = ns
	return out


static func sync_entry_with_deck(raw_entry: Dictionary, deck_map: Dictionary) -> Dictionary:
	var d := raw_entry.duplicate(true)
	var pid := str(d.get("plant_id", ""))
	if deck_map.has(pid):
		var ds: Dictionary = deck_map[pid] as Dictionary
		var d_star := int(ds.get("star", 1))
		var s_star := int(d.get("star", 1))
		if d_star > s_star:
			d["star"] = d_star
			d["exp"] = int(ds.get("exp", 0))
		if str(d.get("inscription", "")) == "" and str(ds.get("inscription", "")) != "":
			d["inscription"] = str(ds["inscription"])
	return d
