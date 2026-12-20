extends RefCounted
class_name LevelUpChoiceService

## 四种用途先各自选取，再随机排列，双核只占转向位。
static func roll(rd: Node, count: int, wave: int, level: int, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if count <= 0:
		return out
	var main: String = str(BuildArchetypeService.detect_archetype(rd)["primary_id"])
	var primary: Array[Dictionary] = []
	var pivot: Array[Dictionary] = []
	for src: Dictionary in BuildArchetypeService.BUILD_CHIPS:
		var chip: Dictionary = src.duplicate(true)
		chip.merge({"kind": "mutator", "stat": "mutator", "val": 1.0, "arch_name": BuildArchetypeService.ARCHETYPES[str(chip["arch"])]["name"]})
		if str(chip["arch"]) == main:
			primary.append(chip)
		else:
			pivot.append(chip)
	RunRngService.shuffle_array(primary, rng)
	RunRngService.shuffle_array(pivot, rng)
	_add(out, primary[0], "primary")
	# 大脑升级专属特性：有可用特性时优先占据转向位，让每个大脑随等级成长出不同特性
	var brain_choice: Dictionary = {}
	if rd != null:
		var actual_lv: int = mini(level, int(rd.get("player_level"))) if rd.get("player_level") != null else level
		var bt := BrainLevelTraitService.roll_available_trait(rd, actual_lv)
		if not bt.is_empty():
			var bid := BrainTraitService.get_active_brain_id(rd)
			var bname := str(BrainTraitCatalog.get_trait(bid).get("name", "大脑"))
			brain_choice = BrainLevelTraitService.make_choice_card(bt, bname)
	if not brain_choice.is_empty():
		_add(out, brain_choice, "pivot")
	else:
		var duo: Dictionary = {}
		if rng.randf() < 0.45:
			duo = DuoSynergyService.roll_eligible_duo(rd, rng)
		_add(out, duo if not duo.is_empty() else pivot[0], "pivot")

	var common: Array[Dictionary] = []
	var rare: Array[Dictionary] = []
	var epic: Array[Dictionary] = []
	for src: Dictionary in ShopCatalog.LEVEL_UP_POOL:
		if not is_useful(rd, src):
			continue
		var rarity: String = str(src.get("rarity", "common"))
		var eligible: bool = wave >= int(src.get("min_wave", 1)) or level >= int(src.get("min_level", 1))
		if rarity == "epic":
			eligible = wave >= int(src.get("min_wave", 1)) and level >= int(src.get("min_level", 1))
		if rarity == "common":
			common.append(src.duplicate(true))
		elif eligible and rarity == "rare":
			rare.append(src.duplicate(true))
		elif eligible:
			epic.append(src.duplicate(true))
	for pool: Array[Dictionary] in [common, rare, epic]:
		RunRngService.shuffle_array(pool, rng)
		PlantUsageTracker.sort_chips_by_usage(rd, pool, rng)
	var rare_on: bool = wave >= 5 or (wave >= 3 and rng.randf() < 0.60)
	_add_general(out, rare if rare_on and not rare.is_empty() else common, "general")
	var purple_on: bool = wave >= 5 and not epic.is_empty() and rng.randf() < (0.20 if wave >= 15 else 0.15)
	_add_general(out, epic if purple_on else common, "general")
	for src: Dictionary in common:
		if out.size() >= count:
			break
		_add_general(out, [src], "general")
	if out.size() > count:
		out.resize(count)
	RunRngService.shuffle_array(out, rng)
	return out


static func is_useful(rd: Node, chip: Dictionary) -> bool:
	if rd == null:
		return true
	var stat: String = str(chip.get("stat", ""))
	if stat == "sun_efficiency" and BrainTraitService.get_active_brain_id(rd) == "warlord":
		return false
	if stat == "crit_chance":
		var raw: float = float((rd.get("stats") as Dictionary).get("crit_chance", 0.0))
		if raw >= BrainTraitService.get_crit_cap(rd):
			return false
	return true


static func _add(out: Array[Dictionary], src: Dictionary, role: String) -> void:
	var copy: Dictionary = src.duplicate(true)
	copy["slot_role"] = role
	out.append(copy)


static func _add_general(out: Array[Dictionary], pool: Array[Dictionary], role: String) -> void:
	for src: Dictionary in pool:
		var exists: bool = false
		for picked: Dictionary in out:
			if str(picked.get("title", "")) == str(src.get("title", "")):
				exists = true
				break
		if exists:
			continue
		var chip: Dictionary = src.duplicate(true)
		var key: String = str(chip["stat"])
		var value: float = float(chip["val"])
		chip["stat_label"] = ("全属性 +%d%%" % int(round(value * 100.0))) if key == "all" else ("%s %s" % [StatPipeline.STAT_NAMES.get(key, key), StatPipeline.format_stat_value(key, value)])
		_add(out, chip, role)
		return
