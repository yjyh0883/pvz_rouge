extends RefCounted
class_name HeavyOrdnanceService

## 重装弹道（6件套）运行时服务：仅服务直射射手、投手及前线防御/压杀，完全排除蘑菇/追踪/多向/手动炮（零 Autoload 静态引用）

const ITEM_IDS: Array[String] = [
	"lead_pea_clip",
	"cast_iron_counterweight",
	"heavy_muzzle_brake",
	"tungsten_rifling",
	"frontline_anchor_sandbag",
	"newton_gravity_apple",
]
const EXCLUDED_SPECIAL_IDS: Array[String] = [
	"fume_shroom",
	"puff_shroom",
	"sea_shroom",
	"gloom_shroom",
	"starfruit",
	"cattail",
	"cob_cannon",
	"scaredy_shroom", "split_pea",
]
const CRUSHER_IDS: Array[String] = ["squash", "potato_mine"]
const MAX_WEIGHT_PCT: float = 1.80
const FULL_ROW_BASE_RANGE: float = 900.0
const MIN_RANGE_PX: float = 250.0
const BRAKE_MAX_DIST_PX: float = 350.0

static var _shot_counters: Dictionary = {}


static func reset_wave_counters() -> void:
	_shot_counters.clear()


static func is_heavy_item(item_id: String) -> bool:
	return item_id in ITEM_IDS


static func count_owned_items(rd: Node = null) -> int:
	if IZombieMode.is_active():
		return 0
	var cnt: int = 0
	for iid: String in ITEM_IDS:
		if ItemRelicBonusHelper.has_item(iid, rd):
			cnt += 1
	return cnt


static func classify_plant(pd: Resource) -> String:
	if pd == null:
		return ""
	var pid: String = str(pd.get("plant_id"))
	if pid in EXCLUDED_SPECIAL_IDS:
		return ""
	if bool(pd.get("lobbed_projectile")):
		return "lobbed"
	var ptype: String = str(pd.get("plant_type"))
	var proj: String = str(pd.get("projectile_scene"))
	if ptype == "attacker" and proj != "":
		return "shooter"
	if pid in CRUSHER_IDS:
		return "crusher"
	var tags_v: Variant = pd.get("tags")
	if tags_v is Array and ("defender" in (tags_v as Array)):
		return "defender"
	return ""


static func get_profile_for_data(pd: Resource, rd: Node = null) -> Dictionary:
	var cat: String = classify_plant(pd)
	var prof: Dictionary = {
		"category": cat,
		"weight_pct": 0.0,
		"damage_mult": 1.0,
		"range_mult": 1.0,
		"armor_add": 0.0,
		"ballistic_drop": false,
		"shrapnel_r": 0.0,
		"shrapnel_ratio": 0.0,
		"lob_descent_mult": 1.0,
		"lob_splash_mult": 1.0,
		"lob_min_splash_r": 0.0,
		"lob_min_splash_ratio": 0.0,
		"lob_stun": 0.0,
		"brake_slow": 0.0,
		"brake_slow_dur": 0.0,
		"brake_kb_px": 0.0,
		"brake_max_dist": 0.0,
		"gravity_zone": false,
		"fifth_crit": false,
	}
	if IZombieMode.is_active() or pd == null or cat == "":
		return prof
	var is_proj_cat: bool = cat in ["shooter", "lobbed"]
	var w: float = 0.0
	var dmg_add: float = 0.0
	var rm: float = 1.0
	var armor_add: float = 0.0

	if cat == "shooter" and ItemRelicBonusHelper.has_item("lead_pea_clip", rd):
		w += 0.35
		dmg_add += 0.24
		rm *= 0.78
		armor_add += 0.15
		prof["ballistic_drop"] = true
	if cat == "lobbed" and ItemRelicBonusHelper.has_item("cast_iron_counterweight", rd):
		w += 0.45
		dmg_add += 0.28
		rm *= 0.72
		prof["lob_descent_mult"] = 1.20
		prof["lob_splash_mult"] = 1.20
		prof["lob_min_splash_r"] = 45.0
		prof["lob_min_splash_ratio"] = 0.40
	if is_proj_cat and ItemRelicBonusHelper.has_item("heavy_muzzle_brake", rd):
		w += 0.35
		dmg_add += 0.22
		rm *= 0.80
		if cat == "shooter":
			prof["ballistic_drop"] = true
		prof["brake_slow"] = 0.18
		prof["brake_slow_dur"] = 1.5
		prof["brake_kb_px"] = 10.0
		prof["brake_max_dist"] = BRAKE_MAX_DIST_PX
	if is_proj_cat and ItemRelicBonusHelper.has_item("tungsten_rifling", rd):
		w += 0.60
		dmg_add += 0.40
		rm *= 0.68
		if cat == "shooter":
			prof["ballistic_drop"] = true
			prof["shrapnel_r"] = 55.0
			prof["shrapnel_ratio"] = 0.30
			armor_add += 0.20
		elif cat == "lobbed":
			prof["lob_stun"] = 0.45
	var has_newton: bool = is_proj_cat and ItemRelicBonusHelper.has_item("newton_gravity_apple", rd)
	if has_newton:
		w += 0.50
		rm *= 0.85
		prof["gravity_zone"] = true
		prof["fifth_crit"] = true
		if cat == "shooter":
			prof["ballistic_drop"] = true

	w = minf(MAX_WEIGHT_PCT, w)
	var cnt: int = count_owned_items(rd)
	if cnt >= 2 and w > 0.0:
		armor_add += 0.15
	if cnt >= 3 and w > 0.0:
		armor_add += 0.10
	var newton_mult: float = (1.0 + minf(0.60, (w / 0.10) * 0.04)) if (has_newton and w > 0.0) else 1.0
	prof["weight_pct"] = w
	prof["range_mult"] = rm
	prof["armor_add"] = armor_add
	prof["damage_mult"] = (1.0 + dmg_add) * newton_mult
	return prof


