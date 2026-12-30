extends RefCounted
class_name MapInspectorForecastHelper

## 节点检视器抵达时间预报与语义化按钮文案助手


static func get_launch_cta_text(node: MapNode) -> String:
	if node == null:
		return "进入节点"
	match node.node_type:
		MapNode.NodeType.BATTLE: return "进入战斗"
		MapNode.NodeType.ELITE: return "挑战精英"
		MapNode.NodeType.BOSS: return "挑战首领"
		MapNode.NodeType.SHOP: return "进入商店"
		MapNode.NodeType.REST: return "前往营地"
		MapNode.NodeType.TREASURE: return "开启宝箱"
		MapNode.NodeType.EVENT: return "探索奇遇"
		_: return "进入%s" % node.get_type_name()


static func get_generic_type_summary(node: MapNode) -> String:
	if node.is_early_boss(): return node.reward_preview
	if node.is_hard_battle(): return "困难战斗 · 高危敌军编队"
	match node.node_type:
		MapNode.NodeType.BATTLE: return "常规遭遇战"
		MapNode.NodeType.ELITE: return "精英防线"
		MapNode.NodeType.BOSS: return "阶段首领 · 掉传奇圣物"
		MapNode.NodeType.EVENT: return "奇遇事件"
		MapNode.NodeType.SHOP: return "补给商店"
		MapNode.NodeType.TREASURE: return "秘藏宝箱"
		MapNode.NodeType.REST: return "休整营地"
		_: return "未知节点"


static func update_arrival_forecast(lbl: Label, node: MapNode, is_current: bool, is_reachable: bool) -> void:
	if lbl == null or node == null:
		return
	var fc: Dictionary = RunTimeService.estimate_arrival_hour(RunData, node)
	var arr_h: int = int(fc.get("total_hours", RunTimeService.START_HOUR))
	var tod: String = str(fc.get("time_of_day", "day"))
	var tod_lbl: String = RunTimeService.get_time_label(tod)
	var cost_h: int = int(fc.get("cost_hours", 0))
	var delta_h: int = int(fc.get("delta_hours", 0))
	var hhmm: String = "%02d:00" % posmod(arr_h, RunTimeService.DAY_HOURS)
	var col: Color = Color(1.0, 0.88, 0.56) if tod == "dawn" else (Color(0.68, 0.78, 1.0) if tod == "night" else (Color(1.0, 0.80, 0.58) if tod == "dusk" else Color(0.95, 0.86, 0.42)))
	lbl.add_theme_color_override("font_color", col)
	lbl.tooltip_text = ""
	if is_current or not is_reachable or node.is_visited:
		lbl.text = ""
	elif node.is_available:
		var dur: String = "+1~6h" if node.node_type == MapNode.NodeType.REST else ("+%dh" % cost_h)
		var cur_tod: String = RunTimeService.resolve_time_of_day(int(RunTimeService.get_state(RunData).get("total_hours", RunTimeService.START_HOUR)))
		lbl.text = ("战后 %s" % dur) if (delta_h == 0 and tod == cur_tod) else ("抵达 %s %s %s" % [hhmm, tod_lbl, dur])
	else:
		lbl.text = "预计 %s %s +%dh" % [hhmm, tod_lbl, delta_h]
