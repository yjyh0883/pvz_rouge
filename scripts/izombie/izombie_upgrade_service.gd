extends RefCounted
class_name IZombieUpgradeService

## 「我是僵尸」V2-A 僵尸兵营 ★1→★2 精锐升阶与商店刷新服务（零 Autoload 静态引用）

static var upgraded_cards: Array[String] = []
static var shop_reroll_count: int = 0


static func reset_run() -> void:
	upgraded_cards.clear()
	shop_reroll_count = 0


static func reset_stage() -> void:
	shop_reroll_count = 0


static func is_upgraded(zid: String) -> bool:
	return zid in upgraded_cards


static func get_upgrade_price(zid: String) -> int:
	var base: int = IZombieRogueCatalog.get_base_cost(zid)
	if base <= 75:
		return 90
	if base <= 150:
		return 130
	return 170


static func get_reroll_cost() -> int:
	return 25 + shop_reroll_count * 15


static func get_perk_desc(zid: String) -> String:
	match zid:
		"imp": return "★2 阵亡立即返还 +10☀"
		"basic": return "★2 咬死产阳植物额外 +20☀"
		"polevault", IZombieLabCatalog.FUSE_VAULT_SHIELD: return "★2 翻越落地获得 1.2s 90%减伤"
		"bucket": return "★2 首次被磁力菇吸甲仅扣半甲"
		"digger", IZombieLabCatalog.FUSE_DIGGER_JACK: return "★2 破土获得 80 护盾且啃速 +30%"
		"balloon": return "★2 入场带 1 层防空风膜（抵挡首击）"
		"jackinthebox": return "★2 爆破范围扩至 185px 且爆后返 +25☀"
		"dancing": return "★2 本体 +120 护盾，召唤伴舞自带 60 护盾"
		_: return "★2 本体血量与护甲 +22%、移速 +10%"


static func roll_upgrade_offers(stage: int, seed_val: int, hand_ids: Array[String], reroll_idx: int = -1) -> Array[Dictionary]:
	var pool: Array[String] = []
	for zid: String in hand_ids:
		if not is_upgraded(zid) and not (zid in pool):
			pool.append(zid)
	var out: Array[Dictionary] = []
	if pool.is_empty():
		return out
	var r_idx: int = shop_reroll_count if reroll_idx < 0 else reroll_idx
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val ^ (stage * 9733) ^ (r_idx * 31337)
	for _i: int in range(mini(3, pool.size())):
		var idx: int = rng.randi_range(0, pool.size() - 1)
		var zid: String = pool[idx]
		pool.remove_at(idx)
		var c: Dictionary = IZombieRogueCatalog.get_any_card(zid)
		out.append({
			"zombie_id": zid,
			"short_name": str(c.get("short_name", zid)),
			"cost": int(c.get("cost", 50)),
			"price": get_upgrade_price(zid),
			"perk": get_perk_desc(zid),
		})
	return out


static func buy_upgrade(zid: String) -> bool:
	if zid == "" or is_upgraded(zid):
		return false
	var price: int = get_upgrade_price(zid)
	if IZombieMode.zomboss_coins < price:
		return false
	upgraded_cards.append(zid)
	IZombieMode.zomboss_coins -= price
	var save_svc: Script = load("res://scripts/izombie/izombie_save_service.gd") as Script
	if save_svc != null and bool(save_svc.call("save_checkpoint")):
		return true
	upgraded_cards.erase(zid)
	IZombieMode.zomboss_coins += price
	return false


static func reroll_shop(stage: int, seed_val: int) -> bool:
	var cost: int = get_reroll_cost()
	if IZombieMode.zomboss_coins < cost:
		return false
	var old_offers: Dictionary = IZombieMode.supply_offers.duplicate(true)
	var old_cnt: int = shop_reroll_count
	IZombieMode.zomboss_coins -= cost
	shop_reroll_count += 1
	IZombieMode.supply_offers = IZombieRogueRuntime.roll_shop_offers(stage, seed_val, shop_reroll_count)
	var save_svc: Script = load("res://scripts/izombie/izombie_save_service.gd") as Script
	if save_svc != null and bool(save_svc.call("save_checkpoint")):
		return true
	IZombieMode.zomboss_coins += cost
	shop_reroll_count = old_cnt
	IZombieMode.supply_offers = old_offers
	return false


