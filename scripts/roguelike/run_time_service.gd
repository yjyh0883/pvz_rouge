extends RefCounted
class_name RunTimeService


const KEY: String = "time_state"
const WEIGHTED: String = "weighted"
const FIXED: String = "fixed_1h"
const START_HOUR: int = 8
const DAY_HOURS: int = 24


static func get_state(rd: Node) -> Dictionary:
	var state: Variant = RunModifierHelper.get_mods(rd).get(KEY)
	return state if state is Dictionary else _defaults(rd)


static func ensure_state(rd: Node, mode: String = "") -> Dictionary:
	var state: Dictionary = get_state(rd)
	if mode == FIXED or mode == WEIGHTED:
		state["mode"] = mode
	RunModifierHelper.set_mod(rd, KEY, state)
	return state


static func _defaults(rd: Node) -> Dictionary:
	var act: int = int(rd.get("current_act")) if rd != null else 1
	return {"total_hours": START_HOUR, "season_index": SeasonMapDirector.resolve_season_for_act(act), "mode": WEIGHTED}


static func uses_mainline_clock(rd: Node) -> bool:
	var mods: Dictionary = RunModifierHelper.get_mods(rd)
	var travel: Dictionary = mods.get("travel", {}) as Dictionary
	var minigame: Dictionary = mods.get("active_minigame", {}) as Dictionary
	return rd != null and not bool(travel.get("active", false)) and minigame.is_empty()


static func get_node_hour_cost(node: MapNode, mode: String = WEIGHTED, rest_action: String = "") -> int:
	if node == null or node.node_type == MapNode.NodeType.START:
		return 0
	if node.node_type == MapNode.NodeType.REST:
		return get_rest_hour_cost(rest_action, mode)
	if mode == WEIGHTED and node.node_type in [MapNode.NodeType.ELITE, MapNode.NodeType.BOSS]:
		return 2
	return 1


static func get_rest_hour_cost(action: String, mode: String = WEIGHTED) -> int:
	if action == "camp_wait":
		return 6
	return 2 if action == "heal_lives" and mode == WEIGHTED else 1


static func advance_hours(rd: Node, delta_h: int) -> void :
	var state: Dictionary = ensure_state(rd)
	state["total_hours"] = int(state.get("total_hours", START_HOUR)) + maxi(0, delta_h)


static func advance_node(rd: Node, node: MapNode) -> void :
	if node == null or not uses_mainline_clock(rd):
		return
	var state: Dictionary = ensure_state(rd)
	if node.node_type == MapNode.NodeType.REST:
		if int(state.get("paid_rest_node", -1)) == node.get_instance_id():
			state.erase("paid_rest_node")
		else:
			advance_hours(rd, get_node_hour_cost(node))
		return
	advance_hours(rd, get_node_hour_cost(node, str(state.get("mode", WEIGHTED))))


static func can_apply_rest(rd: Node) -> bool:
	var node: MapNode = rd.call("get_pending_map_node") as MapNode if rd.has_method("get_pending_map_node") else null
	return node == null or int(get_state(rd).get("paid_rest_node", -1)) != node.get_instance_id()


static func apply_rest(rd: Node, action: String) -> void :
	if not can_apply_rest(rd):
		return
	var node: MapNode = rd.call("get_pending_map_node") as MapNode if rd.has_method("get_pending_map_node") else null
	var state: Dictionary = ensure_state(rd)
	if node != null:
		state["paid_rest_node"] = node.get_instance_id()
	advance_hours(rd, get_rest_hour_cost(action, str(state.get("mode", WEIGHTED))))


static func advance_to_next_morning(rd: Node, act_index: int) -> void :
	var state: Dictionary = ensure_state(rd)
	var now: int = int(state.get("total_hours", START_HOUR))
	var morning: int = (get_day_index(now) - 1) * DAY_HOURS + START_HOUR
	state["total_hours"] = morning if now < morning else morning + DAY_HOURS
	state["season_index"] = SeasonMapDirector.resolve_season_for_act(act_index)


@warning_ignore("integer_division")
static func get_day_index(total_hours: int) -> int:
	return total_hours / DAY_HOURS + 1


static func resolve_time_of_day(hours: int) -> String:
	var hour: int = posmod(hours, DAY_HOURS)
	if hour < 5 or hour >= 20:
		return "night"
	if hour < 8:
		return "dawn"
	return "day" if hour < 17 else "dusk"


static func get_sun_interval(tod: String) -> float:
	match tod:
		"dawn": return 11.0
		"dusk": return 12.0
		"night": return 0.0
		_: return 10.0


static func format_hour(total_hours: int) -> String:
	return "D%d %02d:00" % [get_day_index(total_hours), posmod(total_hours, DAY_HOURS)]


static func get_time_label(tod: String) -> String:
	match tod:
		"dawn": return "黎明"
		"dusk": return "黄昏"
		"night": return "黑夜"
		_: return "白昼"


static func format_clock_compact(rd: Node) -> String:
	var state: Dictionary = get_state(rd)
	var s_name: = SeasonMapDirector.get_season_name(int(state.get("season_index", 0)))
	return "%s · %s" % [s_name, format_hour(int(state.get("total_hours", START_HOUR)))]


static func estimate_arrival_hour(rd: Node, target: MapNode) -> Dictionary:
	var state: Dictionary = get_state(rd)
	var now_h: int = int(state.get("total_hours", START_HOUR))
	var mode: String = str(state.get("mode", WEIGHTED))
	if target == null or rd == null or not rd.has_method("get_current_map_node"):
		return {"total_hours": now_h, "delta_hours": 0, "time_of_day": resolve_time_of_day(now_h), "exact": true, "reachable": false}
	var cur: MapNode = rd.call("get_current_map_node") as MapNode
	if cur == null or target == cur or target.is_visited:
		return {"total_hours": now_h, "cost_hours": 0, "exit_hours": now_h, "delta_hours": 0, "time_of_day": resolve_time_of_day(now_h), "exact": true, "reachable": false}
	if target in cur.connected_nodes:
		var cost_h: = get_node_hour_cost(target, mode)
		return {"total_hours": now_h, "cost_hours": cost_h, "exit_hours": now_h + cost_h, "delta_hours": 0, "time_of_day": resolve_time_of_day(now_h), "exact": true, "reachable": true}
	var dist: Dictionary = {cur: 0}
	var queue: Array[MapNode] = [cur]
	while not queue.is_empty():
		var u: MapNode = queue.pop_front()
		var du: int = int(dist[u])
		for v_any in u.connected_nodes:
			var v: = v_any as MapNode
			if v == null:
				continue
			var step_h: int = get_node_hour_cost(u, mode) if u != cur else 0
			var nd: int = du + step_h
			if not dist.has(v) or nd < int(dist[v]):
				dist[v] = nd
				queue.append(v)
	if not dist.has(target):
		return {"total_hours": now_h, "cost_hours": 0, "exit_hours": now_h, "delta_hours": 0, "time_of_day": resolve_time_of_day(now_h), "exact": false, "reachable": false}
	var delta_h: int = int(dist[target])
	var arrive_h: int = now_h + delta_h
	var t_cost: int = get_node_hour_cost(target, mode)
	return {"total_hours": arrive_h, "cost_hours": t_cost, "exit_hours": arrive_h + t_cost, "delta_hours": delta_h, "time_of_day": resolve_time_of_day(arrive_h), "exact": false, "reachable": true}
