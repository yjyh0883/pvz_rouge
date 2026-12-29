extends RefCounted
class_name PowerCurseItemEffects



const POWER_ITEM_IDS: Array[String] = ["gilded_metronome", "botanist_codex", "overdrive_prism", "reaper_sickle", "collector_crown", "sun_supernova"]
const CURSE_ITEM_IDS: Array[String] = ["curse_iron_carapace", "curse_warlord_horn", "curse_tax_collector", "curse_frost_shackle", "curse_chaos_eclipse"]
const GOLD_BULLET_CAP: = 30
const GOLD_BULLET_THRESHOLD: = 150
const SUPERNOVA_SUN_GATE: = 300
const SUPERNOVA_POOL_STEP: = 50
const SUPERNOVA_TRUE_DMG: = 180.0
const SUPERNOVA_DMG_SCALE: = 0.60
const SUPERNOVA_ICD_MS: = 800
const OVERDRIVE_SPLASH_PX: = 120.0
const OVERDRIVE_SPLASH_RATIO: = 0.4
const REAPER_WINDOW_MS: = 1500
const REAPER_FRENZY_MS: = 4000
const REAPER_ICD_MS: = 6000

static var _recent_kills_ms: Array[int] = []
static var _frenzy_until_ms: int = -1
static var _frenzy_cd_until_ms: int = -1
static var _supernova_cd_until_ms: int = -1
static var _gold_bullet_count: int = 0
static var _gold_bullet_earned: int = 0

static func _tree() -> SceneTree:
	var ml: = Engine.get_main_loop()
	return ml as SceneTree if ml is SceneTree else null

static func _rd(run_data: Node = null) -> Node:
	if run_data != null and is_instance_valid(run_data): return run_data
	var t: = _tree()
	return t.root.get_node_or_null("RunData") if t != null else null

static func _has(item_id: String, rd: Node = null) -> bool: return ItemRelicBonusHelper.has_item(item_id, rd)
static func is_power_item_id(iid: String) -> bool: return iid in POWER_ITEM_IDS
static func is_curse_id(iid: String) -> bool: return iid in CURSE_ITEM_IDS
static func is_curse_item(it: ItemData) -> bool: return it != null and (it.is_curse or is_curse_id(it.item_id))
static func is_pool_excluded(it: ItemData) -> bool: return it == null or it.ending_route_id != "" or is_curse_item(it)
static func is_unique_power_or_curse(iid: String) -> bool: return is_power_item_id(iid) or is_curse_id(iid)

static func reset_wave_counters(rd: Node = null) -> void :
	_recent_kills_ms.clear();_frenzy_until_ms = -1;_frenzy_cd_until_ms = -1;_supernova_cd_until_ms = -1
	_gold_bullet_count = 0;_gold_bullet_earned = 0
	var r: = _rd(rd)
	if r != null:
		RunModifierHelper.set_mod(r, "gold_bullet_count", 0)
		RunModifierHelper.set_mod(r, "gold_bullet_earned", 0)


