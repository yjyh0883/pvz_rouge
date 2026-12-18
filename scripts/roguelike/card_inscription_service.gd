extends RefCounted
class_name CardInscriptionService

## 六条单卡基因铭文（单株限 1 条，存于 RunData.deck 运行时槽位，不改只读 .tres；零 Autoload 静态引用）

const WORKSHOP_COST := 45

const INSCRIPTIONS := {
	"bastion": {"id": "bastion", "name": "壁垒", "short": "壁", "color": Color(0.65, 0.85, 0.45), "desc": "部署在3–6列时生命×1.30；战斗阵亡使110px内敌人减速2s"},
	"breaker": {"id": "breaker", "name": "破甲", "short": "破", "color": Color(0.95, 0.72, 0.35), "desc": "弹道对甲倍率至少1.35；原倍率≥1.35时额外×1.12"},
	"recycle": {"id": "recycle", "name": "回流", "short": "回", "color": Color(0.45, 0.95, 0.70), "desc": "仅战斗阵亡返还基础阳光费用45%，最多75☀；零费不返"},
	"vanguard": {"id": "vanguard", "name": "前哨", "short": "前", "color": Color(1.0, 0.56, 0.28), "desc": "部署在 5–9 列时，攻击/爆炸伤害 ×1.32、攻速 +14%"},
	"sniper": {"id": "sniper", "name": "狙击", "short": "狙", "color": Color(0.42, 0.88, 1.0), "desc": "部署在 1–2 列时，弹道暴击率 +12% 并穿透 +1(后续65%伤，抛射伤害 +12%)"},
	"martyr": {"id": "martyr", "name": "殉爆", "short": "殉", "color": Color(1.0, 0.34, 0.34), "desc": "被僵尸啃死时自爆，对 125px 内敌人造成 max(180, 75%生命) 火焰伤，击退 36px 并定身 1.0s"},
}


static func is_valid(ins_id: String) -> bool:
	return INSCRIPTIONS.has(ins_id)


static func get_def(ins_id: String) -> Dictionary:
	return (INSCRIPTIONS.get(ins_id, {}) as Dictionary).duplicate(true)


static func get_all_ids() -> Array[String]:
	return ["vanguard", "sniper", "martyr", "bastion", "breaker", "recycle"]


static func get_inscribed_count(run_data: Node) -> int:
	if run_data == null or not (run_data.get("deck") is Array):
		return 0
	var cnt := 0
	for sv in (run_data.get("deck") as Array):
		if str((sv as Dictionary).get("inscription", "")) != "":
			cnt += 1
	return cnt


static func get_workshop_cost(run_data: Node) -> int:
	if ItemRelicBonusHelper.get_free_inscriptions(run_data) > 0:
		return 0
	return WORKSHOP_COST + get_inscribed_count(run_data) * 25


static func apply_to_slot(run_data: Node, slot_idx: int, ins_id: String, gold_cost: int = 0, consume_free: bool = false) -> Dictionary:
	if run_data == null or not is_valid(ins_id):
		return {"ok": false, "summary": "无效铭文。"}
	var deck := run_data.get("deck") as Array
	if deck == null or slot_idx < 0 or slot_idx >= deck.size():
		return {"ok": false, "summary": "卡槽无效。"}
	if consume_free and ItemRelicBonusHelper.get_free_inscriptions(run_data) > 0:
		ItemRelicBonusHelper.consume_free_inscription(run_data)
	elif gold_cost > 0 and not bool(run_data.call("spend_gold", gold_cost)):
		return {"ok": false, "summary": "金币不足（需要 %dG）。" % gold_cost}
	var slot := PlantGrowthService.normalize_slot(deck[slot_idx] as Dictionary)
	slot["inscription"] = ins_id
	deck[slot_idx] = slot
	var def := get_def(ins_id)
	var pid := str(slot["plant_id"])
	var loop := Engine.get_main_loop() as SceneTree
	var dr := loop.root.get_node_or_null("DataRegistry") if loop else null
	var pd := dr.call("get_plant", pid) as PlantData if dr else null
	var pname := pd.plant_name if pd else pid
	run_data.call("record_buff_acquired", "基因铭文：%s[%s]" % [pname, str(def["name"])], str(def["desc"]), "inscription")
	return {"ok": true, "summary": "已为【%s】刻录铭文【%s】：%s" % [pname, str(def["name"]), str(def["desc"])]}


