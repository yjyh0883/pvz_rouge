extends RefCounted
class_name StatPipeline

## 6 维数值修正管线 + 星级倍率 + 标签套装羁绊

const STAT_KEYS := [
	"damage_pct",
	"attack_speed_pct",
	"crit_chance",
	"plant_hp_pct",
	"sun_efficiency",
	"harvesting",
]

const STAT_NAMES := {
	"damage_pct": "伤害加成",
	"attack_speed_pct": "攻速加成",
	"crit_chance": "暴击率",
	"plant_hp_pct": "植物生命",
	"sun_efficiency": "阳光效率",
	"harvesting": "每波收获",
}

const TAG_NAMES := {
	"shooter": "射手",
	"producer": "产阳",
	"defender": "防御",
	"frost": "寒冰",
	"bomber": "爆破",
}

const STAR_MULT := {1: 1.0, 2: 1.35, 3: 1.80, 4: 2.40}
const STAR_CD_MULT := {1: 1.0, 2: 0.90, 3: 0.80, 4: 0.70}
const STAR_COLORS := {
	1: Color(0.86, 0.88, 0.84, 1.0),
	2: Color(0.32, 0.72, 1.00, 1.0),
	3: Color(0.76, 0.40, 1.00, 1.0),
	4: Color(1.00, 0.82, 0.18, 1.0),
}


static func get_star_color(star: int) -> Color:
	return STAR_COLORS.get(clampi(star, 1, 4), STAR_COLORS[1])


static func get_star_text(star: int) -> String:
	return "★".repeat(clampi(star, 1, 4))


static func _get_data_registry() -> Node:
	var loop := Engine.get_main_loop() as SceneTree
	return loop.root.get_node_or_null("DataRegistry") if loop else null


static func get_tag_counts(deck: Array) -> Dictionary:
	var counts: Dictionary = {}
	var dr := _get_data_registry()
	if dr == null:
		return counts
	for slot in deck:
		var pd := dr.call("get_plant", str(slot.get("plant_id", ""))) as PlantData
		if pd == null:
			continue
		for t in pd.tags:
			counts[t] = int(counts.get(t, 0)) + 1
	return counts


static func get_tag_synergy_bonuses(deck: Array) -> Dictionary:
	var counts := get_tag_counts(deck)
	var bonuses: Dictionary = {}
	var active_labels: Array[String] = []

	var shooter_n := int(counts.get("shooter", 0))
	if shooter_n >= 2:
		var spd := 0.40 if shooter_n >= 6 else (0.22 if shooter_n >= 4 else 0.10)
		bonuses["attack_speed_pct"] = float(bonuses.get("attack_speed_pct", 0.0)) + spd
		active_labels.append("射手(%d): 攻速+%d%%" % [shooter_n, int(round(spd * 100.0))])

	var prod_n := int(counts.get("producer", 0))
	if prod_n >= 2:
		var eff := 0.30 if prod_n >= 4 else 0.15
		bonuses["sun_efficiency"] = float(bonuses.get("sun_efficiency", 0.0)) + eff
		bonuses["harvesting"] = float(bonuses.get("harvesting", 0.0)) + (12.0 if prod_n >= 4 else 5.0)
		active_labels.append("产阳(%d): 阳光+%d%%" % [prod_n, int(round(eff * 100.0))])

	var def_n := int(counts.get("defender", 0))
	if def_n >= 2:
		var hp := 0.40 if def_n >= 4 else 0.20
		bonuses["plant_hp_pct"] = float(bonuses.get("plant_hp_pct", 0.0)) + hp
		active_labels.append("防御(%d): 生命+%d%%" % [def_n, int(round(hp * 100.0))])

	var frost_n := int(counts.get("frost", 0))
	if frost_n >= 2:
		bonuses["damage_pct"] = float(bonuses.get("damage_pct", 0.0)) + 0.20
		active_labels.append("寒冰(%d): 伤害+20%%" % frost_n)

	var bomb_n := int(counts.get("bomber", 0))
	if bomb_n >= 2:
		var crit_b := 0.25 if bomb_n >= 3 else 0.15
		bonuses["crit_chance"] = float(bonuses.get("crit_chance", 0.0)) + crit_b
		if bomb_n >= 3:
			bonuses["damage_pct"] = float(bonuses.get("damage_pct", 0.0)) + 0.15
		active_labels.append("爆破(%d): 暴击+%d%%%s" % [bomb_n, int(round(crit_b * 100.0)), " 伤+15%" if bomb_n >= 3 else ""])

	return {"bonuses": bonuses, "labels": active_labels}


