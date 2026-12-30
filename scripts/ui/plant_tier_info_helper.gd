extends RefCounted
class_name PlantTierInfoHelper

## 植物阶级单盾标、EXP 细条与真实成长/升阶条件格式化（零 Autoload 静态引用）

const CREST_NAME: String = "CardTierCrest"
const EXP_BAR_NAME: String = "CardExpBar"
const IMITATER_CREST_COLOR: Color = Color(0.76, 0.72, 0.96, 1.0)


static func ensure_tier_crest(host: Control, pos: Vector2, sz: Vector2, tier: int, is_imitater: bool = false, imitater_tier: int = 0) -> Control:
	if host == null:
		return null
	var crest: UnitLevelPlate.LevelCrest = host.get_node_or_null(CREST_NAME) as UnitLevelPlate.LevelCrest
	if crest == null:
		crest = UnitLevelPlate.LevelCrest.new()
		crest.name = CREST_NAME
		crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
		crest.z_index = 6
		host.add_child(crest)
	crest.position = pos
	crest.size = sz
	var disp_tier: int = clampi(imitater_tier if (is_imitater and imitater_tier > 0) else tier, 1, PlantGrowthService.MAX_TIER)
	var col: Color = IMITATER_CREST_COLOR if is_imitater else StatPipeline.get_star_color(disp_tier)
	crest.setup_level(disp_tier, col, disp_tier >= 4, false)
	crest.visible = true
	return crest


static func ensure_exp_bar(host: Control, pos: Vector2, sz: Vector2, tier: int, exp: int, plant_id: String) -> Control:
	if host == null:
		return null
	var old: Control = host.get_node_or_null(EXP_BAR_NAME) as Control
	var need: int = PlantGrowthService.get_exp_to_next(tier, plant_id)
	var should_show: bool = (tier < PlantGrowthService.MAX_TIER) and (exp > 0) and (need > 0)
	if not should_show:
		if old != null:
			old.visible = false
		return old
	var track: ColorRect = old as ColorRect
	if track == null:
		track = ColorRect.new()
		track.name = EXP_BAR_NAME
		track.mouse_filter = Control.MOUSE_FILTER_IGNORE
		track.color = Color(0.08, 0.05, 0.02, 0.88)
		track.z_index = 5
		var fill := ColorRect.new()
		fill.name = "Fill"
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		track.add_child(fill)
		host.add_child(track)
	track.position = pos
	track.size = sz
	track.visible = true
	var ratio: float = clampf(float(exp) / float(need), 0.0, 1.0)
	var f: ColorRect = track.get_node_or_null("Fill") as ColorRect
	if f != null:
		f.position = Vector2(0.0, 0.0)
		f.size = Vector2(maxf(2.0, roundf(sz.x * ratio)), sz.y)
		f.color = StatPipeline.get_star_color(tier)
	return track


static func _get_dr() -> Node:
	var ml: SceneTree = Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("DataRegistry") if (ml != null and ml.root != null) else null


