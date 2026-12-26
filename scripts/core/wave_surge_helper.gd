extends RefCounted
class_name WaveSurgeHelper

## 主动急袭「乘胜追击」（零 Autoload 静态引用）
## 快速无损清波（<= 12s 且未丢车）后，玩家可主动选择立即迎战下一波并追加 1 名精英换取额外奖励。

const FAST_CLEAR_SEC: float = 12.0
const REWARD_GOLD: int = 20
const REWARD_SUN: int = 30
const REWARD_CELLS: int = 25

var fast_clear_streak: int = 0
var last_mowers_at_start: int = 0
var surge_calls_used: int = 0
var surge_offered_sub: int = -1


func reset() -> void:
	fast_clear_streak = 0
	last_mowers_at_start = 0
	surge_calls_used = 0
	surge_offered_sub = -1


func on_sub_start(mowers_used: int) -> void:
	last_mowers_at_start = mowers_used


func record_sub_clear(elapsed_sec: float, mowers_used: int) -> void:
	if elapsed_sec > 0.0 and elapsed_sec <= FAST_CLEAR_SEC and mowers_used == last_mowers_at_start:
		fast_clear_streak += 1
	else:
		fast_clear_streak = 0


func can_offer_surge(sub_index: int, total_waves: int, is_boss_wait: bool) -> bool:
	return fast_clear_streak >= 1 and not is_boss_wait and sub_index < total_waves and surge_offered_sub != sub_index


static func pick_surge_elite_id(act: int, sub_idx: int) -> String:
	if act <= 1:
		return "bucket"
	if act == 2:
		return "frost_bucket"
	return "football" if (sub_idx % 2 == 0) else "newspaper"


func apply_surge_reward_and_inject(rd: Node, batches: Array, sub_index: int) -> Dictionary:
	surge_offered_sub = sub_index
	surge_calls_used += 1
	var act: int = int(rd.get("current_act")) if rd != null else 1
	var elite_id: String = pick_surge_elite_id(act, sub_index)
	if sub_index >= 0 and sub_index < batches.size() and batches[sub_index] is Array:
		(batches[sub_index] as Array).append({
			"id": elite_id,
			"golden": false,
			"affix": "armored_plus" if act >= 2 else "",
			"surge_elite": true,
		})
	if rd != null:
		if rd.has_method("add_gold"):
			rd.call("add_gold", REWARD_GOLD)
		if rd.has_method("add_brain_cells"):
			rd.call("add_brain_cells", REWARD_CELLS)
	var ml: SceneTree = Engine.get_main_loop() as SceneTree
	var eb: Node = ml.root.get_node_or_null("EventBus") if ml != null else null
	if eb != null and eb.has_signal("sun_collected"):
		eb.emit_signal("sun_collected", REWARD_SUN)
	return {
		"elite_id": elite_id,
		"gold": REWARD_GOLD,
		"sun": REWARD_SUN,
		"cells": REWARD_CELLS,
	}
