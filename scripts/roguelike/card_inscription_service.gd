extends RefCounted
class_name CardInscriptionService

## 首批 3 条单卡基因铭文（单株限 1 条，存于 RunData.deck 运行时槽位，不改只读 .tres；零 Autoload 静态引用）

const WORKSHOP_COST := 45

const INSCRIPTIONS := {
	"vanguard": {"id": "vanguard", "name": "前哨", "short": "前", "color": Color(1.0, 0.56, 0.28), "desc": "部署在 6–9 列时，攻击/爆炸伤害 ×1.45、攻速 +18%"},
	"sniper": {"id": "sniper", "name": "狙击", "short": "狙", "color": Color(0.42, 0.88, 1.0), "desc": "部署在 1–2 列时，弹道暴击率 +20% 并穿透 +1（抛射伤害 +15%）"},
	"martyr": {"id": "martyr", "name": "殉爆", "short": "殉", "color": Color(1.0, 0.34, 0.34), "desc": "被僵尸啃死时自爆，对 125px 内敌人造成 max(120, 55%生命) 火焰伤"},
}


static func is_valid(ins_id: String) -> bool:
	return INSCRIPTIONS.has(ins_id)


static func get_def(ins_id: String) -> Dictionary:
	return (INSCRIPTIONS.get(ins_id, {}) as Dictionary).duplicate(true)


static func get_all_ids() -> Array[String]:
	return ["vanguard", "sniper", "martyr"]


static func apply_to_slot(run_data: Node, slot_idx: int, ins_id: String, gold_cost: int = 0) -> Dictionary:
	if run_data == null or not is_valid(ins_id):
		return {"ok": false, "summary": "无效铭文。"}
	var deck := run_data.get("deck") as Array
	if deck == null or slot_idx < 0 or slot_idx >= deck.size():
		return {"ok": false, "summary": "卡槽无效。"}
	if gold_cost > 0 and not bool(run_data.call("spend_gold", gold_cost)):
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
	if plant == null or str(plant.get("inscription")) != "vanguard":
		return 1.0
	var gp: Variant = plant.get("grid_pos")
	if not (gp is Vector2i) or (gp as Vector2i).x < 5:
		return 1.0
	if stat in ["attack_damage", "explosion_damage"]:
		return 1.45
	if stat == "attack_cooldown":
		return 1.0 / 1.18
	return 1.0


static func apply_to_projectile(plant: Node, proj: Node) -> void:
	if plant == null or proj == null or str(plant.get("inscription")) != "sniper":
		return
	var gp: Variant = plant.get("grid_pos")
	if not (gp is Vector2i) or (gp as Vector2i).x > 1:
		return
	proj.set_meta("bonus_crit", float(proj.get_meta("bonus_crit", 0.0)) + 0.20)
	if bool(proj.get("is_lobbed")):
		proj.set("damage", float(proj.get("damage")) * 1.15)
	else:
		proj.set("pierce_remaining", int(proj.get("pierce_remaining")) + 1)


static func on_plant_died(plant: Node, by_combat: bool) -> void:
	if not by_combat or plant == null or str(plant.get("inscription")) != "martyr":
		return
	var t := plant.get_tree()
	var p2d := plant as Node2D
	if t == null or p2d == null:
		return
	var dmg := maxf(120.0, float(plant.get("max_effective_health")) * 0.55)
	for zv in t.get_nodes_in_group("zombies"):
		var z := zv as Node2D
		if z != null and is_instance_valid(z) and bool(z.get("is_active")) and z.position.distance_to(p2d.position) <= 125.0:
			z.call("take_damage", dmg, "burn")
	var pnode := plant.get_parent()
	if pnode != null:
		FeedbackFX.spawn_ring_burst(pnode, p2d.position, Color(1.0, 0.45, 0.22, 0.90), 120.0, 0.30)
		FeedbackFX.spawn_floating_text(pnode, p2d.position + Vector2(0, -34), "💥殉爆! %d" % int(round(dmg)), Color(1.0, 0.56, 0.26), 15)
	var sfx := t.root.get_node_or_null("Sfx")
	if sfx != null and sfx.has_method("play"):
		sfx.call("play", "cherry_boom", 0.08, -4.0)
