extends RefCounted
class_name BossControlFx

## 主线 Boss 霸体光晕、冻裂碎冰、韧性预警、反扑微调与血槽脉冲辅助器（零 Autoload 静态引用）

const TINT_KEY_UNSTOPPABLE: String = "boss_unstoppable"
const CORE_CTRL_ITEMS: Array[String] = ["butter_jar", "shatter_prism", "frost_core", "cryo_crystal"]
const CTRL_CHIPS: Array[String] = ["chip_butter_coat", "chip_brittle_ice", "chip_frost_shatter"]
const CTRL_PLANTS: Array[String] = ["ice_shroom", "kernel_pult", "winter_melon", "snow_pea"]
const STALEMATE_SEC: float = 90.0


static func compute_control_mastery(rd: Node) -> Dictionary:
	var score: int = 0; var cats: int = 0
	if rd != null:
		var deck: Array = rd.call("get_battle_deck") if rd.has_method("get_battle_deck") else (rd.get("deck") if rd.get("deck") is Array else [])
		var items: Array = rd.get("owned_items") if rd.get("owned_items") is Array else []
		var relics: Array = rd.get("boss_relics") if rd.get("boss_relics") is Array else []
		var ups: Dictionary = rd.get("run_upgrades") if rd.get("run_upgrades") is Dictionary else {}
		var frost_n: int = int(StatPipeline.get_tag_counts(deck, items).get("frost", 0))
		if frost_n >= 2:
			score += 3 if frost_n >= 4 else (2 if frost_n >= 3 else 1); cats += 1
		var item_hits: int = 0; var seen: Dictionary = {}
		for iv: Variant in items:
			var iid: String = str(iv)
			if not seen.has(iid) and (iid in CORE_CTRL_ITEMS): seen[iid] = true; item_hits += 1
		if item_hits > 0: score += item_hits; cats += 1
		var sp_score: int = 2 if ("relic_butter_crown" in relics) else 0
		var chip_sum: int = 0
		for cid: String in CTRL_CHIPS: chip_sum += maxi(0, int(ups.get(cid, 0)))
		sp_score += mini(3, chip_sum)
		if RunModifierHelper.get_specialty_id(rd) == "control" or str(rd.get("selected_hero_id")) == "frost_gunner": sp_score += 1
		if sp_score > 0: score += sp_score; cats += 1
		var p_seen: Dictionary = {}; var high_star_core: bool = false
		for sv: Variant in deck:
			if not (sv is Dictionary): continue
			var s: Dictionary = sv as Dictionary; var pid: String = str(s.get("plant_id", ""))
			if pid in CTRL_PLANTS:
				p_seen[pid] = true
				if pid in ["ice_shroom", "kernel_pult"] and int(s.get("star", 1)) >= 3: high_star_core = true
		if p_seen.size() >= 2: score += 2 if high_star_core else 1; cats += 1
	if score >= 8 and cats >= 3: return {"tier": 4, "score": score, "cats": cats, "dur_mult": 0.65, "imm_sec": 0.5, "ice_pierce": true, "fracture_pct": 0.04}
	if score >= 6 and cats >= 2: return {"tier": 3, "score": score, "cats": cats, "dur_mult": 0.60, "imm_sec": 0.8, "ice_pierce": true, "fracture_pct": 0.03}
	if score >= 4 and cats >= 2: return {"tier": 2, "score": score, "cats": cats, "dur_mult": 0.55, "imm_sec": 1.2, "ice_pierce": false, "fracture_pct": 0.0}
	if score >= 2: return {"tier": 1, "score": score, "cats": cats, "dur_mult": 0.50, "imm_sec": 2.0, "ice_pierce": false, "fracture_pct": 0.0}
	return {"tier": 0, "score": score, "cats": cats, "dur_mult": 0.45, "imm_sec": 3.2, "ice_pierce": false, "fracture_pct": 0.0}


