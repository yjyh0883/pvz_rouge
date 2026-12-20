extends RefCounted
class_name AscensionConfig

## 5 级结构性进阶配置与规则执行器（零永久数值肝度，零 Autoload 静态引用）

const MAX_ASCENSION := 5

const TIERS := [
	{"level": 1, "name": "A1 · 精英增援", "short": "精英+1", "desc": "每幕地图额外保底 +1 个精英节点（总计至少 2 座精英）。"},
	{"level": 2, "name": "A2 · 急袭警报", "short": "急袭/夜化", "desc": "首波准备倒计时 -1.0s；前两幕第 2 层起 25% 战局时段变暗。"},
	{"level": 3, "name": "A3 · 后勤紧缩", "short": "无免刷/+20%费", "desc": "商店免费刷新降为 0 次；刷新与回血费用 +20%。"},
	{"level": 4, "name": "A4 · 首领护卫", "short": "命上限-1/双卫", "desc": "初始生命上限 -1（最低 1）；每幕 Boss 战额外 +1 名金色精英护卫。"},
	{"level": 5, "name": "A5 · 双重压境", "short": "休整减半/混编", "desc": "休整回血降至 +1、第 1 行推车开局受损；后两幕 40% 普通战双机制混编。"},
]


static func _resolve_rd(rd: Node = null) -> Node:
	if rd != null:
		return rd
	var ml := Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("RunData") if ml else null


static func get_level(rd: Node = null) -> int:
	return RunMetaHelper.get_ascension(_resolve_rd(rd))


static func get_tier(lv: int) -> Dictionary:
	var idx := clampi(lv, 1, MAX_ASCENSION) - 1
	return (TIERS[idx] as Dictionary).duplicate(true)


static func format_summary(lv: int) -> String:
	var c := clampi(lv, 0, MAX_ASCENSION)
	if c <= 0:
		return "A0 标准远征：无额外结构性限制。"
	var lines: Array[String] = ["当前进阶 A%d（累计生效 1~%d 级）：" % [c, c]]
	for i in range(c):
		var t := TIERS[i] as Dictionary
		lines.append("• %s：%s" % [str(t["name"]), str(t["desc"])])
	return "\n".join(lines)


static func get_extra_elites(rd: Node = null) -> int:
	var r := _resolve_rd(rd)
	return (1 if get_level(r) >= 1 else 0) + RunMetaHelper.get_extra_elites(r)


static func get_prep_delay_reduction(rd: Node = null) -> float:
	return 1.0 if get_level(rd) >= 2 else 0.0


static func adjust_prep_delay(base_delay: float, sub_wave_idx: int, rd: Node = null) -> float:
	if sub_wave_idx != 0 or base_delay <= 1.5:
		return base_delay
	var red := get_prep_delay_reduction(rd) + EndingRouteService.get_prep_delay_reduction(rd)
	var bonus := ItemRelicBonusHelper.get_prep_delay_bonus(rd)
	if red <= 0.0 and bonus <= 0.0:
		return base_delay
	return maxf(1.5, base_delay - red + bonus)


static func maybe_darken_tod(tod: String, act_index: int, col: int, ntype: int, ascension: int, rng: RandomNumberGenerator) -> String:
	if ascension < 2 or act_index > 2 or col < 2 or rng == null:
		return tod
	if ntype != 0 and ntype != 1:
		return tod
	if rng.randf() >= 0.25:
		return tod
	if tod == "day":
		return "dusk"
	if tod == "dusk":
		return "night"
	return tod


static func has_free_shop_reroll(rd: Node = null) -> bool:
	var r := _resolve_rd(rd)
	return get_level(r) < 3 and not RunMetaHelper.is_no_free_reroll(r)


static func get_reroll_cost_mult(rd: Node = null) -> float:
	return 1.20 if get_level(rd) >= 3 else 1.0


static func get_heal_cost_mult(rd: Node = null) -> float:
	return 1.20 if get_level(rd) >= 3 else 1.0


static func get_rest_heal_amount(rd: Node = null) -> int:
	var r := _resolve_rd(rd)
	var act := int(r.get("current_act")) if r != null else 1
	var max_hp := RunModifierHelper.get_max_lives(r)
	return BalanceCurveService.get_rest_heal(act, max_hp, get_level(r))


static func apply_run_start(rd: Node, level: int) -> void:
	if rd == null:
		return
	var lv := clampi(level, 0, MAX_ASCENSION)
	RunMetaHelper.set_ascension(rd, lv)
	if lv <= 0:
		return
	if lv >= 4:
		RunModifierHelper.add_max_lives_penalty(rd, 1)
	if lv >= 5:
		var rem := RunModifierHelper.get_removed_mower_rows(rd)
		var dmg_v: Variant = rd.get("damaged_mower_rows")
		if dmg_v is Array:
			var dmg := dmg_v as Array
			if not (0 in rem) and not (0 in dmg):
				dmg.append(0)
	if rd.has_method("record_buff_acquired"):
		rd.call("record_buff_acquired", "进阶 A%d" % lv, format_summary(lv), "ascension")