static func is_behind_defender(plant: Node) -> bool:
	if plant == null or not plant.is_inside_tree():
		return false
	var gp_v: Variant = plant.get("grid_pos")
	if not (gp_v is Vector2i):
		return false
	var gp: Vector2i = gp_v as Vector2i
	var grid: Node = plant.get_tree().get_first_node_in_group("grid_manager")
	if grid == null or not grid.has_method("get_cell"):
		return false
	var cell: Node = grid.call("get_cell", gp.y, gp.x + 1) as Node
	if cell == null:
		return false
	for slot_name: String in ["current_plant", "shell_plant"]:
		var fp: Node = cell.get(slot_name) as Node
		if fp != null and is_instance_valid(fp) and bool(fp.get("is_active")):
			var fpd: Resource = fp.get("plant_data") as Resource
			var tags_v: Variant = fpd.get("tags") if fpd != null else null
			if tags_v is Array and ("defender" in (tags_v as Array)):
				return true
	return false


static func get_plant_stat_mult(plant: Node, stat: String, rd: Node = null) -> float:
	if IZombieMode.is_active() or plant == null:
		return 1.0
	var pd: Resource = plant.get("plant_data") as Resource
	if pd == null:
		return 1.0
	var prof: Dictionary = get_profile_for_data(pd, rd)
	var cat: String = str(prof["category"])
	var has_sandbag: bool = ItemRelicBonusHelper.has_item("frontline_anchor_sandbag", rd)
	if stat == "max_health":
		return 1.30 if (has_sandbag and cat == "defender") else 1.0
	if stat == "explosion_damage":
		return 1.30 if (has_sandbag and cat == "crusher") else 1.0
	if stat == "attack_damage":
		var m: float = float(prof["damage_mult"])
		if has_sandbag and float(prof["weight_pct"]) >= 0.30 and is_behind_defender(plant):
			m *= 1.12
		return m
	if stat == "attack_cooldown":
		if has_sandbag and float(prof["weight_pct"]) >= 0.30 and is_behind_defender(plant):
			return 1.0 / 1.08
		return 1.0
	return 1.0


static func adjust_effective_range(plant: Node, base_range: float, rd: Node = null) -> float:
	if IZombieMode.is_active() or plant == null:
		return base_range
	var prof: Dictionary = get_profile_for_data(plant.get("plant_data") as Resource, rd)
	var rm: float = float(prof["range_mult"])
	if rm >= 0.999:
		return base_range
	if base_range <= 0.0 or base_range >= FULL_ROW_BASE_RANGE:
		return maxf(MIN_RANGE_PX, FULL_ROW_BASE_RANGE * rm)
	return maxf(MIN_RANGE_PX, base_range * rm)


