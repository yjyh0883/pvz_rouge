extends RefCounted
class_name CellSlotHelper



enum Slot{CARRIER, MAIN, SHELL, OVERLAY}


static func resolve_slot(pd: PlantData) -> int:
	if pd == null:
		return Slot.MAIN
	match pd.cell_slot:
		"carrier":
			return Slot.CARRIER
		"shell":
			return Slot.SHELL
		"overlay":
			return Slot.OVERLAY
		_:
			if CarrierHelper.is_carrier_data(pd):
				return Slot.CARRIER
			return Slot.MAIN


static func is_shell_data(pd: PlantData) -> bool:
	return pd != null and pd.cell_slot == "shell"


static func is_shell_plant(p: Node) -> bool:
	if p == null or not is_instance_valid(p):
		return false
	return is_shell_data(p.get("plant_data") as PlantData)


static func is_upgrade_card(pd: PlantData) -> bool:
	return pd != null and pd.upgrade_from != ""


static func terrain_to_mask_bit(terrain: int) -> int:
	return 1 << clampi(terrain, 0, 6)


static func get_upgrade_target(cell: Node, from_id: String) -> Node:
	if cell == null or from_id == "":
		return null
	for prop: String in ["current_plant", "shell_plant", "carrier_plant"]:
		var p: = cell.get(prop) as Node
		if p != null and is_instance_valid(p) and bool(p.get("is_active")) and not EnvAdaptItemEffects.is_temp_carrier(p):
			var pd: = p.get("plant_data") as PlantData
			if pd != null and pd.plant_id == from_id:
				return p
	return null


static func can_place_in_cell(cell: Node, pd: PlantData = null) -> bool:
	if EarlyBossCombat.blocks_plant(cell,pd) or CraterService.has_crater(cell) or BossCrackTileService.blocks_plant(cell, pd): return false
	if cell == null:
		return false
	var terrain: int = int(cell.get("terrain_type"))
	if pd != null and pd.plant_id == "grave_buster" and terrain == TerrainRule.TerrainType.GRAVE:
		return not bool(cell.get("is_occupied"))
	if not bool(cell.get("is_available")):
		return false
	if pd == null:
		return not bool(cell.get("is_occupied"))
	if pd.cell_slot == "overlay":
		return terrain != TerrainRule.TerrainType.GRAVE and bool(cell.get("is_occupied"))
	if terrain == TerrainRule.TerrainType.GRAVE and not is_upgrade_card(pd):
		return false
	if ZombiePansidongFx.is_cell_webbed(cell) and not (pd.plant_id in ["cherry_bomb", "jalapeno", "doom_shroom", "blover"]):
		return false

	if is_upgrade_card(pd):
		return get_upgrade_target(cell, pd.upgrade_from) != null

	var has_car: bool = bool(cell.call("has_carrier"))
	var car_id: String = str(cell.call("get_carrier_id"))
	var on_roof: bool = RoofLayoutHelper.is_roof_active(cell.get_parent())
	if is_shell_data(pd):
		if bool(cell.call("has_shell")) or PlantData.node_occupies_multiple_cells(cell.get("current_plant") as Node):
			return false
		if terrain == TerrainRule.TerrainType.WATER:
			return car_id == "lily_pad" or ("aquatic" in pd.tags)
		if on_roof:
			return car_id == "flower_pot"
		return true

	if pd.terrain_mask != 0:
		var bit: = terrain_to_mask_bit(terrain)
		var mask_ok: = (pd.terrain_mask & bit) != 0 or (has_car and (pd.terrain_mask & 128) != 0)
		if not mask_ok:
			return false
		if on_roof and terrain != TerrainRule.TerrainType.WATER and pd.plant_id != "flower_pot" and car_id != "flower_pot":
			return false
		var slot: = resolve_slot(pd)
		if slot == Slot.CARRIER:
			return not has_car
		return not bool(cell.get("is_occupied"))

	return CarrierHelper.can_place_in_cell(cell, pd)


static func get_bite_target(cell: Node) -> Node:
	if cell == null:
		return null
	var sh: = cell.get("shell_plant") as Node
	if sh != null and is_instance_valid(sh) and bool(sh.get("is_active")):
		return sh
	var main: = cell.get("current_plant") as Node
	if main != null and is_instance_valid(main) and bool(main.get("is_active")):
		return main
	var car: = cell.get("carrier_plant") as Node
	if car != null and is_instance_valid(car) and bool(car.get("is_active")):
		return car
	return null


