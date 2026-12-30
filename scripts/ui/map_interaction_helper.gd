extends RefCounted
class_name MapInteractionHelper

## 远征路线图路线高亮上下文、侦察情报参数与分层返回键分发助手


static func compute_highlight_state(lsel: LevelSelectUI) -> Dictionary:
	var cur: MapNode = RunData.get_current_map_node()
	var focus: MapNode = lsel.preview_node if lsel.preview_node != null else (lsel.hovered_node if lsel.hovered_node != null else lsel.pinned_node)
	var prefix: Dictionary = {}
	var down: Dictionary = {}
	var corridor: Dictionary = {}
	var use_scout: bool = false
	if focus != null:
		var is_scout_focus: bool = (lsel.preview_node != null) or (lsel.hovered_node != null and lsel.hovered_node != cur and not lsel.hovered_node.is_available and lsel._reachable_from_current.has(lsel.hovered_node))
		if is_scout_focus:
			var info: Dictionary = MapRouteGraphHelper.compute_scout_corridor(cur, focus, lsel.map_data, lsel._reachable_from_current)
			if bool(info["reachable"]):
				prefix = info["prefix"] as Dictionary
				down = info["downstream"] as Dictionary
				corridor = info["corridor"] as Dictionary
				use_scout = true
		elif lsel._reachable_from_current.has(focus) or focus == cur:
			down = MapRouteGraphHelper.collect_reachable(focus)
			corridor = down
	return {"prefix": prefix, "downstream": down, "corridor": corridor, "use_scout": use_scout}


static func make_render_ctx(lsel: LevelSelectUI) -> Dictionary:
	var act_col: Color = TowerActConfig.get_act(RunData.current_act).get("accent_color", Color(0.55, 0.72, 0.38)) as Color
	var has_corr: bool = (not lsel._corridor_nodes.is_empty()) and (lsel.preview_node != null or lsel.hovered_node != null or lsel.pinned_node != null)
	return {
		"current_node": RunData.get_current_map_node(),
		"inspected_node": lsel._get_inspected_node(),
		"pinned_node": lsel.pinned_node,
		"preview_node": lsel.preview_node,
		"hovered_node": lsel.hovered_node,
		"reachable": lsel._reachable_from_current,
		"prefix": lsel._scout_prefix,
		"downstream": lsel._downstream_of_inspected,
		"corridor": lsel._corridor_nodes,
		"has_corridor": has_corr,
		"use_scout_corridor": lsel._use_scout_corridor,
		"path_history": RunData.path_history,
		"filter_type": lsel.active_filter_type,
		"act_tint": act_col,
	}


static func build_inspect_opts(lsel: LevelSelectUI, _target: MapNode, cur: MapNode, is_reach: bool) -> Dictionary:
	if lsel.preview_node != null:
		var conflict: bool = (
			lsel.pinned_node != null
			and lsel.pinned_node.is_available
			and is_reach
			and not MapRouteGraphHelper.branch_reaches_target(lsel.pinned_node, lsel.preview_node)
		)
		return {
			"is_scout": true,
			"has_pinned": lsel.pinned_node != null,
			"branch_conflict": conflict,
			"steps_ahead": MapRouteGraphHelper.compute_min_steps(cur, lsel.preview_node),
		}
	return {}


static func build_header_opts(lsel: LevelSelectUI, act_cfg: Dictionary, boss_disp: Dictionary) -> Dictionary:
	return {
		"current_act": RunData.current_act, "current_layer": RunData.get_current_layer(),
		"act_layers": lsel.map_data.size(), "cleared_acts": RunData.cleared_acts,
		"global_floor": RunData.get_global_floor(), "total_floors": RunData.get_total_floors(),
		"boss_name": str(boss_disp.get("boss_name", act_cfg["boss_name"])),
		"brain_id": RunData.selected_brain_id, "hero_id": RunData.selected_hero_id,
		"diff_name": DifficultyConfig.get_tier_name(RunData.difficulty_id),
		"ascension": AscensionConfig.get_level(RunData), "run_seed": RunData.run_seed,
		"brain_state": RunData.brain_state, "data_registry": DataRegistry,
		"time_state": RunTimeService.get_state(RunData), "player_level": RunData.player_level,
		"brain_cells": RunData.brain_cells, "xp_needed": RunData.get_xp_for_next_level(),
		"pending_level_ups": RunData.pending_level_ups,
	}


static func handle_back_request(lsel: LevelSelectUI) -> void:
	if MobileViewportHelper.is_back_consumed_this_frame():
		return
	if lsel._post_battle != null and lsel._post_battle.level_up_overlay != null and lsel._post_battle.level_up_overlay.visible:
		MobileViewportHelper.mark_back_consumed()
		return
	if MobileViewportHelper.close_top_overlay_in(lsel):
		return
	if MapLayoutAndChromeHelper.close_header_popover(lsel):
		MobileViewportHelper.mark_back_consumed()
		return
	if MapNavOverlayHelper.close_filter_popover(lsel):
		MobileViewportHelper.mark_back_consumed()
		return
	if lsel.preview_node != null:
		MobileViewportHelper.mark_back_consumed()
		lsel._clear_preview_node()
		return
	if lsel.pinned_node != null:
		MobileViewportHelper.mark_back_consumed()
		lsel._clear_pinned_node()
		return
	if lsel.active_filter_type != -1:
		MobileViewportHelper.mark_back_consumed()
		lsel._on_filter_selected(-1)
		return
	MobileViewportHelper.mark_back_consumed()
	lsel._on_back_pressed()
