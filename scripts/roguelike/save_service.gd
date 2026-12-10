extends RefCounted
class_name SaveService

## 极简局外记录存档（零永久数值养成树，仅存解锁与最高波次）

const SAVE_PATH := "user://pvz_brotato_save.cfg"


static func _load_cfg() -> ConfigFile:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	return cfg


static func record_run(victory: bool) -> void:
	var cfg := _load_cfg()
	var wave_reached := clampi(RunData.current_wave, 1, RunData.max_waves)
	var prev_best := int(cfg.get_value("progress", "best_wave", 0))
	if wave_reached > prev_best:
		cfg.set_value("progress", "best_wave", wave_reached)

	var tkey := "best_wave_" + RunData.selected_theme_id
	var prev_tbest := int(cfg.get_value("progress", tkey, 0))
	if wave_reached > prev_tbest:
		cfg.set_value("progress", tkey, wave_reached)

	if victory:
		var clears := int(cfg.get_value("progress", "total_clears", 0)) + 1
		cfg.set_value("progress", "total_clears", clears)
		var heroes: Array = cfg.get_value("progress", "cleared_heroes", [])
		if RunData.selected_hero_id not in heroes:
			heroes.append(RunData.selected_hero_id)
			cfg.set_value("progress", "cleared_heroes", heroes)

	cfg.save(SAVE_PATH)


static func get_theme_best_wave(theme_id: String) -> int:
	var cfg := _load_cfg()
	return int(cfg.get_value("progress", "best_wave_" + theme_id, 0))


static func is_hero_cleared(hero_id: String) -> bool:
	var cfg := _load_cfg()
	var heroes: Array = cfg.get_value("progress", "cleared_heroes", [])
	return hero_id in heroes


static func get_total_clears() -> int:
	var cfg := _load_cfg()
	return int(cfg.get_value("progress", "total_clears", 0))
