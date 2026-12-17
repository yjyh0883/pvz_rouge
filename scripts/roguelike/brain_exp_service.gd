extends RefCounted
class_name BrainExpService

## 大脑等级与脑细胞经验结算服务
## 根据关卡难度（普通/精英/BOSS）、环境气候与是否完美无伤通关计算经验，驱动大脑升级


static func get_wave_difficulty(wave: int, wave_mod: Dictionary, is_boss: bool = false, is_elite: bool = false) -> Dictionary:
	var mod_id := str(wave_mod.get("id", "calm"))
	var w := maxi(1, wave)
	var normal_base := (52 + (w - 1) * 14) if w <= 7 else (136 + (w - 7) * 8)
	if is_boss or mod_id == "boss":
		return {"tier": "boss", "label": "BOSS 关", "base_exp": maxi(260, int(round(float(normal_base) * 1.85)))}
	if is_elite or mod_id == "elite":
		return {"tier": "elite", "label": "精英关", "base_exp": int(round(float(normal_base) * 1.45))}
	if mod_id == "horde":
		return {"tier": "horde", "label": "狂潮关", "base_exp": int(round(float(normal_base) * 1.25))}
	return {"tier": "normal", "label": "普通关", "base_exp": normal_base}


static func settle_wave(wave: int, wave_mod: Dictionary, env_hazard: Dictionary, lives: int, max_lives: int, harvesting: float, mowers_used: int = 0, is_boss: bool = false, is_elite: bool = false) -> Dictionary:
	var diff := get_wave_difficulty(wave, wave_mod, is_boss, is_elite)
	var base_exp := int(diff["base_exp"])
	var env_mult := float(env_hazard.get("exp_mult", env_hazard.get("brain_mult", 1.0))) + WeatherTrinketHelper.get_hazard_exp_mult_bonus(env_hazard)
	var env_bonus := int(round(float(base_exp) * maxf(0.0, env_mult - 1.0)))
	var is_perfect := lives >= max_lives and max_lives > 0 and mowers_used == 0
	var perfect_bonus := int(round(float(base_exp + env_bonus) * 0.40)) if is_perfect else 0
	var harvest_bonus := maxi(0, int(round(harvesting)))
	var total_exp := base_exp + env_bonus + perfect_bonus + harvest_bonus
	var supply_picks := 3 if is_perfect else 2

	return {
		"wave": wave,
		"tier": str(diff["tier"]),
		"difficulty_label": str(diff["label"]),
		"base_exp": base_exp,
		"env_bonus": env_bonus,
		"is_perfect": is_perfect,
		"perfect_bonus": perfect_bonus,
		"harvest_bonus": harvest_bonus,
		"total_exp": total_exp,
		"supply_picks": supply_picks,
	}


static func get_exp_to_next_level(level: int, xp_mult: float = 1.0) -> int:
	var lv := maxi(1, level)
	var raw := 145.0 + float(lv - 1) * 70.0 + pow(float(lv - 1), 1.35) * 18.0
	return maxi(80, int(round(raw * xp_mult)))


static func get_level_stat_bonuses(level: int) -> Dictionary:
	var g := maxi(0, level - 1)
	return {
		"damage_pct": float(g) * 0.05,
		"plant_hp_pct": float(g) * 0.06,
		"sun_efficiency": float(g) * 0.03,
	}


static func get_decompose_exp(star: int, exp: int = 0) -> int:
	return PlantGrowthService.get_decompose_exp(star, exp)
