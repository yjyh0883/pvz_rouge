extends RefCounted
class_name ZombieCCResistanceUi

## 控制抗性战中限频弹字与图鉴/敌情详情标签格式化（零 Autoload 静态引用）

const POPUP_COOLDOWN_MS: int = 5000
const TIER_LABELS: Array[String] = ["无", "轻", "中", "高", "极"]


static func try_spawn_resist_popup(zb: Node, category: String) -> bool:
	if zb == null or not is_instance_valid(zb):
		return false
	var st_v: Variant = zb.get("trait_state")
	if not (st_v is Dictionary):
		return false
	var st: Dictionary = st_v as Dictionary
	var key: String = "_cc_res_pop_" + category
	var now_ms: int = BattleClock.now_ms()
	var prev_ms: int = int(st.get(key, -POPUP_COOLDOWN_MS - 1))
	if now_ms - prev_ms < POPUP_COOLDOWN_MS:
		return false
	st[key] = now_ms
	var txt: String = "寒抗"
	var col: Color = Color(0.68, 0.90, 1.0)
	if category == "disp":
		txt = "稳重"
		col = Color(1.0, 0.86, 0.48)
	elif category == "stun":
		txt = "韧性"
		col = Color(0.92, 0.78, 1.0)
	st["_cc_res_last_pop"] = txt
	if DisplayServer.get_name() != "headless" and zb is Node2D and zb.get_parent() != null:
		if not (zb.has_method("is_hidden_in_fog") and bool(zb.call("is_hidden_in_fog"))):
			FeedbackFX.spawn_floating_text(zb.get_parent(), (zb as Node2D).position + Vector2(0.0, -68.0), txt, col, 13)
	return true


static func spawn_break_drop_popup(zb: ZombieBase, txt: String) -> void:
	if zb == null or not is_instance_valid(zb) or txt == "":
		return
	zb.trait_state["_cc_res_break_pop"] = txt
	if DisplayServer.get_name() != "headless" and zb.get_parent() != null and not zb.is_hidden_in_fog():
		FeedbackFX.spawn_floating_text(zb.get_parent(), zb.position + Vector2(0.0, -76.0), txt, Color(1.0, 0.92, 0.36), 15)


static func _format_break_hint(zid: String, is_boss: bool, tr: String) -> String:
	var b: Dictionary = ZombieCCResistanceCatalog.get_static_profile(zid, is_boss, true, false, tr)
	var a: Dictionary = ZombieCCResistanceCatalog.get_static_profile(zid, is_boss, false, false, tr)
	var parts: Array[String] = []
	if int(a["frost"]) < int(b["frost"]):
		parts.append("寒抗降至%s" % TIER_LABELS[int(a["frost"])])
	if int(a["stun"]) < int(b["stun"]):
		parts.append("晕抗降至%s" % TIER_LABELS[int(a["stun"])])
	if int(a["disp"]) < int(b["disp"]):
		parts.append("稳重降至%s" % TIER_LABELS[int(a["disp"])])
	if parts.is_empty():
		return ""
	var prefix: String = "破轮后" if zid == "frost_ice_roller" else ("破锚后" if zid == "canal_sailor" else "破甲后")
	return prefix + "、".join(parts)


static func format_intel_bbcode(zid: String, is_boss: bool) -> String:
	var ml: SceneTree = Engine.get_main_loop() as SceneTree
	var dr: Node = ml.root.get_node_or_null("DataRegistry") if (ml != null and ml.root != null) else null
	var zd: Resource = dr.call("get_zombie", zid) as Resource if (dr != null and dr.has_method("get_zombie")) else null
	var tr: String = str(zd.get("trait_id")) if zd != null else ""
	var p: Dictionary = ZombieCCResistanceCatalog.get_static_profile(zid, is_boss, true, false, tr)
	var tags: Array[String] = []
	if str(p["special_mode"]) == "zomboss":
		tags.append("免疫常规控场")
		tags.append("元素球克制")
	else:
		var f_t: int = int(p["frost"])
		var s_t: int = int(p["stun"])
		var d_t: int = int(p["disp"])
		var lsm: float = float(p["legacy_slow_mult"])
		if f_t > 0:
			tags.append("寒抗·%s" % TIER_LABELS[f_t])
		elif lsm >= 0.0 and lsm < 1.0:
			tags.append("寒减速减免%d%%" % int(round((1.0 - lsm) * 100.0)))
		if s_t > 0:
			tags.append("晕抗·%s" % TIER_LABELS[s_t])
		if d_t > 0:
			tags.append("稳重·%s" % TIER_LABELS[d_t])
		if bool(p["dr"]):
			tags.append("连控递减")
	if bool(p["unswallowable"]):
		tags.append("不可吞噬")
	if zid == "newspaper":
		tags.append("狂暴后轻抗寒/晕/稳")
	var b_hint: String = _format_break_hint(zid, is_boss, tr)
	if tags.is_empty() and b_hint == "":
		return ""
	var out: String = "[color=#3A2D6B][b]控制抗性：[/b][/color]%s" % " · ".join(tags)
	if b_hint != "":
		out += "（%s）" % b_hint
	return out