static func tick_stalemate(zb: ZombieBase, delta: float) -> void:
	if zb == null or not zb.is_active: return
	var st: Dictionary = zb.trait_state
	if bool(st.get("_stalemate_warned", false)): return
	if BossPatrolHelper.is_patrol_boss(zb) and not BossPatrolHelper.is_strong_push(zb): return
	var cur_ehp: float = maxf(0.0, zb.current_health) + maxf(0.0, zb.current_armor_health)
	if BossPhaseShieldHelper.is_shield_active(zb): cur_ehp += maxf(0.0, float((st.get("phase_shield", {}) as Dictionary).get("hp", 0.0)))
	if not st.has("_stale_ref_ehp"):
		st["_stale_ref_ehp"] = cur_ehp; st["_stale_ref_x"] = zb.position.x; st["_stale_t"] = 0.0; return
	if absf(float(st["_stale_ref_ehp"]) - cur_ehp) > 1.0 or (float(st["_stale_ref_x"]) - zb.position.x) > 40.0:
		st["_stale_ref_ehp"] = cur_ehp; st["_stale_ref_x"] = zb.position.x; st["_stale_t"] = 0.0; return
	var acc: float = float(st.get("_stale_t", 0.0)) + delta; st["_stale_t"] = acc
	if acc >= STALEMATE_SEC:
		st["_stalemate_warned"] = true
		var ml: SceneTree = zb.get_tree() if zb.is_inside_tree() else (Engine.get_main_loop() as SceneTree)
		var gm: Node = ml.get_first_node_in_group("game_manager") if ml != null else null
		var hud: Node = gm.get("hud") as Node if gm != null else null
		if hud != null and hud.has_method("show_toast"):
			hud.call("show_toast", "防线陷入僵持，尝试补充输出植物或调整控制阵容。可通过设置菜单重新开始。", Color(1.0, 0.84, 0.36))


static func sync_unstoppable_visual(zb: ZombieBase) -> void:
	if zb == null or not is_instance_valid(zb):
		return
	if BossControlService.is_unstoppable(zb):
		zb.tint_comp.set_factor(TINT_KEY_UNSTOPPABLE, Color(1.26, 1.06, 0.56, 1.0), zb.anim_sprite)
	else:
		zb.tint_comp.clear_factor(TINT_KEY_UNSTOPPABLE, zb.anim_sprite)


static func spawn_fracture_fx(zb: ZombieBase, dealt_dmg: float) -> void:
	if zb == null or not is_instance_valid(zb) or zb.get_parent() == null:
		return
	if zb.is_hidden_in_fog() or DisplayServer.get_name() == "headless":
		return
	FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position, Color(0.54, 0.94, 1.0, 0.94), 108.0, 0.34)
	FeedbackFX.spawn_floating_text(zb.get_parent(), zb.position + Vector2(0.0, -76.0), "冻裂 -%d" % int(round(dealt_dmg)), Color(0.62, 0.96, 1.0), 18)
	Sfx.play("ice_freeze", 0.05, -2.0)


static func spawn_resilience_warn_fx(zb: ZombieBase) -> void:
	if zb == null or not is_instance_valid(zb) or zb.get_parent() == null:
		return
	if zb.is_hidden_in_fog() or DisplayServer.get_name() == "headless":
		return
	FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position, Color(0.86, 0.96, 1.0, 0.80), 84.0, 0.28)
	FeedbackFX.spawn_floating_text(zb.get_parent(), zb.position + Vector2(0.0, -86.0), "即将挣脱!", Color(0.86, 0.96, 1.0), 15)


static func spawn_cast_interrupt_fx(zb: ZombieBase) -> void:
	if zb == null or not is_instance_valid(zb) or zb.get_parent() == null:
		return
	if zb.is_hidden_in_fog() or DisplayServer.get_name() == "headless":
		return
	FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position, Color(0.52, 0.94, 1.0, 0.92), 92.0, 0.30)
	FeedbackFX.spawn_floating_text(zb.get_parent(), zb.position + Vector2(0.0, -88.0), "冻结打断!", Color(0.68, 0.96, 1.0), 17)