static func get_plant_local_mult(plant: Node, stat: String) -> float:
	if plant == null:
		return 1.0
	if str(plant.get("inscription")) == "bastion" and stat == "max_health":
		var pos: Vector2i = plant.get("grid_pos") as Vector2i
		return 1.30 if pos.x >= 2 and pos.x <= 5 else 1.0
	if str(plant.get("inscription")) != "vanguard":
		return 1.0
	var gp: Variant = plant.get("grid_pos")
	if not (gp is Vector2i) or (gp as Vector2i).x < 4:
		return 1.0
	if stat in ["attack_damage", "explosion_damage"]:
		return 1.32
	if stat == "attack_cooldown":
		return 1.0 / 1.14
	return 1.0


static func apply_to_projectile(plant: Node, proj: Node) -> void:
	if plant == null or proj == null:
		return
	if str(plant.get("inscription")) == "breaker":
		var armor: float = float(proj.get("armor_damage_mult"))
		proj.set("armor_damage_mult", armor * 1.12 if armor >= 1.35 else 1.35)
		return
	if str(plant.get("inscription")) != "sniper":
		return
	var gp: Variant = plant.get("grid_pos")
	if not (gp is Vector2i) or (gp as Vector2i).x > 1:
		return
	proj.set_meta("bonus_crit", float(proj.get_meta("bonus_crit", 0.0)) + 0.12)
	if bool(proj.get("is_lobbed")):
		proj.set("damage", float(proj.get("damage")) * 1.12)
	else:
		proj.set("pierce_remaining", int(proj.get("pierce_remaining")) + 1)
		proj.set("pierce_damage_mult", minf(float(proj.get("pierce_damage_mult")), 0.65))


static func on_plant_died(plant: Node, by_combat: bool) -> void:
	if not by_combat or plant == null:
		return
	var ins: String = str(plant.get("inscription"))
	if ins == "recycle":
		var data: PlantData = plant.get("plant_data") as PlantData
		if data != null and data.sun_cost > 0:
			BattleSunService.grant_refund(mini(75, int(round(data.sun_cost * 0.45))))
		return
	if ins == "bastion":
		_bastion_death(plant)
		return
	if ins != "martyr":
		return
	var t := plant.get_tree()
	var p2d := plant as Node2D
	if t == null or p2d == null:
		return
	var dmg := maxf(180.0, float(plant.get("max_effective_health")) * 0.75)
	for zv in t.get_nodes_in_group("zombies"):
		var z := zv as Node2D
		if z != null and is_instance_valid(z) and bool(z.get("is_active")) and z.position.distance_to(p2d.position) <= 125.0:
			z.call("take_damage", dmg, "burn")
			if is_instance_valid(z) and bool(z.get("is_active")):
				BuildCombatEngine.apply_stun_to_zombie(z, 1.0, "martyr")
				if not bool(z.get("is_boss")):
					z.position.x = minf(1180.0, z.position.x + 36.0)
	var pnode := plant.get_parent()
	if pnode != null:
		FeedbackFX.spawn_ring_burst(pnode, p2d.position, Color(1.0, 0.45, 0.22, 0.90), 120.0, 0.30)
		FeedbackFX.spawn_floating_text(pnode, p2d.position + Vector2(0, -34), "💥殉爆! %d" % int(round(dmg)), Color(1.0, 0.56, 0.26), 15)
	var sfx := t.root.get_node_or_null("Sfx")
	if sfx != null and sfx.has_method("play"):
		sfx.call("play", "cherry_boom", 0.08, -4.0)


static func _bastion_death(plant: Node) -> void:
	var p2d: Node2D = plant as Node2D
	if p2d == null or not p2d.is_inside_tree():
		return
	for value: Variant in ZombieSpatialCache.get_all(p2d.get_tree()):
		var zombie: Node2D = value as Node2D
		if zombie != null and is_instance_valid(zombie) and bool(zombie.get("is_active")) and zombie.position.distance_to(p2d.position) <= 110.0 and zombie.has_method("apply_slow"):
			zombie.call("apply_slow", 0.50, 2.0)