static func _get_run_data() -> Node:
	var loop := Engine.get_main_loop() as SceneTree
	return loop.root.get_node_or_null("RunData") if loop else null


static func get_total_stats() -> Dictionary:
	var rd := _get_run_data()
	var raw: Dictionary = rd.get("stats").duplicate() if rd and rd.get("stats") != null else {}
	var syn_deck: Array = rd.get("deck") if rd and rd.get("deck") != null else []
	var syn: Dictionary = get_tag_synergy_bonuses(syn_deck).get("bonuses", {})
	for k in syn:
		raw[k] = float(raw.get(k, 0.0)) + float(syn[k])

	return {
		"damage_pct": clampf(float(raw.get("damage_pct", 0.0)), -0.50, 5.0),
		"attack_speed_pct": clampf(float(raw.get("attack_speed_pct", 0.0)), -0.40, 2.0),
		"crit_chance": clampf(float(raw.get("crit_chance", 0.0)), 0.0, 0.75),
		"plant_hp_pct": clampf(float(raw.get("plant_hp_pct", 0.0)), -0.40, 4.0),
		"sun_efficiency": clampf(float(raw.get("sun_efficiency", 0.0)), -0.50, 2.0),
		"harvesting": clampf(float(raw.get("harvesting", 0.0)), 0.0, 200.0),
	}


static func get_plant_stat(pd: PlantData, stat: String, star: int = 1, terrain: int = 0) -> float:
	if pd == null:
		return 0.0
	var s := clampi(star, 1, 4)
	var totals := get_total_stats()
	var star_m: float = float(STAR_MULT.get(s, 1.0))

	match stat:
		"attack_damage", "explosion_damage":
			var base := float(pd.get(stat))
			var mult := (1.0 + float(totals["damage_pct"])) * star_m * TerrainRule.get_plant_damage_mult(terrain)
			return maxf(1.0, base * mult)
		"attack_cooldown":
			var base_cd := float(pd.attack_cooldown)
			if base_cd <= 0.0:
				return 0.0
			var spd_factor: float = maxf(0.5, (1.0 + float(totals["attack_speed_pct"])) * TerrainRule.get_plant_speed_mult(terrain))
			var cd_m: float = float(STAR_CD_MULT.get(s, 1.0))
			return clampf(base_cd * cd_m / spd_factor, 0.35, 10.0)
		"max_health":
			var hp_mult := (1.0 + float(totals["plant_hp_pct"])) * star_m
			return maxf(20.0, float(pd.max_health) * hp_mult)
		"sun_cost":
			var rd := _get_run_data()
			var flat_delta: float = float(rd.call("get_flat_plant_bonus", pd.plant_id, "sun_cost")) if rd else 0.0
			return clampf(float(pd.sun_cost) + flat_delta, 25.0, 999.0)
		"sun_production":
			var eff := 1.0 + float(totals["sun_efficiency"])
			return maxf(10.0, float(pd.sun_production) * eff * star_m)
		"cooldown_time":
			return clampf(float(pd.cooldown_time) * float(STAR_CD_MULT.get(s, 1.0)), 1.5, 60.0)
		_:
			return float(pd.get(stat))


static func roll_crit() -> bool:
	var totals := get_total_stats()
	return randf() < float(totals.get("crit_chance", 0.0))


static func format_stat_value(key: String, value: float) -> String:
	if key == "harvesting":
		return "+%d" % int(round(value)) if value >= 0 else "%d" % int(round(value))
	var pct := int(round(value * 100.0))
	return "+%d%%" % pct if pct >= 0 else "%d%%" % pct