static func get_stat_bonuses(rd: Node = null) -> Dictionary:
	var r: = _rd(rd)
	var out: = {"damage_pct": 0.0, "attack_speed_pct": 0.0, "plant_hp_pct": 0.0}
	if r == null or IZombieMode.is_active():
		return out
	var owned_v: Variant = r.get("owned_items")
	var owned: Array = owned_v if owned_v is Array else []
	if owned.is_empty():
		return out
	if "gilded_metronome" in owned:
		var gold: = maxi(0, int(r.get("gold")))
		var steps: int = int(gold / 10)
		var bonus: float = mini(steps, 20) * 0.035 + maxi(0, steps - 20) * 0.02
		out["attack_speed_pct"] = float(out["attack_speed_pct"]) + minf(1.4, bonus)
	if "botanist_codex" in owned:
		var unique_pids: = _count_unique_deck_plants(r)
		out["damage_pct"] = float(out["damage_pct"]) + float(mini(12, unique_pids)) * 0.06
	if "reaper_sickle" in owned:
		var kills: = maxi(0, int(r.get("total_zombies_killed")))
		out["damage_pct"] = float(out["damage_pct"]) + minf(0.9, float(int(kills / 20)) * 0.02)
		if _frenzy_until_ms > BattleClock.now_ms():
			out["attack_speed_pct"] = float(out["attack_speed_pct"]) + 0.35
	if "collector_crown" in owned:
		var relics_v: Variant = r.get("boss_relics")
		var relic_n: = (relics_v as Array).size() if relics_v is Array else 0
		var non_curse_other: = 0
		var curse_n: = 0
		for ov in owned:
			var oid: = str(ov)
			if is_curse_id(oid):
				curse_n += 1
			elif oid != "collector_crown":
				non_curse_other += 1
		var score: = mini(20, non_curse_other + relic_n + curse_n * 2)
		out["damage_pct"] = float(out["damage_pct"]) + float(score) * 0.04
		out["attack_speed_pct"] = float(out["attack_speed_pct"]) + float(score) * 0.03
		out["plant_hp_pct"] = float(out["plant_hp_pct"]) + float(score) * 0.05
	return out


static func _count_unique_deck_plants(rd: Node) -> int:
	var seen: Dictionary = {}
	var deck_v: Variant = rd.get("deck")
	if deck_v is Array:
		for sv in (deck_v as Array):
			if sv is Dictionary:
				var pid: = str((sv as Dictionary).get("plant_id", ""))
				if pid != "":
					seen[pid] = true
	return seen.size()


static func get_card_cd_mult(rd: Node = null) -> float:
	var r: = _rd(rd)
	if r == null or IZombieMode.is_active():
		return 1.0
	var mult: = 1.0
	if _has("botanist_codex", r):
		var total_stars: = 0
		var deck_v: Variant = r.get("deck")
		if deck_v is Array:
			for sv in (deck_v as Array):
				if sv is Dictionary:
					total_stars += maxi(1, int((sv as Dictionary).get("star", 1)))
		var red: = minf(0.36, float(int(total_stars / 3)) * 0.04)
		mult *= (1.0 - red)
	if _has("curse_frost_shackle", r):
		mult *= 1.25
	return mult


static func get_card_sun_cost_delta(rd: Node = null) -> float:
	var r: = _rd(rd)
	if r == null or not _has("botanist_codex", r):
		return 0.0
	var t4_cnt: = 0
	var deck_v: Variant = r.get("deck")
	if deck_v is Array:
		for sv in (deck_v as Array):
			if sv is Dictionary and int((sv as Dictionary).get("star", 1)) >= 4:
				t4_cnt += 1
	return -15.0 if t4_cnt >= 3 else 0.0


static func get_crit_cap(rd: Node = null) -> float:
	return 1.0 if _has("overdrive_prism", rd) else 0.75


static func get_crit_overflow(crit_raw: float, rd: Node = null) -> float:
	if not _has("overdrive_prism", rd) or crit_raw <= 1.0:
		return 0.0
	return crit_raw - 1.0


static func get_overdrive_crit_dmg_bonus(overflow: float) -> float:
	return maxf(0.0, overflow) * 2.5


static func on_crit_overdrive(proj: Node, zombie: Node, final_dmg: float, overflow: float) -> bool:
	if proj == null or zombie == null or not is_instance_valid(zombie) or overflow <= 0.0:
		return false
	var z2d: = zombie as Node2D
	var tree: = _tree()
	if z2d == null or tree == null:
		return false
	var splash_dmg: = final_dmg * OVERDRIVE_SPLASH_RATIO
	for zv in tree.get_nodes_in_group("zombies"):
		var oz: = zv as Node2D
		if oz != null and is_instance_valid(oz) and oz != zombie and bool(oz.get("is_active")):
			if oz.position.distance_to(z2d.position) <= OVERDRIVE_SPLASH_PX:
				oz.call("take_damage", splash_dmg, "burn")
	var parent: = proj.get_parent()
	if parent != null and not (zombie.has_method("is_hidden_in_fog") and bool(zombie.call("is_hidden_in_fog"))):
		FeedbackFX.spawn_ring_burst(parent, z2d.position, Color(1.0, 0.24, 0.16, 0.9), OVERDRIVE_SPLASH_PX * 0.85, 0.24)
	return true


