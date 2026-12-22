extends RefCounted
class_name SpecialtyCatalog

## 六大流派专精觉醒配置（与 10 套大脑特质正交，Act I 中途触发觉醒，零 Autoload 静态引用）

const SPECIALTIES := {
	"control": {
		"id": "control", "name": "控制流专精", "short": "控制", "title": "寒霜黄油控场",
		"color": Color(0.42, 0.88, 1.0, 1.0),
		"desc": "定身概率 +10% · 受控易伤 +14% · 地刺对控场 +25%",
		"passive": {"butter_chance": 0.10, "cc_vuln_pct": 0.14, "spike_cc_mult": 0.25},
	},
	"ash": {
		"id": "ash", "name": "灰烬流专精", "short": "灰烬", "title": "高频爆破永动",
		"color": Color(1.0, 0.45, 0.24, 1.0),
		"desc": "爆破冷却 -14% · 灰烬击杀 +8☀ · 击杀缩冷 0.30s",
		"passive": {"ash_cdr_pct": 0.14, "ash_kill_sun": 8.0, "ash_kill_cd": 0.30},
	},
	"fortress": {
		"id": "fortress", "name": "堡垒流专精", "short": "堡垒", "title": "钢铁反伤震荡",
		"color": Color(0.92, 0.72, 0.28, 1.0),
		"desc": "防御株反伤+0.72%最大生命 · 承伤18%最大生命（至少260）震退 · 掩护后排攻速 +14%",
		"passive": {"thorns_hp_pct": 0.06, "fortress_wave_thresh": 260.0, "bastion_back_spd": 0.14},
	},
	"barrage": {
		"id": "barrage", "name": "弹幕流专精", "short": "弹幕", "title": "狂风齐射弹射",
		"color": Color(0.50, 0.96, 0.44, 1.0),
		"desc": "射手概率触发 +11% 额外齐射",
		"passive": {"extra_shot_chance": 0.11},
	},
	"solar": {
		"id": "solar", "name": "阳能流专精", "short": "阳能", "title": "富贵过载天罚",
		"color": Color(1.0, 0.88, 0.22, 1.0),
		"desc": "每 100☀全队增伤 +3.5% · 每累 150☀天罚 60 伤",
		"passive": {"sun_to_dmg_per_100": 0.035, "sun_beam_every": 150.0, "sun_beam_dmg": 60.0},
	},
	"swarm": {
		"id": "swarm", "name": "菌潮流专精", "short": "菌潮", "title": "暗夜菌丝斩杀",
		"color": Color(0.76, 0.54, 1.0, 1.0),
		"desc": "每株植物攻速 +1.8%（壳与载体各半株） · 对 <16% 残血普僵孢子斩杀",
		"passive": {"swarm_spd_per_plant": 0.018, "swarm_exec_pct": 0.16},
	},
}


static func get_specialty(sid: String) -> Dictionary:
	return (SPECIALTIES.get(sid, {}) as Dictionary).duplicate(true)


static func get_passive(sid: String) -> Dictionary:
	var sp := SPECIALTIES.get(sid, {}) as Dictionary
	return (sp.get("passive", {}) as Dictionary).duplicate(true)


static func roll_awakening_choices(run_data: Node, count: int = 3, rng: RandomNumberGenerator = null) -> Array[Dictionary]:
	var scored: Array[Dictionary] = []
	var deck: Array = run_data.call("get_battle_deck") if (run_data and run_data.has_method("get_battle_deck")) else (run_data.get("deck") as Array if (run_data and run_data.get("deck") is Array) else [])
	var items: Array = run_data.get("owned_items") as Array if (run_data and run_data.get("owned_items") is Array) else []
	var owned_p: Dictionary = {}
	for s in deck:
		owned_p[str((s as Dictionary).get("plant_id", ""))] = int((s as Dictionary).get("star", 1))
	var tags := StatPipeline.get_tag_counts(deck, items)

	for aid: String in BuildArchetypeService.ARCHETYPES:
		var a: Dictionary = BuildArchetypeService.ARCHETYPES[aid]
		var sc := 0.0
		for pid: String in (a["core_plants"] as Array):
			if owned_p.has(pid): sc += 1.8 + float(int(owned_p[pid]) - 1) * 0.5
		for iid: String in (a["core_items"] as Array):
			if iid in items: sc += 2.2
		for tg: String in (a["core_tags"] as Array):
			sc += float(int(tags.get(tg, 0))) * 0.9
		var sp := get_specialty(aid)
		sp["fit_score"] = sc
		scored.append(sp)

	var r := rng if rng != null else RunRngService.next_for_run(run_data, "specialty_awaken")
	RunRngService.shuffle_array(scored, r)
	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["fit_score"]) > float(b["fit_score"]))
	var out: Array[Dictionary] = []
	var used: Dictionary = {}
	for i in range(mini(2, scored.size())):
		var d := scored[i]; d["fit_tag"] = "高度契合" if float(d["fit_score"]) > 0.5 else "推荐方向"
		out.append(d); used[str(d["id"])] = true
	var rest: Array[Dictionary] = []
	for d in scored:
		if not used.has(str(d["id"])): rest.append(d)
	RunRngService.shuffle_array(rest, r)
	for d in rest:
		if out.size() >= count: break
		d["fit_tag"] = "跨流派转阵"
		out.append(d)
	return out
