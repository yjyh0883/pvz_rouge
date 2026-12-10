extends SceneTree

## 数据完整性校验脚本（供 tools/check.sh 或命令行调用）

func _initialize() -> void:
	var errors := 0

	errors += _check_plants()
	errors += _check_zombies()
	errors += _check_heroes()
	errors += _check_items()
	errors += _check_themes_and_maps()

	if errors > 0:
		print("[validate_data] FAIL: %d errors" % errors)
		quit(1)
	else:
		print("[validate_data] PASS: all resources valid")
		quit(0)


func _check_plants() -> int:
	var errs := 0
	var dir := DirAccess.open("res://resources/plants")
	if dir == null:
		print("FAIL: missing resources/plants")
		return 1
	dir.list_dir_begin()
	var f := dir.get_next()
	while f != "":
		if f.ends_with(".tres"):
			var pd := load("res://resources/plants/" + f) as PlantData
			if pd == null or pd.plant_id == "":
				print("FAIL: invalid PlantData ", f); errs += 1
			elif not ResourceLoader.exists("res://scenes/plants/%s.tscn" % pd.plant_id):
				print("FAIL: missing plant scene for ", pd.plant_id); errs += 1
		f = dir.get_next()
	return errs


func _check_zombies() -> int:
	var errs := 0
	var dir := DirAccess.open("res://resources/zombies")
	if dir == null:
		print("FAIL: missing resources/zombies")
		return 1
	dir.list_dir_begin()
	var f := dir.get_next()
	while f != "":
		if f.ends_with(".tres"):
			var zd := load("res://resources/zombies/" + f) as ZombieData
			if zd == null or zd.zombie_id == "" or zd.threat_cost <= 0:
				print("FAIL: invalid ZombieData ", f); errs += 1
			elif not ResourceLoader.exists("res://scenes/zombies/%s.tscn" % zd.zombie_id):
				print("FAIL: missing zombie scene for ", zd.zombie_id); errs += 1
		f = dir.get_next()
	return errs


func _check_heroes() -> int:
	var errs := 0
	var dir := DirAccess.open("res://resources/heroes")
	if dir == null:
		return 1
	dir.list_dir_begin()
	var f := dir.get_next()
	while f != "":
		if f.ends_with(".tres"):
			var hr := load("res://resources/heroes/" + f) as HeroPresetData
			if hr == null or hr.hero_id == "" or hr.initial_cards.is_empty():
				print("FAIL: invalid HeroPresetData ", f); errs += 1
		f = dir.get_next()
	return errs


func _check_items() -> int:
	var errs := 0
	var dir := DirAccess.open("res://resources/items")
	if dir == null:
		return 1
	dir.list_dir_begin()
	var f := dir.get_next()
	while f != "":
		if f.ends_with(".tres"):
			var it := load("res://resources/items/" + f) as ItemData
			if it == null or it.item_id == "" or it.price <= 0:
				print("FAIL: invalid ItemData ", f); errs += 1
		f = dir.get_next()
	return errs


func _check_themes_and_maps() -> int:
	var errs := 0
	var dir := DirAccess.open("res://resources/themes")
	if dir == null:
		return 1
	dir.list_dir_begin()
	var f := dir.get_next()
	while f != "":
		if f.ends_with(".tres"):
			var th := load("res://resources/themes/" + f) as ThemeData
			if th == null or th.theme_id == "":
				print("FAIL: invalid ThemeData ", f); errs += 1
			elif not ResourceLoader.exists("res://resources/maps/%s.tres" % th.battle_map_id):
				print("FAIL: theme %s missing map %s" % [th.theme_id, th.battle_map_id]); errs += 1
		f = dir.get_next()
	return errs
