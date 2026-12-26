extends RefCounted
class_name SecretSeedParty

## 彩蛋②：草坪周年派对（05052009 / CRAZYDAVE，零 Autoload 静态引用）
## 6格高稀商店+免费刷新、雪人2x/3x/4x倍率、礼仪金盏花护送(+20G)、每幕随机派对惊喜与迪斯科客串。

const BOONS := [
	{"id": "dave_treat", "title": "戴夫请客", "desc": "下一次商店任选 1 件商品免费（0G）"},
	{"id": "crazy_sale", "title": "疯狂打折", "desc": "本幕商店额外免费刷新 +1 且全场 8 折"},
	{"id": "sun_rain", "title": "阳光雨", "desc": "本幕战斗天降阳光频率大幅提升"},
	{"id": "team_levelup", "title": "全员升级", "desc": "随机 3 株已有植物立刻获得 +1 成长经验"},
	{"id": "mystery_gift", "title": "神秘礼盒", "desc": "立刻获赠 1 件未拥有的高品质饰品"},
	{"id": "birthday_wish", "title": "生日愿望", "desc": "下次商店保底刷新 1 件稀世/核心饰品"},
]

const SURVIVE_BONUS_GOLD := 20


static func get_boon_info(boon_id: String) -> Dictionary:
	for b in BOONS:
		var d := b as Dictionary
		if str(d["id"]) == boon_id:
			return d.duplicate(true)
	return {}


static func on_act_enter(rd: Node, act_idx: int) -> Dictionary:
	if rd == null:
		return {}
	var st := SecretSeedService.get_state(rd)
	if st.is_empty():
		return {}
	var rng := RunRngService.derive_rng(int(rd.get("run_seed")), "party_boon", act_idx, 0, 0)
	var boon := (BOONS[rng.randi() % BOONS.size()] as Dictionary).duplicate(true)
	var bid := str(boon["id"])
	st["party_boon"] = bid
	st["party_free_used"] = false
	RunModifierHelper.set_mod(rd, SecretSeedService.STATE_KEY, st)
	if bid == "team_levelup":
		_apply_team_levelup(rd, rng)
	elif bid == "mystery_gift":
		_grant_mystery_gift(rd, rng)
	elif bid == "birthday_wish":
		RunModifierHelper.set_mod(rd, "coronation_rare_guaranteed", true)
	if rd.has_method("record_buff_acquired"):
		rd.call("record_buff_acquired", "派对·" + str(boon["title"]), str(boon["desc"]), "secret_seed")
	return boon


static func _apply_team_levelup(rd: Node, rng: RandomNumberGenerator) -> void:
	var deck_v: Variant = rd.get("deck")
	if not (deck_v is Array) or (deck_v as Array).is_empty():
		return
	var idxs: Array[int] = []
	for i in range((deck_v as Array).size()):
		idxs.append(i)
	RunRngService.shuffle_array(idxs, rng)
	var cnt := mini(3, idxs.size())
	for k in range(cnt):
		var slot := (deck_v as Array)[idxs[k]] as Dictionary
		var pid := str(slot.get("plant_id", ""))
		if pid != "" and rd.has_method("add_plant_card"):
			rd.call("add_plant_card", pid, 1, false)


static func _grant_mystery_gift(rd: Node, rng: RandomNumberGenerator) -> void:
	var ml := Engine.get_main_loop() as SceneTree
	var dr := ml.root.get_node_or_null("DataRegistry") if ml != null else null
	if dr == null:
		return
	var owned_v: Variant = rd.get("owned_items")
	var owned: Array = owned_v as Array if owned_v is Array else []
	var cands: Array[ItemData] = []
	for it_v in (dr.call("get_all_items") as Array):
		var it := it_v as ItemData
		if it != null and it.rarity in ["epic", "legend"] and not (it.item_id in owned) and PostBattleLootHelper.can_offer_item(it, owned):
			cands.append(it)
	if cands.is_empty():
		for it_v in (dr.call("get_all_items") as Array):
			var it := it_v as ItemData
			if it != null and it.rarity == "rare" and not (it.item_id in owned) and PostBattleLootHelper.can_offer_item(it, owned):
				cands.append(it)
	if not cands.is_empty() and rd.has_method("acquire_item"):
		rd.call("acquire_item", cands[rng.randi() % cands.size()])


static func is_dave_treat_ready(rd: Node) -> bool:
	var st := SecretSeedService.get_state(rd)
	return SecretSeedService.has_rule("party_time", rd) and str(st.get("party_boon", "")) == "dave_treat" and not bool(st.get("party_free_used", false))


static func consume_dave_treat(rd: Node) -> bool:
	if not is_dave_treat_ready(rd):
		return false
	var st := SecretSeedService.get_state(rd)
	st["party_free_used"] = true
	RunModifierHelper.set_mod(rd, SecretSeedService.STATE_KEY, st)
	return true


