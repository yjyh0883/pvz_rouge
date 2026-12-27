extends RefCounted
class_name AscensionConfig

## 单轨 A0–A15 结构性进阶配置与规则执行器（休闲独立；零永久数值肝度，零 Autoload 静态引用）

const MAX_ASCENSION := 15

const TIERS := [
	{"level": 1, "name": "A1 · 精英增援", "short": "精英+1", "desc": "每幕地图额外保底 +1 个精英节点（总计至少 2 座精英）。"},
	{"level": 2, "name": "A2 · 急袭警报", "short": "急袭/夜化", "desc": "首波准备倒计时 -1.0s；前两幕第 2 层起 25% 战局时段变暗。"},
	{"level": 3, "name": "A3 · 后勤紧缩", "short": "无免刷/+20%费", "desc": "商店免刷降为 0；刷新与回血费用 +20%；第 2 幕起启用草坪药水。"},
	{"level": 4, "name": "A4 · 首领护卫", "short": "命上限-1/双卫", "desc": "初始生命上限 -1（最低 1）；每幕 Boss 战额外 +1 名金色精英护卫。"},
	{"level": 5, "name": "A5 · 双重压境", "short": "休整减半/损车", "desc": "休整回血降至 +1、第 1 行推车开局受损；后两幕 40% 普通战双机制混编。"},
	{"level": 6, "name": "A6 · 荒墓侵蚀", "short": "开局+2墓碑", "desc": "非首战普通/精英战开局在右半场随机生成 2 座墓碑。"},
	{"level": 7, "name": "A7 · 强健尸群", "short": "血+12%/算+10%", "desc": "敌军基础生命 +12%，出怪预算 +10%。"},
	{"level": 8, "name": "A8 · 疾步压境", "short": "速+6%/隔-6%", "desc": "敌军移速 +6%，刷怪间隔 -6%。"},
	{"level": 9, "name": "A9 · 精英钢盾", "short": "精英免控×1", "desc": "精英队长开场自带 1 层免控护盾（抵消首次眩晕/定身）。"},
	{"level": 10, "name": "A10 · 物资短缺", "short": "初阳-25/军费-10", "desc": "开局阳光 -25☀，战前军费 -10G。"},
	{"level": 11, "name": "A11 · 暗夜药潮", "short": "药水前移/+1瓶", "desc": "第 1 幕起即可刷新草坪药水，第 2–3 幕开局药水额外 +1 瓶。"},
	{"level": 12, "name": "A12 · 凶悍尸潮", "short": "血+22%/算+20%", "desc": "敌军生命再 +10%（累计 +22%），出怪预算再 +10%（累计 +20%）。"},
	{"level": 13, "name": "A13 · 险境求生", "short": "3命/店+10%", "desc": "开局生命压至 3 命上限，商店物价 +10%。"},
	{"level": 14, "name": "A14 · 狂潮提速", "short": "速+12%/隔-12%", "desc": "敌军移速再 +6%（累计 +12%），刷怪间隔再 -6%（累计 -12%）。"},
	{"level": 15, "name": "A15 · 终极尖塔", "short": "Boss精英+15%/-10G", "desc": "Boss 与精英生命额外 +15%，开局再 -10G，授予至高进阶印记。"},
]


static func _resolve_rd(rd: Node = null) -> Node:
	if rd != null:
		return rd
	var ml := Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("RunData") if (ml != null and ml.root != null) else null


static func get_level(rd: Node = null) -> int:
	return RunMetaHelper.get_ascension(_resolve_rd(rd))


static func _use_numeric_track(rd: Node = null, diff_override: String = "") -> bool:
	var r := _resolve_rd(rd)
	var diff_id: String = diff_override if diff_override != "" else (str(r.get("difficulty_id")) if r != null else "normal")
	return diff_id == "normal"


static func get_tier(lv: int) -> Dictionary:
	var idx := clampi(lv, 1, MAX_ASCENSION) - 1
	return (TIERS[idx] as Dictionary).duplicate(true)


static func format_summary(lv: int) -> String:
	var c := clampi(lv, 0, MAX_ASCENSION)
	if c <= 0:
		return "A0 标准远征：无额外结构性限制。"
	var lines: Array[String] = ["当前进阶 A%d（累计生效 1~%d 级）：" % [c, c]]
	for i: int in range(c):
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


