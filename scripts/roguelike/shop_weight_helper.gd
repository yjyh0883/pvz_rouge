extends RefCounted
class_name ShopWeightHelper

## 商店饰品动态权重助手（零 Autoload 静态引用）
## 负责环境对策匹配加权、临近羁绊升档加权与综合权重封顶。

const CORE_ITEM_WEIGHT: float = 2.00
const SYNERGY_NEXT_TIER_MULT: float = 1.45
const MAX_SYNERGY_CORE_MULT: float = 2.40
const ENV_MATCH_MULT: float = 1.50
const ENV_MISMATCH_MULT: float = 0.50

const EXTRA_ENV_ITEMS: Dictionary = {
	"anchor_amulet": ["pool", "rain", "thunder"],
}

const SYNERGY_THRESHOLDS: Dictionary = {
	"shooter": [2, 3, 5],
	"producer": [2, 3],
	"defender": [2, 3],
	"frost": [2, 3],
	"bomber": [2, 3],
	"mushroom": [2, 4],
	"aquatic": [2, 3],
	"support": [2, 3],
	"carrier": [2, 3],
	"heavy_ordnance": [2, 3],
}


static func get_env_tags_for_item(item_id: String) -> Array[String]:
	var out: Array[String] = []
	if item_id == "":
		return out
	for tag_v in WeatherTrinketHelper.COUNTER_ITEMS:
		var ids: Array = WeatherTrinketHelper.COUNTER_ITEMS[tag_v] as Array
		if item_id in ids:
			var tg := str(tag_v)
			if not (tg in out):
				out.append(tg)
	if EXTRA_ENV_ITEMS.has(item_id):
		for tag_v in (EXTRA_ENV_ITEMS[item_id] as Array):
			var tg := str(tag_v)
			if not (tg in out):
				out.append(tg)
	return out


static func collect_near_synergy_tags(deck: Array, owned_items: Array) -> Array[String]:
	var out: Array[String] = []
	var counts: Dictionary = StatPipeline.get_tag_counts(deck, owned_items)
	for tag_v in SYNERGY_THRESHOLDS:
		var tg := str(tag_v)
		var cnt: int = int(counts.get(tg, 0))
		if cnt < 1:
			continue
		var steps: Array = SYNERGY_THRESHOLDS[tg] as Array
		if (cnt + 1) in steps:
			out.append(tg)
	return out


static func count_owned_vitality_expansion(owned_items: Array) -> int:
	var c: int = 0
	for ov: Variant in owned_items:
		if VitalityEconomyService.is_expansion_vitality_item(str(ov)):
			c += 1
	return c


static func is_committed_vitality_build(owned_items: Array) -> bool:
	return count_owned_vitality_expansion(owned_items) >= 1


static func get_item_weight(
	it: ItemData,
	owned: bool,
	is_core: bool,
	owned_mult: float,
	upcoming_tags: Array = [],
	near_synergy_tags: Array = [],
	committed_vit: bool = false
) -> float:
	if it == null:
		return 0.0
	var is_vit_exp: bool = VitalityEconomyService.is_expansion_vitality_item(it.item_id)
	var base_owned_mult: float = maxf(owned_mult, 0.95) if (committed_vit and is_vit_exp) else owned_mult
	var w: float = base_owned_mult if owned else 1.0
	if committed_vit and is_vit_exp:
		w *= 1.80
	if not owned:
		if is_core:
			w *= CORE_ITEM_WEIGHT
		if not near_synergy_tags.is_empty():
			for st in it.synergy_tags:
				if str(st) in near_synergy_tags:
					w *= SYNERGY_NEXT_TIER_MULT
					break
		w = minf(w, MAX_SYNERGY_CORE_MULT)
	if not upcoming_tags.is_empty():
		var env_tags: Array[String] = get_env_tags_for_item(it.item_id)
		if not env_tags.is_empty():
			var matched := false
			for et in env_tags:
				if et in upcoming_tags:
					matched = true
					break
			w *= ENV_MATCH_MULT if matched else ENV_MISMATCH_MULT
	return w