static func get_shop_discount_mult(rd: Node) -> float:
	if not SecretSeedService.has_rule("party_time", rd):
		return 1.0
	var m := 1.0
	if str(SecretSeedService.get_state(rd).get("party_boon", "")) == "crazy_sale":
		m *= 0.80
	if SecretSeedService.has_upgrade("party_super_shop", rd):
		m *= 0.90
	return m


static func get_sky_sun_interval_mult(rd: Node) -> float:
	if SecretSeedService.has_rule("party_time", rd) and str(SecretSeedService.get_state(rd).get("party_boon", "")) == "sun_rain":
		return 0.52
	return 1.0


static func spawn_party_marigold(gm: Node) -> Node:
	if gm == null or not SecretSeedService.has_rule("party_time"):
		return null
	var grid := gm.get("grid_manager") as GridManager
	if grid == null:
		return null
	var ml := Engine.get_main_loop() as SceneTree
	var dr := ml.root.get_node_or_null("DataRegistry") if ml != null else null
	var pd: PlantData = dr.call("get_plant", "marigold") as PlantData if dr != null else null
	var sc := load("res://scenes/plants/marigold.tscn") as PackedScene
	if pd == null or sc == null:
		return null
	var chosen := Vector2i(-1, -1)
	for col in [0, 1, 2]:
		for row in [2, 1, 3, 0, 4]:
			var cell := grid.get_cell(row, col)
			if cell != null and not cell.is_occupied and cell.terrain_type != TerrainRule.TerrainType.GRAVE:
				chosen = Vector2i(col, row)
				break
		if chosen.x >= 0:
			break
	if chosen.x < 0:
		return null
	var target_cell := grid.get_cell(chosen.y, chosen.x)
	if target_cell != null and target_cell.terrain_type == TerrainRule.TerrainType.WATER and not target_cell.has_carrier():
		SecretSeedWaterworld.place_free_lily(gm, chosen.y, chosen.x)
	var p := sc.instantiate() as PlantBase
	p.set_meta("party_marigold", true)
	p.set_meta("free_event_plant", true)
	p.grid_pos = chosen
	p.position = grid.grid_to_world(chosen.y, chosen.x)
	p.setup(pd, 1, target_cell.terrain_type if target_cell != null else TerrainRule.TerrainType.GRASS, 0)
	gm.add_child(p)
	grid.place_plant(p, chosen.y, chosen.x)
	if p.anim_sprite != null:
		p.tint_comp.set_factor("party_ribbon", Color(1.08, 1.04, 0.94), p.anim_sprite)
	SecretSeedVisuals.attach_party_marigold_bow(p)
	return p


static func on_zombie_spawned(zb: ZombieBase) -> void:
	if zb == null or zb.zombie_data == null or zb.is_boss or not SecretSeedService.has_rule("party_time"):
		return
	if zb.zombie_data.zombie_id in ["basic", "flag", "cone"]:
		SecretSeedVisuals.attach_party_hat(zb)


static func is_party_marigold(plant: Node) -> bool:
	return plant != null and is_instance_valid(plant) and bool(plant.get_meta("party_marigold", false))


static func on_battle_victory(gm: Node, rd: Node) -> int:
	if gm == null or rd == null or not SecretSeedService.has_rule("party_time", rd):
		return 0
	var grid := gm.get("grid_manager") as GridManager
	if grid == null:
		return 0
	var alive := false
	for pv in grid.get_all_plants():
		var p := pv as Node
		if is_party_marigold(p) and bool(p.get("is_active")):
			alive = true
			break
	if not alive:
		return 0
	if rd.has_method("add_gold"):
		rd.call("add_gold", SURVIVE_BONUS_GOLD)
	var hud := gm.get("hud") as Node
	if hud != null and hud.has_method("show_toast"):
		hud.call("show_toast", "礼仪金盏花平安谢幕 +%dG！" % SURVIVE_BONUS_GOLD, Color(1.0, 0.88, 0.30))
	return SURVIVE_BONUS_GOLD


static func inject_disco_guest(node: MapNode, rng: RandomNumberGenerator, act_index: int) -> void:
	if node == null or rng == null or not SecretSeedService.has_rule("party_time"):
		return
	if node.node_type == MapNode.NodeType.BOSS:
		return
	if act_index == 1 and node.col < 3:
		return
	if rng.randf() < (0.45 if act_index == 1 else 0.70):
		node.spawn_entries.append({"id": "disco_dancing", "golden": false, "party_guest": true})


static func get_map_weight_bias(rd: Node) -> float:
	return 1.8 if SecretSeedService.has_rule("party_time", rd) else 1.0
