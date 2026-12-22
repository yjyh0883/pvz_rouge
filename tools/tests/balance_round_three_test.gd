extends RefCounted


static func run(r: Node) -> void:
	var picks: Array[String] = ["sunflower", "snow_pea", "kernel_pult"]
	RunData.start_brain_run("ocd", picks, "day_frontyard", "normal", 631)
	var kernel: PlantData = DataRegistry.get_plant("kernel_pult")
	var butter: ItemData = DataRegistry.get_item("butter_jar")
	r.call("_ok", RunData.gold == 27 and kernel.shop_price == 36,
		"控制流三张起始卡花98金，调整种植费不影响开局金币")
	for tier: int in range(1, 5):
		var cost: float = StatPipeline.get_plant_stat(kernel, "sun_cost", tier)
		r.call("_ok", cost == (75.0 if tier == 1 else 50.0), "玉米投手%d阶种植费用" % tier)
	r.call("_ok", kernel.attack_damage == 20.0 and is_equal_approx(kernel.attack_cooldown, 2.9),
		"保留玉米投手单发伤害与投射间隔")
	var price: int = EconomyService.get_item_offer_price(butter, 1)
	r.call("_ok", price == 35 and EconomyService.get_item_offer_price(butter, 3) == 35,
		"黄油罐计入稀有倍率后首波与第三波均为35金")
	RunData.gold = 38
	var bought: bool = RunData.spend_gold(price)
	if bought:
		RunData.acquire_item(butter)
	var profile: Dictionary = BuildArchetypeService.get_active_profile(RunData)
	r.call("_ok", bought and RunData.gold == 3 and is_equal_approx(float(profile["butter_chance"]), 0.18)
		and is_equal_approx(float(profile["cc_vuln_pct"]), 0.26),
		"38金可买黄油罐，双寒冰羁绊与饰品效果正常叠加")
	var pepper: PlantData = DataRegistry.get_plant("jalapeno")
	var three: PlantData = DataRegistry.get_plant("threepeater")
	r.call("_ok", pepper.sun_cost == 100 and StatPipeline.get_plant_stat(pepper, "sun_cost", 1) == 100.0,
		"灰烬开局：火爆辣椒一阶实付100阳光")
	r.call("_ok", is_equal_approx(pepper.explosion_damage, 1800.0)
		and is_equal_approx(pepper.cooldown_time, 50.0) and pepper.shop_price == 42,
		"火爆辣椒仅降低部署成本，伤害、冷却与商店基价不变")
	r.call("_ok", three.sun_cost == 325, "弹幕对照未见稳定收益，三线射手仍为325阳光")
	RunData.reset_run()
