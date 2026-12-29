extends RefCounted
class_name MapEventService





static func _get_data_registry() -> Node:
	var loop: = Engine.get_main_loop() as SceneTree
	return loop.root.get_node_or_null("DataRegistry") if loop else null


static func pick_random_event_id(rng: RandomNumberGenerator, act_index: int = 1, seen_ids: Array = [], chains: Dictionary = {}, water_event_eligible: bool = false) -> String:
	return MapEventChainHelper.pick_random_event_id(rng, act_index, seen_ids, chains, water_event_eligible)

static func get_event(event_id: String) -> Dictionary: return MapEventChainHelper.get_event(event_id)
static func get_event_for_run(event_id: String, run_data: Node) -> Dictionary:
	var ev: = MapEventChainHelper.get_event_for_run(event_id, run_data)
	if event_id == "black_market_pact": ev["choices"] = BossCurseService.black_market_choices(run_data)
	return ev

static func get_event_preview_text(event_id: String) -> String:
	var ev: = get_event(event_id)
	return "%s\n%s" % [str(ev.get("title", "神秘奇遇")), str(ev.get("teaser", "无战斗事件：提供多选一风险或增益抉择。"))]

static func get_rest_event(run_data: Node = null) -> Dictionary: return MapEventCatalog.get_rest_event(run_data)
static func get_treasure_event(run_data: Node = null) -> Dictionary:
	var event: = MapEventCatalog.get_treasure_event(run_data)
	var gift: = BossCurseService.get_pending_treasure_power(run_data)
	if gift != null:
		(event["choices"] as Array)[1] = {"label": "逆境加冕", "effect_desc": gift.item_name, "effect_type": "coronation_power", "item_id": gift.item_id}
	return event