static func get_enemy_hp_mult(rd: Node = null, is_elite: bool = false, is_boss: bool = false) -> float:
	var r := _resolve_rd(rd)
	if not _use_numeric_track(r):
		return 1.0
	var lv := get_level(r)
	var m: float = 1.0 + (0.12 if lv >= 7 else 0.0) + (0.10 if lv >= 12 else 0.0)
	if lv >= 15 and (is_elite or is_boss):
		m *= 1.15
	return m


static func get_boss_hp_mult_for_level(lv: int, diff_id: String = "normal") -> float:
	if diff_id != "normal":
		return 1.0
	var m: float = 1.0 + (0.12 if lv >= 7 else 0.0) + (0.10 if lv >= 12 else 0.0)
	if lv >= 15:
		m *= 1.15
	return m


static func get_budget_mult_for_level(lv: int, diff_id: String = "normal") -> float:
	if diff_id != "normal":
		return 1.0
	return 1.0 + (0.10 if lv >= 7 else 0.0) + (0.10 if lv >= 12 else 0.0)


static func get_enemy_speed_mult(rd: Node = null) -> float:
	var r := _resolve_rd(rd)
	if not _use_numeric_track(r):
		return 1.0
	var lv := get_level(r)
	return 1.0 + (0.06 if lv >= 8 else 0.0) + (0.06 if lv >= 14 else 0.0)


static func get_spawn_interval_mult(rd: Node = null) -> float:
	var r := _resolve_rd(rd)
	if not _use_numeric_track(r):
		return 1.0
	var lv := get_level(r)
	return 1.0 - (0.06 if lv >= 8 else 0.0) - (0.06 if lv >= 14 else 0.0)


static func get_elite_cc_shield_charges(rd: Node = null) -> int:
	return 1 if get_level(rd) >= 9 else 0


static func get_opening_graves_count(rd: Node = null, node: MapNode = null) -> int:
	if get_level(rd) < 6 or node == null or not node.is_combat_node():
		return 0
	if node.node_type == MapNode.NodeType.BOSS or (node.act_index == 1 and node.col <= 1):
		return 0
	return 2


static func get_start_sun_delta(rd: Node = null) -> int:
	var r := _resolve_rd(rd)
	return -25 if (_use_numeric_track(r) and get_level(r) >= 10) else 0


static func get_starter_budget_delta(lv: int, diff_id: String = "normal") -> int:
	if diff_id != "normal":
		return 0
	return -15 if lv >= 15 else (-10 if lv >= 10 else 0)


static func get_shop_price_mult(rd: Node = null) -> float:
	var r := _resolve_rd(rd)
	return 1.10 if (_use_numeric_track(r) and get_level(r) >= 13) else 1.0


static func apply_battle_start(gm: Node, rd: Node, active_node: MapNode) -> int:
	var count := get_opening_graves_count(rd, active_node)
	if count <= 0 or gm == null:
		return 0
	var grid: GridManager = gm.get("grid_manager") as GridManager
	if grid == null:
		return 0
	var cands: Array[Cell] = []
	for rr: int in range(GridManager.ROWS):
		for cc: int in range(5, GridManager.COLS):
			var cell: Cell = grid.get_cell(rr, cc)
			if cell != null and cell.is_available and not cell.is_occupied and cell.terrain_type == TerrainRule.TerrainType.GRASS:
				cands.append(cell)
	var rng: RandomNumberGenerator = RunRngService.next_for_run(rd, "asc_graves", int(rd.get("current_wave")) if rd != null else 1)
	RunRngService.shuffle_array(cands, rng)
	var placed := 0
	for i: int in range(mini(count, cands.size())):
		cands[i].set_terrain_type(TerrainRule.TerrainType.GRAVE)
		placed += 1
	return placed


static func apply_run_start(rd: Node, level: int) -> void:
	if rd == null:
		return
	var diff_id: String = str(rd.get("difficulty_id"))
	var lv := 0 if DifficultyConfig.is_casual(diff_id) else clampi(level, 0, MAX_ASCENSION)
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
	if _use_numeric_track(rd, diff_id):
		if lv >= 13:
			rd.set("run_lives", mini(int(rd.get("run_lives")), 3))
		if lv >= 15:
			rd.set("gold", maxi(15, int(rd.get("gold")) - 10))
	if rd.has_method("record_buff_acquired"):
		rd.call("record_buff_acquired", "进阶 A%d" % lv, format_summary(lv), "ascension")