static func get_shovel_target(cell: Node) -> Node:
	if cell == null:
		return null
	var main: = cell.get("current_plant") as Node
	if main != null and is_instance_valid(main):
		return main
	var sh: = cell.get("shell_plant") as Node
	if sh != null and is_instance_valid(sh):
		return sh
	var car: = cell.get("carrier_plant") as Node
	if car != null and is_instance_valid(car):
		return car
	return null


static func get_placement_reject_reason(cell: Node, pd: PlantData) -> String:
	if CraterService.has_crater(cell): return "弹坑尚未恢复！"
	if BossCrackTileService.blocks_plant(cell, pd): return "地裂尚未平复！"
	if EarlyBossCombat.blocks_plant(cell,pd): return "冰辙尚未融化"
	if cell == null or pd == null:
		return "该地形无法种植！"
	if int(cell.get("terrain_type")) == TerrainRule.TerrainType.GRAVE:
		return "墓碑格无法种植！"
	if is_upgrade_card(pd):
		var ml: = Engine.get_main_loop() as SceneTree
		var dr: = ml.root.get_node_or_null("DataRegistry") if ml else null
		var bpd: = dr.call("get_plant", pd.upgrade_from) as PlantData if (dr != null and dr.has_method("get_plant")) else null
		return "需要先种植 %s 才能升级！" % (bpd.plant_name if bpd != null else pd.upgrade_from)
	if is_shell_data(pd):
		if PlantData.node_occupies_multiple_cells(cell.get("current_plant") as Node):
			return "大型植物无法套壳！"
		if bool(cell.call("has_shell")):
			return "该格已有护盾壳！"
		return "屋顶需先放置花盆才能放壳！" if RoofLayoutHelper.is_roof_active(cell.get_parent()) else "水域需先铺睡莲才能放壳！"
	if CarrierHelper.is_carrier_data(pd):
		return "屋顶无法直接放置睡莲！" if (pd.plant_id == "lily_pad" and RoofLayoutHelper.is_roof_active(cell.get_parent())) else "该格已有载体或不可托举！"
	if bool(cell.get("is_occupied")):
		return "该格已有植物！"
	if RoofLayoutHelper.is_roof_active(cell.get_parent()) and str(cell.call("get_carrier_id")) != "flower_pot":
		return "屋顶需先放置花盆才能种植！"
	return "该地形无法种植！"


static func get_shell_stat_mult(plant: Node, stat: String) -> float:
	if plant == null or not plant.is_inside_tree() or stat != "attack_cooldown" or is_shell_plant(plant):
		return 1.0
	var grid: = plant.get_tree().get_first_node_in_group("grid_manager")
	if grid == null or not grid.has_method("get_cell"):
		return 1.0
	var gp: Vector2i = plant.get("grid_pos") as Vector2i
	var cell: = grid.call("get_cell", gp.y, gp.x) as Node
	if cell == null or not bool(cell.call("has_shell")):
		return 1.0
	var sh: = cell.get("shell_plant") as Node
	var sh_pd: = sh.get("plant_data") as PlantData if (sh != null and is_instance_valid(sh)) else null
	if sh_pd != null and sh_pd.plant_id == "pumpkin" and int(sh.get("star_level")) >= 3:
		return 1.0 / 1.12
	return 1.0


static func get_hover_hint(grid: Node, gpos: Vector2i, pd: PlantData) -> String:
	if grid == null or pd == null or not grid.has_method("get_cell"):
		return ""
	var cell: = grid.call("get_cell", gpos.y, gpos.x) as Node
	if cell == null:
		return ""
	if BossCrackTileService.blocks_plant(cell, pd):
		return BossCrackTileService.get_hover_text(cell, pd)
	if CarrierHelper.is_under_lift_hover(grid, gpos, pd):
		return "↑套底托举"
	if is_upgrade_card(pd) and get_upgrade_target(cell, pd.upgrade_from) != null:
		return "↑紫卡进化"
	if is_shell_data(pd) and not bool(cell.call("has_shell")) and bool(cell.get("is_occupied")):
		return "套壳护盾"
	return ""