static func apply_choice(run_data: Node, event_data: Dictionary, choice_idx: int) -> Dictionary:
	var choices: Array = event_data.get("choices", [])
	if run_data == null or choice_idx < 0 or choice_idx >= choices.size():
		return {"summary": "未产生任何变化。", "gained_levels": 0}
	var ch: Dictionary = choices[choice_idx]
	if bool(ch.get("disabled", false)): return {"summary": str(ch.get("disabled_reason", "条件未满足，无法选择。")), "gained_levels": 0}
	var is_camp: bool = event_data.get("id") == CampRestService.EVENT_ID
	if is_camp and not RunTimeService.can_apply_rest(run_data):
		return {"summary": "本处营地已结算。", "gained_levels": 0}
	var g_cost: = int(ch.get("gold_cost", 0))
	if g_cost > 0 and not bool(run_data.call("spend_gold", g_cost)):
		return {"summary": "金币不足（需要 %dG），交易取消。" % g_cost, "gained_levels": 0}
	var etype: = str(ch.get("effect_type", "add_cells"))
	var summary: = ""
	var gained_levels: = 0
	var lv_before: = int(run_data.get("player_level"))

	var ev_rng: = RunRngService.next_for_run(run_data, "event_" + str(event_data.get("id", "ev")))
	match etype:
		"add_gold":
			var ga: = int(ch.get("amount", 45));run_data.call("add_gold", ga)
			summary = "收获闪亮金币 +%dG！" % ga
		"cells_and_gold":
			var cg: = int(ch.get("gold", 20)); var cc: = int(ch.get("cells", 60))
			run_data.call("add_gold", cg);gained_levels = int(run_data.call("add_brain_cells", cc).get("gained_levels", 0))
			summary = "获得 +%d 金币与 +%d 脑细胞经验！" % [cg, cc]
		"paid_random_item":
			var p_cells: = int(ch.get("cells", 30))
			gained_levels = int(run_data.call("add_brain_cells", p_cells).get("gained_levels", 0))
			summary = "花费 %dG：%s（并获得 +%d 脑细胞）" % [g_cost, MapEventRewardHelper.grant_random_item(run_data, ev_rng), p_cells]
		"item_plus_gold":
			var ig: = int(ch.get("gold", 0)); var item_text: = MapEventRewardHelper.grant_random_item(run_data, ev_rng)
			run_data.call("add_gold", ig);summary = "%s 额外附赠 +%dG！" % [item_text, ig] if ig > 0 else item_text
		"add_card_slots":
			var amt: = int(ch.get("amount", 1))
			var gained: = int(run_data.call("add_card_slots", amt))
			if gained > 0:
				summary = "扩建成功！出战卡槽上限 +%d（当前 %d/%d 格）！" % [gained, int(run_data.get("card_slots")), LoadoutService.MAX_CARD_SLOTS]
			elif g_cost > 0:
				run_data.call("apply_stat_deltas", {"damage_pct": 0.15})
				summary = "卡槽已达 12 格上限！转化为全队植物伤害 +15%！"
			else:
				var fallback: int = int(ch.get("full_slot_gold", 45))
				run_data.call("add_gold", fallback)
				summary = "卡槽已达 12 格上限！改为获得 +%dG！" % fallback
		"buy_tier2_card_pick":
			var picks: = MapEventChainHelper.roll_tier2_card_choices(run_data, ev_rng)
			var bpid: = picks[0] if not picks.is_empty() else "peashooter"
			summary = "花费 %dG 购入 2 阶幼苗：%s" % [g_cost, MapEventRewardHelper.try_give_card(run_data, bpid, 2)]
		"blood_for_gold":
			run_data.call("apply_stat_deltas", {"plant_hp_pct": -0.1});run_data.call("add_gold", 80)
			summary = "签下契约：植物生命 -10%，立刻获得 +80G！"
		"add_cells":
			var amt: = int(ch.get("amount", 100))
			var res: Dictionary = run_data.call("add_brain_cells", amt)
			gained_levels = int(res.get("gained_levels", 0))
			summary = "成功萃取 +%d 脑细胞经验！" % amt
		"add_sun_bonus":
			var s_amt: = int(ch.get("amount", 40))
			run_data.set("starting_sun_bonus", int(run_data.get("starting_sun_bonus")) + s_amt)
			summary = "整备完成！本局每战开局阳光永久 +%d。" % s_amt
		"grant_plant_exp_pick":
			summary = str(apply_plant_pick(run_data, "grant_plant_exp_pick", -1, int(ch.get("exp_amount", 1)), 0, ev_rng, bool(ch.get("rarity_exp_bonus", false))).get("summary", ""))
		"upgrade_plant_tier_pick":
			summary = str(apply_plant_pick(run_data, "upgrade_plant_tier_pick", -1, 1, -1 if bool(ch.get("tiered_cost", false)) else 0, ev_rng).get("summary", ""))
		"inscribe_plant_pick":
			var ins_ids: = CardInscriptionService.get_all_ids()
			summary = str(CardInscriptionService.apply_to_slot(run_data, 0, ins_ids[ev_rng.randi() % ins_ids.size()], 0).get("summary", "完成铭文刻录。"))
		"upgrade_card_cost_sun":
			var sun_d: = int(ch.get("sun_delta", 0))
			if sun_d != 0:
				run_data.set("starting_sun_bonus", maxi(-50, int(run_data.get("starting_sun_bonus")) + sun_d))
			summary = MapEventRewardHelper.upgrade_random_deck_card(run_data, ev_rng)
			if sun_d < 0:
				summary += "（开局阳光 %d）" % sun_d
		"random_item":
			summary = MapEventRewardHelper.grant_random_item(run_data, ev_rng)
		"sun_economy":
			run_data.set("starting_sun_bonus", int(run_data.get("starting_sun_bonus")) + int(ch.get("sun", 45)))
			run_data.call("apply_stat_deltas", {"sun_efficiency": float(ch.get("eff", 0.1))})
			summary = "吸收花田星辉！开局阳光 +%d，阳光效率 +%d%%！" % [int(ch.get("sun", 35)), int(round(float(ch.get("eff", 0.12)) * 100.0))]
		"stat_bundle":
			var st: Dictionary = ch.get("stats", {})
			run_data.call("apply_stat_deltas", st)
			summary = "属性永久强化已生效：%s" % str(ch.get("effect_desc", ""))
		"grant_cards":
			var ids: Array = ch.get("cards", [])
			var notes: Array[String] = []
			for pid in ids:
				notes.append(MapEventRewardHelper.try_give_card(run_data, str(pid)))
			summary = "秘境收获：" + "；".join(notes)
		"grant_cards_and_gold":
			var cg_ids: Array = ch.get("cards", [])
			var cg_notes: Array[String] = []
			for pid in cg_ids:
				cg_notes.append(MapEventRewardHelper.try_give_card(run_data, str(pid)))
			var g_ext: = int(ch.get("gold", 35))
			run_data.call("add_gold", g_ext)
			summary = "%s；额外获得 +%dG！" % ["；".join(cg_notes), g_ext]
		"random_card":
			var dr: = _get_data_registry()
			var card_pool: Array = (dr.call("get_all_plant_ids") as Array).filter( func(p: Variant) -> bool: return UnlockService.is_plant_unlocked(str(p))) if dr != null else ["peashooter"]
			if card_pool.is_empty(): card_pool = ["peashooter"]
			summary = MapEventRewardHelper.try_give_card(run_data, pick_allowed_plant_id(run_data, card_pool, ev_rng))
		"grave_gamble", "life_for_gold":
			var life_cost: = maxi(1, int(ch.get("life_cost", 1)))
			var cur_lives: = int(run_data.get("run_lives"))
			if cur_lives - life_cost < 1:
				return {"summary": "生命不足，至少需保留 1 点生命。", "gained_levels": 0}
			run_data.set("run_lives", cur_lives - life_cost); MasochistBloodHelper.on_non_combat_life_cost(run_data, life_cost)
			var gres: Dictionary = run_data.call("add_brain_cells", int(ch.get("cells", 140)))
			gained_levels = int(gres.get("gained_levels", 0))
			run_data.call("add_gold", int(ch.get("gold", 95)))
			summary = ("破译禁术成功！-%d♥，获得 +%d 脑细胞与 +%dG。" % [life_cost, int(ch.get("cells", 140)), int(ch.get("gold", 95))]) if etype == "grave_gamble" else ("赏金契约完成：-%d♥，获得 +%dG。" % [life_cost, int(ch.get("gold", 95))])
		"card_plus_cells":
			var pool: = ["repeater", "snow_pea", "threepeater", "spikeweed", "jalapeno", "cherry_bomb", "sun_shroom", "potato_mine", "fume_shroom", "tall_nut", "starfruit", "chomper", "torchwood"].filter( func(p: String) -> bool: return UnlockService.is_plant_unlocked(p))
			if pool.is_empty(): pool = ["repeater"]
			var picked: = pick_allowed_plant_id(run_data, pool, ev_rng)
			var c_note: = MapEventRewardHelper.try_give_card(run_data, picked)
			var cres: Dictionary = run_data.call("add_brain_cells", 65)
			gained_levels = int(cres.get("gained_levels", 0))
			summary = "%s；同时研读笔记本获得 +65 脑细胞！" % c_note
		"heal_lives":
			if RunModifierHelper.is_rest_heal_disabled(run_data):
				summary = "【过度施肥】生效：无法在休整营回血或修车。"
			else:
				var healed: = int(run_data.call("heal_run_lives", int(ch.get("amount", 2))))
				var repaired: = CampRestService.repair_camp_mowers(run_data) if is_camp else int(run_data.call("repair_all_mowers"))
				var max_hp: = RunModifierHelper.get_max_lives(run_data)
				var max_mowers: = maxi(0, 5 - RunModifierHelper.get_removed_mower_rows(run_data).size())
				var intact_now: = maxi(0, max_mowers - (run_data.get("damaged_mower_rows") as Array).size())
				if healed > 0 or repaired > 0:
					summary = "防线修复完毕！大脑生命 +%d（当前 ♥ %d/%d），修复小推车 %d 辆（现 %d/%d 辆）。" % [healed, int(run_data.get("run_lives")), max_hp, repaired, intact_now, max_mowers]
				else:
					run_data.call("add_gold", 25)
					summary = "生命与推车均完好！改为获得 +25G。"
		"camp_wait":
			summary = CampRestService.wait_at_camp(run_data)
		"grant_ending_item":
			var end_res: = EndingRouteService.apply_ending_choice(run_data, ch)
			summary = str(end_res.get("summary", ""))
			gained_levels = int(end_res.get("gained_levels", 0))
		"coronation_power":
			var gift: = BossCurseService.get_pending_treasure_power(run_data)
			if gift == null or gift.item_id != str(ch.get("item_id", "")): return {"summary": "加冕奖励不可领取。", "gained_levels": 0}
			run_data.call("acquire_item", gift)
			summary = "获得【%s】。" % gift.item_name
		"black_market_pact":
			summary = BossCurseService.apply_black_market_pact(run_data, ev_rng, str(ch.get("contract_item", "")))
		"purify_curse":
			var pcid: = BossCurseService.purify_curse(run_data, str(ch.get("curse_id", "")))
			var pdr: = _get_data_registry()
			var pit: = pdr.call("get_item", pcid) as ItemData if (pdr != null and pcid != "") else null
			summary = ("已净化诅咒【%s】" % (pit.item_name if pit != null else pcid)) if pcid != "" else "当前无可净化诅咒。"
		"debt_reward":
			var dr_res: = BattleDebtService.apply_event_choice(run_data, ch, ev_rng)
			summary = str(dr_res.get("summary", ""));gained_levels = int(dr_res.get("gained_levels", 0))
		"water_repair_all", "waterworld_repair_all":
			var rep_n := int(run_data.call("repair_all_mowers"))
			var heal_n := int(run_data.call("heal_run_lives", 1))
			summary = "漂流商船整修完毕！修复清洁船 %d 艘，恢复生命 +%d。" % [rep_n, heal_n]
		_:
			if BloodEventHelper.handles(etype):
				var b_res: = BloodEventHelper.apply_choice(run_data, ch, ev_rng)
				summary = str(b_res.get("summary", ""));gained_levels = int(b_res.get("gained_levels", 0))
			elif TimeEventHelper.handles(etype):
				var t_res: = TimeEventHelper.apply_choice(run_data, ch)
				summary = str(t_res.get("summary", ""));gained_levels = int(t_res.get("gained_levels", 0))
			else:
				var ext_res: = MapEventChainHelper.apply_ext_choice(run_data, ch, ev_rng)
				summary = str(ext_res.get("summary", ""));gained_levels = int(ext_res.get("gained_levels", 0))
	if event_data.get("id") == "garden_treasure":
		RunModifierHelper.set_mod(run_data, "coronation_rare_guaranteed", false)
	if is_camp:
		RunTimeService.apply_rest(run_data, etype)
	gained_levels = maxi(gained_levels, int(run_data.get("player_level")) - lv_before)
	if gained_levels > 0:
		summary += "\n★ 大脑升级 +%d 级！请在下方领取芯片强化！" % gained_levels
	return {"summary": summary, "gained_levels": gained_levels}


static func apply_plant_pick(run_data: Node, effect_type: String, slot_idx: int, amount: int = 1, gold_cost: int = 0, rng: RandomNumberGenerator = null, rarity_exp_bonus: bool = false) -> Dictionary:
	return MapEventRewardHelper.apply_plant_pick(run_data, effect_type, slot_idx, amount, gold_cost, rng, rarity_exp_bonus)


static func pick_allowed_plant_id(run_data: Node, candidates: Array, rng: RandomNumberGenerator = null) -> String:
	return MapEventRewardHelper.pick_allowed_plant_id(run_data, candidates, rng)


static func grant_plant_card(run_data: Node, plant_id: String, tier: int = 1) -> String:
	return MapEventRewardHelper.try_give_card(run_data, plant_id, tier)


static func grant_random_relic(run_data: Node, rng: RandomNumberGenerator = null) -> String:
	return MapEventRewardHelper.grant_random_item(run_data, rng)
