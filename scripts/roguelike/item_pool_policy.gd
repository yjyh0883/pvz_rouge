extends RefCounted
class_name ItemPoolPolicy

## 饰品池分层（Common 填充饰品 & shop_only 商店专属池）与填充饰品效果汇总（零 Autoload 静态引用）

const FILLER_ITEM_IDS: Array[String] = [
	"filler_spare_sod",
	"filler_coin_jar",
	"filler_lucky_petal",
	"filler_toolkit_spare",
	"filler_piggy_bank",
	"filler_sun_can",
	"filler_fertilizer_bag",
	"filler_warm_gloves",
]

const UNIQUE_FILLER_IDS: Array[String] = [
	"filler_coin_jar",
	"filler_toolkit_spare",
	"filler_piggy_bank",
	"filler_warm_gloves",
]

const SHOP_ONLY_ITEM_IDS: Array[String] = [
	"dave_taco",
	"dave_toolbox",
	"garden_rake",
	"gold_watering_can",
	"brain_magnet",
	"zen_wheelbarrow",
	"living_trowel",
	"bugle_pocketwatch",
	"filler_piggy_bank",
]

const INTEREST_ITEM_STEP: int = 50
const INTEREST_ITEM_RATE: int = 5
const INTEREST_ITEM_CAP: int = 15


static func is_filler(item_id: String) -> bool:
	return item_id in FILLER_ITEM_IDS


static func is_unique_filler(item_id: String) -> bool:
	return item_id in UNIQUE_FILLER_IDS


static func is_shop_only(item_id: String) -> bool:
	return item_id in SHOP_ONLY_ITEM_IDS


static func is_shop_only_item(it: ItemData) -> bool:
	return it != null and (it.shop_only or is_shop_only(it.item_id))


static func can_offer_in_shop(item_id: String) -> bool:
	return item_id != "filler_coin_jar"


static func can_drop_outside_shop(item_id: String) -> bool:
	return not is_shop_only(item_id)


static func is_allowed_in_rarity_pool(it: ItemData, target_rarity: String) -> bool:
	if it == null:
		return false
	if is_filler(it.item_id) and target_rarity in ["epic", "legend", "boss"]:
		return false
	return true


static func _has(rd: Node, item_id: String) -> bool:
	if rd == null:
		var ml: SceneTree = Engine.get_main_loop() as SceneTree
		rd = ml.root.get_node_or_null("RunData") if (ml != null and ml.root != null) else null
	if rd == null:
		return false
	var items: Variant = rd.get("owned_items")
	return (items is Array) and (item_id in (items as Array))


static func _count(rd: Node, item_id: String) -> int:
	if rd == null:
		var ml: SceneTree = Engine.get_main_loop() as SceneTree
		rd = ml.root.get_node_or_null("RunData") if (ml != null and ml.root != null) else null
	if rd == null:
		return 0
	var items: Variant = rd.get("owned_items")
	if not (items is Array):
		return 0
	var c: int = 0
	for ov: Variant in (items as Array):
		if str(ov) == item_id:
			c += 1
	return c


static func apply_on_acquire(rd: Node, item_id: String) -> void:
	if rd == null:
		return
	if item_id == "filler_spare_sod" or VitalityItemEffects.is_vitality_item(item_id) or VitalityEconomyService.is_expansion_vitality_item(item_id):
		VitalityItemEffects.apply_on_acquire(rd, item_id)
		return
	match item_id:
		"filler_coin_jar":
			if rd.has_method("add_gold"):
				rd.call("add_gold", 80)
		"filler_toolkit_spare":
			var rows: Variant = rd.get("damaged_mower_rows")
			if rows is Array:
				(rows as Array).clear()


static func get_battle_bonus_gold(rd: Node = null) -> int:
	return _count(rd, "filler_lucky_petal") * 12


static func get_mower_discount(rd: Node = null) -> int:
	return 10 if _has(rd, "filler_toolkit_spare") else 0


static func get_start_sun_bonus(rd: Node = null) -> int:
	return _count(rd, "filler_sun_can") * 45


static func get_card_acquire_gold(rd: Node = null) -> int:
	return _count(rd, "filler_fertilizer_bag") * 10


static func has_interest_item(rd: Node = null) -> bool:
	return _has(rd, "filler_piggy_bank")


static func get_interest_cap_bonus(rd: Node = null) -> int:
	return INTEREST_ITEM_CAP if has_interest_item(rd) else 0


static func has_warm_gloves(rd: Node = null) -> bool:
	return _has(rd, "filler_warm_gloves")


static func on_battle_start(gm: Node, rd: Node = null) -> bool:
	if gm == null or IZombieMode.is_active() or not has_warm_gloves(rd):
		return false
	var grid: Node = gm.get("grid_manager") as Node
	var ml: SceneTree = Engine.get_main_loop() as SceneTree
	var dr: Node = ml.root.get_node_or_null("DataRegistry") if (ml != null and ml.root != null) else null
	if grid == null or dr == null or not grid.has_method("get_cell"):
		return false
	var rows: Array[int] = [2, 1, 3, 0, 4]
	var cols: Array[int] = [1, 2, 3, 0, 4]
	var pick_gp: Vector2i = Vector2i(-1, -1)
	var pick_cid: String = ""
	for pass_i: int in range(3):
		for rr: int in rows:
			for cc: int in cols:
				var cell: Node = grid.call("get_cell", rr, cc) as Node
				if cell == null or not bool(cell.get("is_available")) or bool(cell.call("has_carrier")):
					continue
				var t: int = int(cell.get("terrain_type"))
				if t == TerrainRule.TerrainType.GRAVE:
					continue
				if pass_i == 0 and t == TerrainRule.TerrainType.WATER:
					pick_gp = Vector2i(cc, rr); pick_cid = "lily_pad"; break
				elif pass_i == 1 and t == TerrainRule.TerrainType.LAVA_TILE:
					pick_gp = Vector2i(cc, rr); pick_cid = "flower_pot"; break
				elif pass_i == 2:
					var fp_pd: PlantData = dr.call("get_plant", "flower_pot") as PlantData
					if fp_pd != null and CarrierHelper.can_place_in_cell(cell, fp_pd):
						pick_gp = Vector2i(cc, rr); pick_cid = "flower_pot"; break
			if pick_cid != "":
				break
		if pick_cid != "":
			break
	if pick_cid == "":
		return false
	var pd: PlantData = dr.call("get_plant", pick_cid) as PlantData
	var sc_path: String = "res://scenes/plants/%s.tscn" % pick_cid
	var ps: PackedScene = load(sc_path) as PackedScene if ResourceLoader.exists(sc_path) else null
	if pd == null or ps == null:
		return false
	var target_cell: Node = grid.call("get_cell", pick_gp.y, pick_gp.x) as Node
	var plant: Node2D = ps.instantiate() as Node2D
	plant.call("setup", pd, 1, int(target_cell.get("terrain_type")) if target_cell != null else 0, 0)
	if not bool(grid.call("place_plant", plant, pick_gp.y, pick_gp.x)):
		plant.queue_free()
		return false
	gm.add_child(plant)
	return true


static func is_offensive_plant(pd: PlantData) -> bool:
	if pd == null:
		return false
	if pd.plant_id in ["blover", "ice_shroom", "torchwood", "plantern", "umbrella_leaf", "magnet_shroom", "garlic", "tangle_kelp"]:
		return false
	if pd.plant_type == "attacker" or pd.plant_type == "trap":
		return true
	return pd.plant_type == "bomber" and (("bomber" in pd.tags) or pd.attack_damage > 0.0)
