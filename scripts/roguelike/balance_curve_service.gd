extends RefCounted
class_name BalanceCurveService

## P3 纯数值曲线：不引用 Autoload、场景树或实体，供真实结算与独立抽样共用。


static func get_grade(lives: int, start_lives: int, mowers_used: int) -> String:
	if lives >= start_lives and start_lives > 0:
		return "S" if mowers_used == 0 else "A"
	return "B"


static func get_base_gold(wave: int, mod_id: String, diff_mult: float = 1.0, pricing_wave: int = -1) -> int:
	var w := maxi(1, wave)
	var pw := pricing_wave if pricing_wave > 0 else w
	var raw_base := 28.0 + float(mini(pw, 24) - 1) * 5.0
	if mod_id == "boss":
		raw_base = ceil(raw_base * 1.90)
	elif mod_id in ["elite", "horde"]:
		raw_base = ceil(raw_base * 1.45)
	return int(round(raw_base * diff_mult))


static func get_performance_gold(base_gold: int, grade: String) -> int:
	var mult := 0.20 if grade == "S" else (0.10 if grade == "A" else 0.0)
	return int(round(float(base_gold) * mult))


static func get_base_exp(wave: int, mod_id: String, is_boss: bool = false, is_elite: bool = false) -> int:
	var w := maxi(1, wave)
	var normal_base := (52 + (w - 1) * 14) if w <= 7 else (136 + (w - 7) * 8)
	if is_boss or mod_id == "boss":
		return maxi(260, int(round(float(normal_base) * 1.85)))
	if is_elite or mod_id == "elite":
		return int(round(float(normal_base) * 1.45))
	if mod_id == "horde":
		return int(round(float(normal_base) * 1.25))
	return normal_base


static func get_performance_exp(base_exp: int, env_bonus: int, grade: String) -> int:
	var mult := 0.20 if grade == "S" else (0.10 if grade == "A" else 0.0)
	return int(round(float(base_exp + env_bonus) * mult))


static func get_rest_heal(_act: int, max_lives: int, ascension_level: int = 0) -> int:
	return mini(max_lives, 1 if ascension_level >= 5 else 2)


static func get_rest_cells(act: int) -> int:
	return 120 + 60 * (clampi(act, 1, 3) - 1)


static func get_treasure_rewards(act: int) -> Dictionary:
	var a := clampi(act, 1, 3)
	return {"gold": 85, "cells": 140 + 70 * (a - 1)}