static func apply_upgrade_buffs(zb: Node, zombie_id: String) -> void:
	if zb == null or not is_upgraded(zombie_id):
		return
	zb.set_meta("iz_star2_id", zombie_id)
	match zombie_id:
		"bucket":
			zb.set_meta("iz_bucket_magnet_resist", true)
		"balloon":
			zb.set_meta("iz_balloon_wind_shield", true)
		"dancing":
			zb.set("current_armor_health", float(zb.get("current_armor_health")) + 120.0)
		"imp", "basic", "polevault", IZombieLabCatalog.FUSE_VAULT_SHIELD, "digger", IZombieLabCatalog.FUSE_DIGGER_JACK, "jackinthebox":
			pass
		_:
			var cur_hp: float = float(zb.get("current_health")) * 1.22
			zb.set("current_health", cur_hp)
			zb.set_meta("affix_max_hp", cur_hp)
			var cur_arm: float = float(zb.get("current_armor_health"))
			if cur_arm > 0.0:
				zb.set("current_armor_health", cur_arm * 1.22)
			var sf: Variant = zb.get("speed_factors")
			if sf != null:
				sf.call("set_factor", "iz_star2", 1.10)
	if zb.has_method("_update_health_bar"):
		zb.call("_update_health_bar")


static func apply_dancer_buffs(dancer: Node) -> void:
	if dancer == null or not is_instance_valid(dancer):
		return
	if is_upgraded("dancing"):
		dancer.set("current_armor_health", float(dancer.get("current_armor_health")) + 60.0)
		if dancer.has_method("_update_health_bar"):
			dancer.call("_update_health_bar")
	if IZombieRogueRuntime.has_relic("disco_spotlight"):
		var sf: Variant = dancer.get("speed_factors")
		if sf != null:
			sf.call("set_factor", "iz_disco_relic", 1.20)


static func on_polevault_landed(zb: Node) -> void:
	if not IZombieMode.is_active() or zb == null or not is_instance_valid(zb):
		return
	if str(zb.get_meta("iz_star2_id", "")) in ["polevault", IZombieLabCatalog.FUSE_VAULT_SHIELD]:
		zb.set_meta("iz_star2_dr_t", 1.2)


static func get_jack_radius(zb: Node) -> float:
	if IZombieMode.is_active() and zb != null and str(zb.get_meta("iz_star2_id", "")) == "jackinthebox":
		return 185.0
	return 155.0


static func on_jack_detonated(zb: Node) -> void:
	if not IZombieMode.is_active() or zb == null or not is_instance_valid(zb):
		return
	if str(zb.get_meta("iz_star2_id", "")) == "jackinthebox":
		var mgr: Node = IZombieMode.get_manager()
		if mgr != null and mgr.has_method("add_iz_sun"):
			mgr.call("add_iz_sun", 25, (zb as Node2D).position)


static func on_sun_plant_killed(plant: Node2D, attacker: Node) -> void:
	if plant == null or attacker == null or not is_instance_valid(attacker):
		return
	var mgr: Node = IZombieMode.get_manager()
	if mgr == null or not mgr.has_method("add_iz_sun"):
		return
	if str(attacker.get_meta("iz_star2_id", "")) == "basic":
		mgr.call("add_iz_sun", 20, plant.position)
	if IZombieRogueRuntime.has_relic("miner_lamp") and str(attacker.get_meta("iz_deploy_id", "")) in ["digger", IZombieLabCatalog.FUSE_DIGGER_JACK]:
		mgr.call("add_iz_sun", 15, plant.position)


static func on_zombie_died(mgr: Node, zb: Node) -> void:
	if mgr == null or zb == null or not is_instance_valid(zb):
		return
	if zb.is_in_group(IZombieBoardHelper.DECOY_GROUP):
		return
	if str(zb.get_meta("iz_star2_id", "")) == "imp" and mgr.has_method("add_iz_sun"):
		mgr.call("add_iz_sun", 10, (zb as Node2D).position)
	IZombieRogueRuntime.on_paid_zombie_died(mgr, zb)


static func snapshot() -> Dictionary:
	return {"cards": upgraded_cards.duplicate(), "rerolls": shop_reroll_count}


static func restore(data: Variant) -> void:
	reset_run()
	if not (data is Dictionary):
		return
	var d: Dictionary = data as Dictionary
	var cards_v: Variant = d.get("cards", [])
	if cards_v is Array:
		for cv: Variant in (cards_v as Array):
			var zid: String = str(cv)
			if zid != "" and not (zid in upgraded_cards):
				upgraded_cards.append(zid)
	shop_reroll_count = maxi(0, int(d.get("rerolls", 0)))