static func apply_to_projectile(plant: Node, proj: Node, rd: Node = null) -> void:
	if IZombieMode.is_active() or plant == null or proj == null:
		return
	var prof: Dictionary = get_profile_for_data(plant.get("plant_data") as Resource, rd)
	var w: float = float(prof["weight_pct"])
	if w <= 0.0:
		return
	var armor_add: float = float(prof["armor_add"])
	if armor_add > 0.0:
		proj.set("armor_damage_mult", float(proj.get("armor_damage_mult")) + armor_add)
	if bool(prof["fifth_crit"]):
		var pid_inst: int = plant.get_instance_id()
		var cnt: int = int(_shot_counters.get(pid_inst, 0)) + 1
		_shot_counters[pid_inst] = cnt
		if cnt % 5 == 0:
			proj.set_meta("heavy_guaranteed_crit", true)
	proj.set_meta("_heavy_fx", {
		"source_x": (plant as Node2D).position.x if plant is Node2D else 0.0,
		"shrapnel_r": float(prof["shrapnel_r"]),
		"shrapnel_ratio": float(prof["shrapnel_ratio"]),
		"lob_stun": float(prof["lob_stun"]),
		"brake_slow": float(prof["brake_slow"]),
		"brake_slow_dur": float(prof["brake_slow_dur"]),
		"brake_kb_px": float(prof["brake_kb_px"]),
		"brake_max_dist": float(prof["brake_max_dist"]),
		"gravity_zone": bool(prof["gravity_zone"]),
		"weight_pct": w,
	})
	if bool(proj.get("is_lobbed")):
		var lob_v: Variant = proj.get("_lob")
		if lob_v != null and lob_v is Object and "descent_speed_mult" in lob_v:
			(lob_v as Object).set("descent_speed_mult", maxf(1.0, float(prof["lob_descent_mult"])))
		var sr: float = float(proj.get("splash_radius"))
		if float(prof["lob_splash_mult"]) > 1.0 and sr > 0.0:
			proj.set("splash_radius", sr * float(prof["lob_splash_mult"]))
		elif float(prof["lob_min_splash_r"]) > 0.0 and sr <= 0.0:
			proj.set("splash_radius", float(prof["lob_min_splash_r"]))
			proj.set("splash_damage_ratio", float(prof["lob_min_splash_ratio"]))
	elif bool(prof["ballistic_drop"]) and not bool(proj.get("is_focused")) and (proj.get("custom_dir") is Vector2) and (proj.get("custom_dir") as Vector2) == Vector2.ZERO and (proj is Node2D):
		var eff_r: float = float(plant.call("_get_effective_range")) if plant.has_method("_get_effective_range") else adjust_effective_range(plant, FULL_ROW_BASE_RANGE, rd)
		HeavyBallisticHelper.setup_straight_drop(proj as Node2D, plant, eff_r, w)
	HeavyEffortAnimHelper.scale_heavy_projectile(proj, w)


static func on_projectile_hit(proj: Node, zombie: Node, final_dmg: float, _is_crit: bool) -> void:
	if proj == null or not proj.has_meta("_heavy_fx"):
		return
	var fx: Dictionary = proj.get_meta("_heavy_fx") as Dictionary
	if float(fx.get("shrapnel_r", 0.0)) > 0.0:
		trigger_shrapnel(proj as Node2D, zombie, float(proj.get("damage")), fx)
	HeavyOrdnanceEffects.apply_hit_controls(proj, zombie, fx)


static func trigger_shrapnel(proj: Node2D, primary_zombie: Node, base_dmg: float, fx: Dictionary) -> void:
	HeavyOrdnanceEffects.trigger_shrapnel(proj, primary_zombie, base_dmg, fx)


static func cap_defender_crush_damage(plant: Node, raw_dmg: float, rd: Node = null) -> float:
	return HeavyOrdnanceEffects.cap_defender_crush_damage(plant, raw_dmg, rd)


static func is_gravity_suppressed(zb: Node) -> bool:
	return HeavyOrdnanceEffects.is_gravity_suppressed(zb)


static func apply_gravity_mark(zb: Node, duration_ms: int = 450) -> void:
	HeavyOrdnanceEffects.apply_gravity_mark(zb, duration_ms)


static func tick_zombie_gravity(zb: Node, delta: float) -> void:
	HeavyOrdnanceEffects.tick_zombie_gravity(zb, delta)