static func on_break_flourish(zb: ZombieBase, kind: String) -> void:
	if zb == null or not is_instance_valid(zb) or zb.zombie_data == null:
		return
	var st: Dictionary = zb.trait_state
	var zid: String = zb.zombie_data.zombie_id
	if zid == "pansidong_queen":
		if st.has("_boss_swap_cd"):
			st["_boss_swap_cd"] = maxf(2.0, float(st["_boss_swap_cd"]) - 3.0)
	elif zid == "baiguling_banner":
		var bone: BoneMarshalBattle = BoneMarshalBattle.get_for(zb)
		if bone != null:
			bone.stock = mini(BoneMarshalBattle.STOCK_CAP, bone.stock + 1)
	elif zid == "baiguling_lord":
		var next_st: int = mini(ZombieBoneLord.STANCE_CAP, int(st.get("lord_stance", 0)) + 1)
		st["lord_stance"] = next_st
		BossFxChoreographer.on_lord_stance_changed(zb, next_st)
	elif zid == "red_eye_tyrant":
		st["tyrant_rage"] = mini(ZombieRedEyeTyrant.RAGE_CAP, int(st.get("tyrant_rage", 0)) + 1)
	if zb.get_parent() != null and not zb.is_hidden_in_fog() and DisplayServer.get_name() != "headless":
		var txt: String = "阶段霸体!" if kind == "phase" else "挣脱霸体!"
		FeedbackFX.spawn_ring_burst(zb.get_parent(), zb.position, Color(1.0, 0.86, 0.36, 0.90), 116.0, 0.32)
		FeedbackFX.spawn_floating_text(zb.get_parent(), zb.position + Vector2(0.0, -90.0), txt, Color(1.0, 0.90, 0.42), 17)


static func get_pre_push_urgency(boss: ZombieBase) -> float:
	if boss == null or not is_instance_valid(boss) or not BossPatrolHelper.is_patrol_boss(boss) or BossPatrolHelper.is_strong_push(boss):
		return 0.0
	if not boss.trait_state.has("_boss_timer_start_sec"):
		return 0.0
	var rem: float = BossEscapeService.get_remaining_push_sec(boss)
	if rem < 0.0 or rem > 10.0:
		return 0.0
	return clampf(1.0 - rem / 10.0, 0.0, 1.0)


static func apply_bar_extra_pulse(t_sb: StyleBoxFlat, m_sb: StyleBoxFlat, fl: ColorRect, hi_t: float, pulse_t: float, pre_push_u: float, unstoppable: bool, theme_id: String, accent: Color) -> void:
	var th: Dictionary = BossHpBarThemes.get_theme(theme_id)
	if unstoppable:
		t_sb.border_color = Color(1.0, 0.86, 0.36, 1.0)
		m_sb.border_color = Color(1.0, 0.88, 0.42, 1.0)
		if fl != null and hi_t <= 0.0:
			fl.color = Color(1.0, 0.88, 0.42, 0.14)
	elif pre_push_u > 0.0:
		var w: float = 0.72 if DisplayServer.get_name() == "headless" else (0.5 + 0.5 * sin(pulse_t * (4.0 + pre_push_u * 6.0)))
		t_sb.border_color = (th["trough_border"] as Color).lerp(Color(1.0, 0.64, 0.18, 1.0), 0.45 + 0.55 * w)
		m_sb.border_color = accent.lerp(Color(1.0, 0.64, 0.18, 1.0), 0.45 + 0.55 * w)
		if fl != null and hi_t <= 0.0:
			fl.color = Color(1.0, 0.68, 0.20, 0.06 + (0.10 + pre_push_u * 0.12) * w)
	elif fl != null and hi_t <= 0.0:
		fl.color = Color(1.0, 0.92, 0.65, 0.0)