static func tag_shot_projectile(_plant: Node, proj: Node, rd: Node = null) -> bool:
	var r: = _rd(rd)
	if proj == null or r == null or not _has("gilded_metronome", r):
		return false
	_gold_bullet_count += 1
	RunModifierHelper.set_mod(r, "gold_bullet_count", _gold_bullet_count)
	if int(r.get("gold")) >= GOLD_BULLET_THRESHOLD and (_gold_bullet_count % 5 == 0):
		proj.set_meta("gold_bullet", true)
		proj.set("damage", float(proj.get("damage")) * 1.5)
		if proj is CanvasItem:
			(proj as CanvasItem).modulate = Color(1.35, 1.15, 0.35, 1.0)
		return true
	return false


static func on_gold_bullet_hit(zombie: Node, rd: Node = null) -> int:
	var r: = _rd(rd)
	if r == null or _gold_bullet_earned >= GOLD_BULLET_CAP:
		return 0
	_gold_bullet_earned += 1
	RunModifierHelper.set_mod(r, "gold_bullet_earned", _gold_bullet_earned)
	if r.has_method("add_gold"):
		r.call("add_gold", 1)
	if zombie is Node2D and zombie.get_parent() != null and not (zombie.has_method("is_hidden_in_fog") and bool(zombie.call("is_hidden_in_fog"))):
		FeedbackFX.spawn_floating_text(zombie.get_parent(), (zombie as Node2D).position + Vector2(0, -56), "+1G", Color(1.0, 0.88, 0.22), 14)
	return 1


static func on_zombie_killed(gm: Node, _zombie: Node, rd: Node = null) -> bool:
	if _zombie != null and bool(_zombie.get_meta("boss_summon_no_farm", false)):
		return false
	var r: = _rd(rd)
	if r == null or not _has("reaper_sickle", r):
		return false
	var now_ms: = BattleClock.now_ms()
	_recent_kills_ms.append(now_ms)
	while not _recent_kills_ms.is_empty() and now_ms - _recent_kills_ms[0] > REAPER_WINDOW_MS:
		_recent_kills_ms.remove_at(0)
	if _recent_kills_ms.size() >= 3 and now_ms >= _frenzy_cd_until_ms:
		_recent_kills_ms.clear()
		_frenzy_until_ms = now_ms + REAPER_FRENZY_MS
		_frenzy_cd_until_ms = now_ms + REAPER_ICD_MS
		BattleSunService.grant_refund(15)
		if gm != null and gm.get("hud") != null and (gm.get("hud") as Node).has_method("show_toast"):
			(gm.get("hud") as Node).call("show_toast", "收割狂热 +35%速 +15☀", Color(1.0, 0.42, 0.36))
		return true
	return false


static func is_reaper_frenzy_active() -> bool:
	return _frenzy_until_ms > BattleClock.now_ms()


static func on_sun_collected(gm: Node, amount: int, rd: Node = null) -> int:
	var r: = _rd(rd)
	if r == null or gm == null or amount <= 0 or not _has("sun_supernova", r): return 0
	var cur_sun_v: Variant = gm.get("current_sun")
	if cur_sun_v == null or int(cur_sun_v) < SUPERNOVA_SUN_GATE: return 0
	var pool: = int(RunModifierHelper.get_mods(r).get("supernova_pool", 0)) + amount
	RunModifierHelper.set_mod(r, "supernova_pool", pool)
	if pool < SUPERNOVA_POOL_STEP or BattleClock.now_ms() < _supernova_cd_until_ms: return 0
	if not _drop_solar_flare(gm): return 0
	RunModifierHelper.set_mod(r, "supernova_pool", maxi(0, pool - SUPERNOVA_POOL_STEP))
	_supernova_cd_until_ms = BattleClock.now_ms() + SUPERNOVA_ICD_MS
	return 1


