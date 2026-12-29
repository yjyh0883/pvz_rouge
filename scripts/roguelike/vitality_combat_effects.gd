extends RefCounted
class_name VitalityCombatEffects

## 6 件 P1 生命构筑饰品（生机藤蔓/鲜血转化器/生命保险箱/巨型生命果/血色储能罐/生命抵押契约）战斗快照与效果（零 Autoload 静态引用）

const VITALITY_VINE_ID: String = "vitality_vine"
const BLOOD_CONVERTER_ID: String = "blood_converter"
const LIFE_VAULT_ID: String = "life_vault"
const GIANT_FRUIT_ID: String = "giant_vitality_fruit"
const BLOOD_TANK_ID: String = "blood_energy_tank"
const LIFE_MORTGAGE_ID: String = "life_mortgage_pact"

const UNIQUE_IDS: Array[String] = [VITALITY_VINE_ID, BLOOD_CONVERTER_ID, LIFE_VAULT_ID, LIFE_MORTGAGE_ID]
const REPEAT_CAPS: Dictionary = {GIANT_FRUIT_ID: 2, BLOOD_TANK_ID: 2, LIFE_MORTGAGE_ID: 1}
const WAR_SACRIFICE_MOD: String = "war_sacrifice_next_dmg"

const VINE_MAX_STACKS: int = 10
const VINE_HP_PER_STACK: float = 0.05
const VINE_THORNS_PER_STACK: float = 0.08
const CONVERTER_THRESHOLD: int = 15
const CONVERTER_COST: int = 2
const CONVERTER_DMG_BONUS: float = 0.18
const CONVERTER_SPD_BONUS: float = 0.10
const LIFE_VAULT_GOLD_CAP: int = 20

static var _vine_stacks: int = 0
static var _converter_active: bool = false
static var _war_sacrifice_dmg: float = 0.0


static func _rd(rd: Node = null) -> Node:
	if rd != null:
		return rd
	var ml: SceneTree = Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("RunData") if (ml != null and ml.root != null) else null


static func _count(rd: Node, item_id: String) -> int:
	var r: Node = _rd(rd)
	var items: Variant = r.get("owned_items") if r != null else null
	if not (items is Array):
		return 0
	var c: int = 0
	for ov: Variant in (items as Array):
		if str(ov) == item_id:
			c += 1
	return c


static func _has(rd: Node, item_id: String) -> bool:
	return _count(rd, item_id) > 0


static func is_unique_vitality_combat_item(item_id: String) -> bool:
	return item_id in UNIQUE_IDS


static func get_repeat_cap(item_id: String) -> int:
	return int(REPEAT_CAPS.get(item_id, 0))


static func reset_wave_counters() -> void:
	_vine_stacks = 0
	_converter_active = false
	_war_sacrifice_dmg = 0.0


static func apply_on_acquire(rd: Node, item_id: String) -> bool:
	var r: Node = _rd(rd)
	if r == null:
		return false
	match item_id:
		GIANT_FRUIT_ID:
			RunModifierHelper.add_max_lives_bonus(r, 6, false)
			VitalityItemEffects._heal_with_overflow(r, 4)
			return true
		BLOOD_TANK_ID:
			RunModifierHelper.add_max_lives_bonus(r, 5, false)
			VitalityItemEffects._heal_with_overflow(r, 2)
			return true
		LIFE_MORTGAGE_ID:
			RunModifierHelper.add_max_lives_bonus(r, 8, false)
			VitalityItemEffects._heal_with_overflow(r, 5)
			return true
	return false


static func get_shop_price_mult(rd: Node = null) -> float:
	var cnt: int = _count(rd, LIFE_MORTGAGE_ID)
	return pow(1.10, float(cnt)) if cnt > 0 else 1.0


static func on_battle_start(gm: Node, rd: Node = null) -> void:
	reset_wave_counters()
	var r: Node = _rd(rd)
	if IZombieMode.is_active() or gm == null or r == null:
		return
	var mods: Dictionary = RunModifierHelper.get_mods(r)
	var war_d: float = maxf(0.0, float(mods.get(WAR_SACRIFICE_MOD, 0.0)))
	if war_d > 0.0:
		_war_sacrifice_dmg = war_d
		RunModifierHelper.set_mod(r, WAR_SACRIFICE_MOD, 0.0)
	var start_hp: int = int(gm.get("lives"))
	if _has(r, VITALITY_VINE_ID):
		_vine_stacks = mini(VINE_MAX_STACKS, maxi(0, int((start_hp - 5) / 3)))
	if _has(r, BLOOD_CONVERTER_ID) and start_hp >= CONVERTER_THRESHOLD:
		_converter_active = true
		var new_hp: int = maxi(1, start_hp - CONVERTER_COST)
		gm.set("lives", new_hp)
		r.set("run_lives", new_hp)
		r.set("wave_start_lives", new_hp)
		var maso_res: Dictionary = MasochistBloodHelper.on_active_battle_life_cost(gm, r, CONVERTER_COST)
		var hud: Node = gm.get("hud") as Node
		if hud != null:
			if hud.has_method("update_lives"):
				hud.call("update_lives", new_hp)
			if hud.has_method("show_toast"):
				var extra: String = "（M大脑血怒战意 +%d 层！）" % (CONVERTER_COST * 2) if not maso_res.is_empty() else ""
				hud.call("show_toast", "鲜血转化器启动：-2♥ 换取本场伤害+18%、攻速+10%" + extra, Color(0.98, 0.44, 0.36))


static func get_vine_stacks() -> int:
	return _vine_stacks


static func is_converter_active() -> bool:
	return _converter_active


static func get_defender_hp_bonus(pd: PlantData) -> float:
	if _vine_stacks <= 0 or pd == null or not ("defender" in pd.tags):
		return 0.0
	return float(_vine_stacks) * VINE_HP_PER_STACK


static func get_thorns_damage_mult() -> float:
	return 1.0 + float(_vine_stacks) * VINE_THORNS_PER_STACK


static func get_vine_base_thorns_pct(is_defender: bool) -> float:
	return 0.008 if (is_defender and _vine_stacks > 0) else 0.0


static func get_battle_dmg_bonus(_rd: Node = null) -> float:
	return (CONVERTER_DMG_BONUS if _converter_active else 0.0) + _war_sacrifice_dmg


static func get_battle_speed_bonus(_rd: Node = null) -> float:
	return CONVERTER_SPD_BONUS if _converter_active else 0.0


static func grant_life_vault_gold(rd: Node, cur_lives: int, start_lives: int) -> int:
	var r: Node = _rd(rd)
	if r == null or not _has(r, LIFE_VAULT_ID) or start_lives <= 0 or cur_lives < start_lives:
		return 0
	var bonus: int = mini(LIFE_VAULT_GOLD_CAP, cur_lives)
	if bonus > 0 and r.has_method("add_gold"):
		r.call("add_gold", bonus)
	return bonus
