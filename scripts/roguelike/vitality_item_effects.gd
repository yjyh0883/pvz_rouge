extends RefCounted
class_name VitalityItemEffects

## 生命上限与恢复生命饰品（薄荷急救茶 / 向日葵蜂蜜罐 / 铁艺大门门闩 / 智慧树露水瓶 / 不朽金脑护符 / 备用草皮）
## 含「满血盈能」（未来 3 场道具与卡组冷却 -5%，不可叠加）及全饰品拿满后的无限重复兜底逻辑（零 Autoload 静态引用）

const SPARE_SOD_ID: String = "filler_spare_sod"
const MINT_TEA_ID: String = "dave_mint_tea"
const HONEY_JAR_ID: String = "sunflower_honey_jar"
const DOOR_LATCH_ID: String = "iron_door_latch"
const DEW_FLASK_ID: String = "wisdom_dew_flask"
const IMMORTAL_CHARM_ID: String = "immortal_brain_charm"

const NEW_VITALITY_IDS: Array[String] = [MINT_TEA_ID, HONEY_JAR_ID, DOOR_LATCH_ID, DEW_FLASK_ID, IMMORTAL_CHARM_ID]
const REPEATABLE_FALLBACK_IDS: Array[String] = [SPARE_SOD_ID, MINT_TEA_ID, HONEY_JAR_ID, DOOR_LATCH_ID, DEW_FLASK_ID, IMMORTAL_CHARM_ID]

const MAX_LIVES_HARD_CAP: int = 0
const NORMAL_REPEAT_CAPS: Dictionary = {SPARE_SOD_ID: -1, MINT_TEA_ID: 4, HONEY_JAR_ID: 4, DOOR_LATCH_ID: 3, DEW_FLASK_ID: 3, IMMORTAL_CHARM_ID: 2}
const SWAP_LIFE_BONUS: Dictionary = VitalityEconomyService.EXPANSION_ITEM_BONUS
const FULL_HP_CD_BATTLES: int = 3
const FULL_HP_CD_MULT: float = 0.95

const MOD_FULL_HP_CD_REM: String = "vitality_full_hp_cd_battles"
const MOD_HONEY_COUNTER: String = "vitality_honey_battle_count"
const MOD_LATCH_USED_ACT: String = "vitality_latch_used_act"
const MOD_IMMORTAL_CHARGES: String = "vitality_immortal_revives"


static func _rd(rd: Node = null) -> Node:
	if rd != null: return rd
	var ml: SceneTree = Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("RunData") if (ml != null and ml.root != null) else null


static func _has(rd: Node, item_id: String) -> bool:
	var r: Node = _rd(rd)
	var items: Variant = r.get("owned_items") if r != null else null
	return (items is Array) and (item_id in (items as Array))


static func is_vitality_item(item_id: String) -> bool: return item_id in NEW_VITALITY_IDS
static func is_repeatable_fallback_item(item_id: String) -> bool: return item_id in REPEATABLE_FALLBACK_IDS
static func get_normal_repeat_cap(item_id: String) -> int: return int(NORMAL_REPEAT_CAPS.get(item_id, 0))
static func revoke_on_swap(rd: Node, item_id: String) -> void:
	var d: int = int(SWAP_LIFE_BONUS.get(item_id, 0))
	if rd == null or d <= 0: return
	var cur: int = maxi(0, int(RunModifierHelper.get_mods(rd).get("max_lives_bonus", 0)))
	RunModifierHelper.set_mod(rd, "max_lives_bonus", maxi(0, cur - d))
	rd.set("run_lives", clampi(int(rd.get("run_lives")), 1, RunModifierHelper.get_max_lives(rd)))
static func get_cd_mult(rd: Node = null) -> float: return FULL_HP_CD_MULT if get_full_hp_cd_remaining(rd) > 0 else 1.0
static func get_camp_rest_heal_bonus(rd: Node = null) -> int: return 1 if _has(rd, MINT_TEA_ID) else 0