static func _drop_solar_flare(gm: Node) -> bool:
	var tree: = _tree()
	if tree == null: return false
	var target: Node2D = null
	var best_hp: = -1.0
	for zv in tree.get_nodes_in_group("zombies"):
		var z: = zv as Node2D
		if z == null or not is_instance_valid(z) or not bool(z.get("is_active")): continue
		var total_hp: = float(z.get("current_health")) + float(z.get("current_armor_health"))
		if total_hp > best_hp: best_hp = total_hp; target = z
	if target == null: return false
	var tpos: = target.position
	var flare_dmg: = maxf(20.0, SUPERNOVA_TRUE_DMG * (1.0 + float(StatPipeline.get_total_stats().get("damage_pct", 0.0)) * SUPERNOVA_DMG_SCALE))
	for zv: Node in tree.get_nodes_in_group("zombies").duplicate():
		var victim: = zv as Node2D
		if not is_instance_valid(victim) or not bool(victim.get("is_active")) or victim.position.distance_to(tpos) > 96.0: continue
		victim.set_meta("early_boss_damage_cap", 0.50)
		victim.call("take_damage", flare_dmg, "true")
		if is_instance_valid(victim) and victim.has_meta("early_boss_damage_cap"): victim.remove_meta("early_boss_damage_cap")
		if not is_instance_valid(victim) or not bool(victim.get("is_active")): continue
		var burn: = victim.create_tween()
		for _i in range(3):
			burn.tween_interval(1.0)
			burn.tween_callback( func() -> void :
				if is_instance_valid(victim) and bool(victim.get("is_active")): victim.call("take_damage", 15.0, "burn"))
	FeedbackFX.spawn_solar_bolt(gm, tpos)
	FeedbackFX.spawn_ring_burst(gm, tpos, Color(1.0, 0.72, 0.18, 0.95), 96.0, 0.3)
	FeedbackFX.spawn_floating_text(gm, tpos + Vector2(0, -48), "耀斑 %d" % int(round(flare_dmg)), Color(1.0, 0.86, 0.24), 18)
	if gm is Node2D: FeedbackFX.shake_node(gm as Node2D, 4.5, 0.22)
	return true

static func apply_iron_carapace(zb: Node, rd: Node = null) -> void : CurseItemEffects.apply_iron_carapace(zb, rd)
static func get_armor_hit_mult(damage_type: String, rd: Node = null) -> float: return CurseItemEffects.get_armor_hit_mult(damage_type, rd)
static func get_extra_elites_bonus(rd: Node = null) -> int: return CurseItemEffects.get_extra_elites_bonus(rd)
static func should_spawn_horn_elite(rng: RandomNumberGenerator, rd: Node = null) -> bool: return CurseItemEffects.should_spawn_horn_elite(rng, rd)
static func get_start_sun_penalty(rd: Node = null) -> int: return CurseItemEffects.get_start_sun_penalty(rd)
static func get_shop_price_mult(rd: Node = null) -> float: return CurseItemEffects.get_shop_price_mult(rd)
static func apply_tax_after_wave(rd: Node) -> int: return CurseItemEffects.apply_tax_after_wave(rd)
static func get_prep_delay_penalty(rd: Node = null) -> float: return CurseItemEffects.get_prep_delay_penalty(rd)
static func on_plant_died_shackle(plant: Node, by_combat: bool, rd: Node = null) -> bool: return CurseItemEffects.on_plant_died_shackle(plant, by_combat, rd)
static func is_eclipse_active(rd: Node = null) -> bool: return CurseItemEffects.is_eclipse_active(rd)
static func get_zombie_speed_mult(rd: Node = null) -> float: return CurseItemEffects.get_zombie_speed_mult(rd)
static func replace_clear_weather(primary: String, overlay: String, is_cold: bool, rng: RandomNumberGenerator) -> Dictionary: return CurseItemEffects.replace_clear_weather(primary, overlay, is_cold, rng)
static func get_weather_tick_mult(rd: Node = null) -> float: return CurseItemEffects.get_weather_tick_mult(rd)
