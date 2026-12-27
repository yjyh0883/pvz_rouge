extends RefCounted
class_name RunModifierHelper



const MAX_BASE_LIVES: = 5
const LAWN_ROWS: = 5
const CARD_CD_ETERNAL_NIGHT_MULT: = 0.75


static func get_mods(rd: Node) -> Dictionary:
	if rd == null:
		return {}
	var v: Variant = rd.get("run_modifiers")
	return v as Dictionary if v is Dictionary else {}


static func _ensure_mods(rd: Node) -> Dictionary:
	if rd == null:
		return {}
	var v: Variant = rd.get("run_modifiers")
	if v is Dictionary:
		return v as Dictionary
	var m: Dictionary = {}
	rd.set("run_modifiers", m)
	return m


static func set_mod(rd: Node, key: String, val: Variant) -> void :
	if rd == null:
		return
	var m: = _ensure_mods(rd)
	m[key] = val


static func get_chip_rerolls(rd: Node) -> int:
	return maxi(0, int(get_mods(rd).get("chip_reroll_count", 0)))


static func inc_chip_rerolls(rd: Node) -> int:
	var n: = get_chip_rerolls(rd) + 1
	set_mod(rd, "chip_reroll_count", n)
	return n


static func reset_chip_rerolls(rd: Node) -> void :
	set_mod(rd, "chip_reroll_count", 0)


static func get_specialty_id(rd: Node) -> String:
	return str(get_mods(rd).get("specialty_id", ""))


static func set_specialty_id(rd: Node, sid: String) -> void :
	set_mod(rd, "specialty_id", sid)
	set_mod(rd, "specialty_pending", false)


static func is_specialty_pending(rd: Node) -> bool:
	return bool(get_mods(rd).get("specialty_pending", false))


static func set_specialty_pending(rd: Node, v: bool) -> void :
	set_mod(rd, "specialty_pending", v)


static func get_removed_mower_rows(rd: Node) -> Array[int]:
	var out: Array[int] = []
	var raw: Variant = get_mods(rd).get("removed_mower_rows", [])
	if raw is Array:
		for rv in (raw as Array):
			var row: = int(rv)
			if row >= 0 and row < LAWN_ROWS and not (row in out):
				out.append(row)
	return out


static func add_removed_mower_rows(rd: Node, rows: Array) -> void :
	var cur: = get_removed_mower_rows(rd)
	for rv in rows:
		var row: = int(rv)
		if row >= 0 and row < LAWN_ROWS and not (row in cur):
			cur.append(row)
	set_mod(rd, "removed_mower_rows", cur)
	if rd != null and rd.get("damaged_mower_rows") is Array:
		var dmg: = rd.get("damaged_mower_rows") as Array
		for i in range(dmg.size() - 1, -1, -1):
			if int(dmg[i]) in cur:
				dmg.remove_at(i)


static func get_blocked_mower_rows(rd: Node) -> Array[int]:
	var out: Array[int] = get_removed_mower_rows(rd)
	if rd != null and rd.get("damaged_mower_rows") is Array:
		for rv in (rd.get("damaged_mower_rows") as Array):
			var row: = int(rv)
			if row >= 0 and row < LAWN_ROWS and not (row in out):
				out.append(row)
	return out


static func get_max_lives(rd: Node) -> int:
	var mods: = get_mods(rd)
	var bonus: = maxi(0, int(mods.get("max_lives_bonus", 0)))
	var pen: = maxi(0, int(mods.get("max_lives_penalty", 0)))
	return clampi(MAX_BASE_LIVES + bonus - pen, 1, VitalityItemEffects.MAX_LIVES_HARD_CAP)


static func add_max_lives_penalty(rd: Node, delta: int) -> void :
	if rd == null or delta <= 0:
		return
	var cur: = maxi(0, int(get_mods(rd).get("max_lives_penalty", 0))) + delta
	set_mod(rd, "max_lives_penalty", cur)
	var cap: = get_max_lives(rd)
	rd.set("run_lives", clampi(int(rd.get("run_lives")), 1, cap))


static func add_max_lives_bonus(rd: Node, delta: int, also_heal: bool = true) -> void :
	if rd == null or delta <= 0:
		return
	var cur: = maxi(0, int(get_mods(rd).get("max_lives_bonus", 0))) + delta
	set_mod(rd, "max_lives_bonus", cur)
	var cap: = get_max_lives(rd)
	var cur_hp: = int(rd.get("run_lives")) + (delta if also_heal else 0)
	rd.set("run_lives", clampi(cur_hp, 1, cap))


static func is_rest_heal_disabled(rd: Node) -> bool:
	return bool(get_mods(rd).get("rest_heal_disabled", false))


static func is_forced_night(rd: Node) -> bool:
	return bool(get_mods(rd).get("forced_night", false))


static func get_shop_price_mult(rd: Node) -> float:
	return maxf(0.5, float(get_mods(rd).get("shop_price_mult", 1.0)))


static func get_card_cd_mult(rd: Node) -> float:
	if rd == null:
		return 1.0
	var br: Variant = rd.get("boss_relics")
	var base: = CARD_CD_ETERNAL_NIGHT_MULT if (br is Array and ("relic_eternal_night" in (br as Array))) else 1.0
	if br is Array and ("relic_fixed_roster" in (br as Array)):
		base *= 0.75
	return base * PowerCurseItemEffects.get_card_cd_mult(rd) * VitalityItemEffects.get_cd_mult(rd)


static func get_duos(rd: Node) -> Array[String]:
	var out: Array[String] = []
	var raw: Variant = get_mods(rd).get("duos", [])
	if raw is Array:
		for dv in (raw as Array):
			var did: = str(dv)
			if did != "" and not (did in out):
				out.append(did)
	return out


static func has_duo(rd: Node, duo_id: String) -> bool:
	return duo_id != "" and (duo_id in get_duos(rd))


static func add_duo(rd: Node, duo_id: String) -> void :
	if rd == null or duo_id == "":
		return
	var cur: = get_duos(rd)
	if not (duo_id in cur):
		cur.append(duo_id)
		set_mod(rd, "duos", cur)


static func apply_battle_start_modifiers(gm: Node, rd: Node, clock_arrival: bool = false) -> void :
	if gm == null or rd == null or not is_forced_night(rd):
		return
	gm.set("sky_sun_interval", 0.0)
	if clock_arrival:
		return
	var bg: = gm.get("background") as TextureRect
	if bg != null:
		var cur_path: = bg.texture.resource_path if bg.texture != null else ""
		var preset: = str(gm.get_meta("active_terrain_preset", ""))
		var resolved: = SceneBackgroundCatalog.resolve_background(cur_path, "night", preset, bg.modulate)
		var tex: = ResourceLoader.load(str(resolved["path"])) as Texture2D
		if tex != null:
			bg.texture = tex
		bg.modulate = resolved["tint"] as Color
	var env: = gm.get("environment_controller") as Node
	if env != null:
		env.set("time_of_day", "night")
		if env.has_method("_apply_weather_state"):
			env.call("_apply_weather_state", true)
		if env.get("soil") != null:
			(env.get("soil") as Object).call("refresh_temperature", gm.get("grid_manager"), str(env.get("current_primary")), "night")
		env.call("queue_redraw")