static func get_full_hp_cd_remaining(rd: Node = null) -> int:
	var r: Node = _rd(rd)
	return maxi(0, int(RunModifierHelper.get_mods(r).get(MOD_FULL_HP_CD_REM, 0))) if r != null else 0


static func get_immortal_revive_charges(rd: Node = null) -> int:
	var r: Node = _rd(rd)
	return maxi(0, int(RunModifierHelper.get_mods(r).get(MOD_IMMORTAL_CHARGES, 0))) if r != null else 0


static func grant_full_hp_cd_buff(rd: Node) -> bool:
	var r: Node = _rd(rd)
	if r == null:
		return false
	var cur: int = get_full_hp_cd_remaining(r)
	RunModifierHelper.set_mod(r, MOD_FULL_HP_CD_REM, maxi(cur, FULL_HP_CD_BATTLES))
	if cur <= 0 and r.has_method("record_buff_acquired"):
		r.call("record_buff_acquired", "满血盈能", "接下来 3 场战斗道具与卡组冷却 -5%（不叠加）", "vitality")
	return true


static func consume_battle_cd_charge(rd: Node) -> int:
	var r: Node = _rd(rd)
	if r == null:
		return 0
	var cur: int = get_full_hp_cd_remaining(r)
	if cur <= 0:
		return 0
	var nxt: int = cur - 1
	RunModifierHelper.set_mod(r, MOD_FULL_HP_CD_REM, nxt)
	return nxt


static func _grant_max_lives(rd: Node, delta: int, also_heal: bool) -> Dictionary:
	if rd == null or delta <= 0:
		return {"added": 0, "cap_overflow": 0}
	RunModifierHelper.add_max_lives_bonus(rd, delta, also_heal)
	return {"added": delta, "cap_overflow": 0}


static func _heal_with_overflow(rd: Node, amount: int) -> Dictionary:
	if rd == null or amount <= 0:
		return {"healed": 0, "overflow": 0, "buff_triggered": false}
	var healed: int = int(rd.call("heal_run_lives", amount)) if rd.has_method("heal_run_lives") else 0
	var overflow: int = maxi(0, amount - healed)
	var buff_triggered: bool = false
	if overflow > 0:
		buff_triggered = grant_full_hp_cd_buff(rd)
	return {"healed": healed, "overflow": overflow, "buff_triggered": buff_triggered}


static func apply_on_acquire(rd: Node, item_id: String) -> Dictionary:
	var r: Node = _rd(rd)
	if r == null:
		return {}
	match item_id:
		SPARE_SOD_ID:
			var s_res: Dictionary = _grant_max_lives(r, 1, true)
			if int(s_res["cap_overflow"]) > 0:
				_heal_with_overflow(r, 1)
			return s_res
		MINT_TEA_ID:
			return _heal_with_overflow(r, 2)
		HONEY_JAR_ID:
			var h_res: Dictionary = _grant_max_lives(r, 2, false)
			var heal_h: Dictionary = _heal_with_overflow(r, 1)
			h_res["healed"] = heal_h["healed"]
			return h_res
		DOOR_LATCH_ID:
			var l_res: Dictionary = _grant_max_lives(r, 3, false)
			var rep: int = 0
			var dmg_rows: Variant = r.get("damaged_mower_rows")
			if dmg_rows is Array and not (dmg_rows as Array).is_empty():
				(dmg_rows as Array).remove_at(0)
				rep = 1
			l_res["repaired_mower"] = rep
			return l_res
		DEW_FLASK_ID:
			var d_res: Dictionary = _grant_max_lives(r, 4, false)
			var heal_d: Dictionary = _heal_with_overflow(r, 3)
			d_res["healed"] = heal_d["healed"]
			d_res["overflow"] = heal_d["overflow"]
			d_res["buff_triggered"] = heal_d["buff_triggered"]
			return d_res
		IMMORTAL_CHARM_ID:
			var c_res: Dictionary = _grant_max_lives(r, 5, false)
			var heal_c: Dictionary = _heal_with_overflow(r, 12)
			RunModifierHelper.set_mod(r, MOD_IMMORTAL_CHARGES, 1)
			c_res["healed"] = heal_c["healed"]
			c_res["revive_charges"] = 1
			return c_res
	if VitalityCombatEffects.apply_on_acquire(r, item_id):
		return {"added": VitalityEconomyService.get_expansion_bonus(item_id), "cap_overflow": 0}
	return {}