static func build_detail_data(slot: Dictionary, deck: Array, rd: Node = null) -> Dictionary:
	var pid: String = str(slot.get("plant_id", ""))
	var raw_star: int = clampi(int(slot.get("star", 1)), 1, PlantGrowthService.MAX_TIER)
	var raw_exp: int = maxi(0, int(slot.get("exp", 0)))
	var is_im: bool = (pid == "imitater")
	var eff_pid: String = pid
	var eff_star: int = raw_star
	var eff_exp: int = raw_exp
	var cost_discount: int = 0
	var eff_cd_mult: float = 1.0
	var bonus_mult: float = 1.0
	var imitater_note: String = ""

	var dr: Node = _get_dr()
	if is_im:
		var slot_idx: int = PlantGrowthService.find_plant_slot(deck, pid)
		if slot_idx >= 0:
			var eff: Dictionary = PlantGrowthService.resolve_slot_effective(deck, slot_idx)
			if not eff.is_empty():
				eff_pid = str(eff.get("plant_id", pid))
				eff_star = clampi(int(eff.get("star", raw_star)), 1, PlantGrowthService.MAX_TIER)
				eff_exp = maxi(0, int(eff.get("exp", 0)))
				cost_discount = int(eff.get("cost_discount", 0))
				eff_cd_mult = float(eff.get("cd_mult", 1.0))
				bonus_mult = float(eff.get("bonus_mult", 1.0))
		var t_pd: PlantData = dr.call("get_plant", eff_pid) as PlantData if dr != null else null
		var t_name: String = t_pd.plant_name if t_pd != null else eff_pid
		imitater_note = "仿制 → %s · 生效 %d阶" % [t_name, eff_star]

	var pd: PlantData = dr.call("get_plant", eff_pid) as PlantData if dr != null else null
	var self_pd: PlantData = dr.call("get_plant", pid) as PlantData if dr != null else null
	var p_name: String = self_pd.plant_name if self_pd != null else pid

	var tier_m: float = PlantGrowthService.get_tier_stat_mult(eff_star, eff_exp, eff_pid) * bonus_mult
	var stat_pct: int = int(round((tier_m - 1.0) * 100.0))
	var atk_pct: int = int(round((1.0 - float(PlantGrowthService.TIER_ATK_CD_MULT.get(eff_star, 1.0))) * 100.0))
	var cd_pct: int = int(round((1.0 - float(PlantGrowthService.TIER_CD_MULT.get(eff_star, 1.0)) * eff_cd_mult) * 100.0))

	var stats_parts: Array[String] = []
	stats_parts.append(("攻/血 +%d%%" if stat_pct >= 0 else "攻/血 %d%%") % stat_pct)
	if atk_pct > 0:
		stats_parts.append("间隔 -%d%%" % atk_pct)
	if cd_pct > 0:
		stats_parts.append("冷却 -%d%%" % cd_pct)
	elif cd_pct < 0:
		stats_parts.append("冷却 +%d%%" % (-cd_pct))
	var stats_line: String = " · ".join(stats_parts)

	var sun_line: String = ""
	if pd != null:
		var base_sun: int = pd.sun_cost
		var min_sun: int = 0 if base_sun <= 0 else mini(25, base_sun)
		var eff_sun: int = maxi(min_sun, int(round(StatPipeline.get_plant_stat(pd, "sun_cost", eff_star, 0, eff_exp))) - cost_discount)
		if eff_sun != base_sun:
			sun_line = "阳光消耗：%d → %d" % [base_sun, eff_sun]

	var cur_trait: Dictionary = Tier4BranchService.get_effective_trait(rd, eff_pid, eff_star)
	var next_trait: Dictionary = {}
	if eff_star < PlantGrowthService.MAX_TIER:
		var nt: int = eff_star + 1
		next_trait = Tier4BranchService.get_effective_trait(rd, eff_pid, nt)
		if next_trait.is_empty() and UtilityGrowthHelper.is_utility_plant(eff_pid):
			next_trait = UtilityGrowthHelper.get_preview_trait(eff_pid, eff_star)

	var exp_text: String = ""
	var exp_ratio: float = 1.0
	var upgrade_text: String = ""
	if raw_star >= PlantGrowthService.MAX_TIER:
		exp_text = "已满阶"
		upgrade_text = "已满阶 · 溢出同名卡转 +80 脑细胞 / +20G"
	else:
		var need: int = PlantGrowthService.get_exp_to_next(raw_star, pid)
		var rem: int = maxi(1, need - raw_exp)
		var pod_cost: int = PlantGrowthService.get_pod_upgrade_cost(raw_star, pid)
		var pod_cap: int = ProgressionGateService.get_pod_tier_cap(rd)
		var next_t: int = raw_star + 1
		var pod_note: String = ("培养舱 %dG" % pod_cost) if next_t <= pod_cap else ("培养舱 %dG（第%s幕起）" % [pod_cost, "Ⅱ" if next_t == 3 else "Ⅲ"])
		exp_text = "EXP %d/%d" % [raw_exp, need]
		exp_ratio = clampf(float(raw_exp) / float(maxi(1, need)), 0.0, 1.0)
		upgrade_text = "再获 %d EXP 升至 %d阶 · %s" % [rem, next_t, pod_note]

	return {
		"plant_id": pid,
		"title": p_name,
		"tier": raw_star,
		"eff_tier": eff_star,
		"is_imitater": is_im,
		"imitater_note": imitater_note,
		"exp_text": exp_text,
		"exp_ratio": exp_ratio,
		"stats_line": stats_line,
		"sun_line": sun_line,
		"cur_trait": cur_trait,
		"next_trait": next_trait,
		"upgrade_text": upgrade_text,
		"tier_range_line": "1~4阶倍率：1.00× / 1.22× / 1.48× / 1.80×",
	}