static func _get_latch_epoch(rd: Node) -> int:
	if TravelRunService.is_active(rd):
		return 1000 + int((maxi(1, int(TravelRunService.get_state(rd).get("round", 1))) - 1) / 6)
	return maxi(1, int(rd.get("current_act")))


static func _silent_remove_zombie(zb: Node) -> void:
	if zb == null or not is_instance_valid(zb):
		return
	if bool(zb.get("is_active")):
		zb.set("is_active", false)
		ZombieSpatialCache.invalidate()
		ZombieSiegeTraits.emit_zombie_died(zb)
	zb.queue_free()


static func try_prevent_breach(gm: Node, zombie: Node, rd: Node = null) -> bool:
	var r: Node = _rd(rd)
	if gm == null or r == null:
		return false
	var mods: Dictionary = RunModifierHelper.get_mods(r)
	var epoch: int = _get_latch_epoch(r)
	var tree: SceneTree = gm.get_tree() if gm.is_inside_tree() else (Engine.get_main_loop() as SceneTree)
	var hud: Node = gm.get("hud") as Node
	if _has(r, DOOR_LATCH_ID) and int(mods.get(MOD_LATCH_USED_ACT, -1)) != epoch:
		RunModifierHelper.set_mod(r, MOD_LATCH_USED_ACT, epoch)
		var b_row: int = int(zombie.call("get_row")) if (zombie != null and is_instance_valid(zombie) and zombie.has_method("get_row")) else (int(zombie.get("row")) if (zombie != null and is_instance_valid(zombie)) else 2)
		_silent_remove_zombie(zombie)
		if tree != null:
			for zv: Variant in tree.get_nodes_in_group("zombies").duplicate():
				var z: Node2D = zv as Node2D
				if z == null or not is_instance_valid(z) or not bool(z.get("is_active")):
					continue
				var zr: int = int(z.call("get_row")) if z.has_method("get_row") else int(z.get("row"))
				if zr != b_row:
					continue
				if bool(z.get("is_boss")):
					z.position.x = minf(1180.0, z.position.x + 240.0)
					if z.has_method("apply_stun"): z.call("apply_stun", 1.5, "door_latch")
					EarlyBossCombat.capped_hit(z, 350.0, "normal", 0.15)
				elif z.has_method("die"):
					z.call("die")
				else:
					_silent_remove_zombie(z)
		Sfx.play("gargantuar_thump", 0.05, -2.0)
		FeedbackFX.shake_node(gm, 5.0, 0.22)
		FeedbackFX.spawn_ring_burst(gm, Vector2(120.0, GridManager.GRID_START_Y + (float(b_row) + 0.5) * GridManager.CELL_SIZE.y), Color(0.88, 0.78, 0.42, 0.9), 110.0, 0.34)
		if hud != null and hud.has_method("show_toast"):
			hud.call("show_toast", "铁艺大门门闩触发！击退本路敌军并免除本次扣命", Color(1.0, 0.88, 0.45))
		return true

	if _has(r, IMMORTAL_CHARM_ID) and get_immortal_revive_charges(r) > 0 and int(gm.get("lives")) <= 1:
		RunModifierHelper.set_mod(r, MOD_IMMORTAL_CHARGES, 0)
		var revive_hp: int = mini(2, RunModifierHelper.get_max_lives(r))
		gm.set("lives", revive_hp)
		r.set("run_lives", revive_hp)
		if hud != null and hud.has_method("update_lives"):
			hud.call("update_lives", revive_hp)
		_silent_remove_zombie(zombie)
		if tree != null:
			for zv: Variant in tree.get_nodes_in_group("zombies").duplicate():
				var z: Node2D = zv as Node2D
				if z == null or not is_instance_valid(z) or not bool(z.get("is_active")):
					continue
				z.position.x = minf(1180.0, z.position.x + (120.0 if bool(z.get("is_boss")) else 320.0))
				if z.has_method("apply_stun"): z.call("apply_stun", 1.8, "immortal_revive")
		Sfx.play("card_ready", 0.04, 0.0)
		FeedbackFX.shake_node(gm, 6.0, 0.28)
		FeedbackFX.spawn_ring_burst(gm, Vector2(220.0, 360.0), Color(1.0, 0.86, 0.25, 0.95), 220.0, 0.42)
		if hud != null and hud.has_method("show_toast"):
			hud.call("show_toast", "不朽金脑护符发动！复活至 %d♥ 并击退全场僵尸" % revive_hp, Color(1.0, 0.90, 0.30))
		return true
	return false


static func on_battle_victory(rd: Node, grade: String) -> Dictionary:
	var r: Node = _rd(rd)
	var out: Dictionary = {"honey_triggered": false, "dew_triggered": false, "cd_remaining": 0, "lives": 0}
	if r == null:
		return out
	consume_battle_cd_charge(r)
	out["life_vault_gold"] = VitalityCombatEffects.grant_life_vault_gold(r, int(r.get("run_lives")), int(r.get("wave_start_lives")))
	if _has(r, HONEY_JAR_ID):
		var cnt: int = int(RunModifierHelper.get_mods(r).get(MOD_HONEY_COUNTER, 0)) + 1
		if cnt >= 2:
			RunModifierHelper.set_mod(r, MOD_HONEY_COUNTER, 0)
			_heal_with_overflow(r, 1)
			out["honey_triggered"] = true
		else:
			RunModifierHelper.set_mod(r, MOD_HONEY_COUNTER, cnt)
	if _has(r, DEW_FLASK_ID) and (grade == "S" or grade == "S+"):
		_heal_with_overflow(r, 1)
		out["dew_triggered"] = true
	out["cd_remaining"] = get_full_hp_cd_remaining(r)
	out["lives"] = int(r.get("run_lives"))
	return out


static func collect_fallback_items(all_items: Array, exclude_ids: Dictionary = {}, check_unlock: bool = true) -> Array[ItemData]:
	var out: Array[ItemData] = []
	for iv: Variant in all_items:
		var it: ItemData = iv as ItemData
		if it == null or not is_repeatable_fallback_item(it.item_id) or exclude_ids.has(it.item_id):
			continue
		if check_unlock and not UnlockService.is_item_unlocked(it.item_id):
			continue
		out.append(it)
	return out


static func is_non_vitality_pool_exhausted(all_items: Array, owned_items: Array, cur_slots: int, slot_cap: int, for_shop: bool = true) -> bool:
	for iv: Variant in all_items:
		var it: ItemData = iv as ItemData
		if it == null or is_repeatable_fallback_item(it.item_id):
			continue
		if it.slot_bonus > 0 and cur_slots >= slot_cap:
			continue
		if not UnlockService.is_item_unlocked(it.item_id):
			continue
		if for_shop and not ItemPoolPolicy.can_offer_in_shop(it.item_id):
			continue
		if not for_shop and (not ItemPoolPolicy.can_drop_outside_shop(it.item_id) or ItemPoolPolicy.is_shop_only_item(it)):
			continue
		if PostBattleLootHelper.can_offer_item(it, owned_items, false):
			return false
	return true
