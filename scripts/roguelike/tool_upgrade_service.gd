extends RefCounted
class_name ToolUpgradeService

## 园艺工具升级体系（铲子 / 手套 / 缓时怀表 / 推车改装，Lv.1 -> Lv.2 -> Lv.3，零 Autoload 静态引用）

const MOD_KEY: String = "tool_levels"
const TOOLS: Array[String] = ["shovel", "glove", "chrono", "mower"]

const UPGRADE_CATALOG: Dictionary = {
	"shovel": {
		1: {"name": "铁铲", "desc": "移除植物，0% 返还阳光", "cost": 0, "refund": 0.0},
		2: {"name": "阳光铲", "desc": "铲除常规植物返还 35% 阳光", "cost": 55, "refund": 0.35},
		3: {"name": "金阳铲", "desc": "返还 55% 阳光；满血且存活≥15s 留 5s 肥沃格(-15☀)", "cost": 95, "refund": 0.55},
	},
	"glove": {
		1: {"name": "布手套", "desc": "仅移动轻/中型单格植物，冷却 10s", "cost": 0, "cd": 10.0, "max_weight": 1},
		2: {"name": "重型工装手套", "desc": "可移重型单格，冷却 8.5s，落地回血 8%", "cost": 65, "cd": 8.5, "max_weight": 2},
		3: {"name": "磁力大师手套", "desc": "解锁双格移位与全大脑互换(非操盘手互换+2s冷)，冷却 7s", "cost": 105, "cd": 7.0, "max_weight": 3},
	},
	"chrono": {
		1: {"name": "铜怀表", "desc": "缓时 4.0s / 冷却 16s", "cost": 0, "dur": 4.0, "cd": 16.0},
		2: {"name": "银链怀表", "desc": "缓时 4.0s / 冷却 14s，期间植物攻速 +10%", "cost": 60, "dur": 4.0, "cd": 14.0},
		3: {"name": "星轨时计", "desc": "缓时 4.5s / 冷却 12s，开启全卡 CD-1.0s 并吸阳(16s充能)", "cost": 100, "dur": 4.5, "cd": 12.0},
	},
	"mower": {
		1: {"name": "标准推车", "desc": "原版单行清场", "cost": 0},
		2: {"name": "加固保险杠", "desc": "修车费 -5G，出发瞬间轻击退邻行压线僵尸", "cost": 50},
		3: {"name": "涡轮推车", "desc": "每幕限 1 次：首次触发推车免费自动修复(仍计入推车消耗)", "cost": 95},
	},
}

const HEAVY_SINGLE_IDS: Array[String] = ["tall_nut", "giant_wallnut", "winter_melon", "gloom_shroom", "melon_pult", "spikerock", "gatling_pea"]
const WEIGHT_LIGHT: int = 1
const WEIGHT_HEAVY: int = 2
const WEIGHT_MULTI: int = 3
const FERTILE_DURATION_MS: int = 5000
const GOLDEN_FERTILE_MIN_ALIVE_MS: int = 15000
const GOLDEN_FERTILE_DISCOUNT: int = 15
const SHOVEL_REFUND_CAP: float = 0.75
const GLOVE_SWAP_EXTRA_CD: float = 2.0
const CHRONO_BURST_CD_REDUCE: float = 1.0
const CHRONO_BURST_ICD_MS: int = 16000
const MOWER_FREE_ACT_KEY: String = "tool_mower_free_act"

static var _shovel_fertile: Dictionary = {}
static var _chrono_burst_cd_until_ms: int = -1


static func reset_battle_state() -> void:
	_shovel_fertile.clear()
	_chrono_burst_cd_until_ms = -1
	ChaosShovelHelper.reset_battle_state()


static func mark_fertile_cell(gp: Vector2i, grid: Node = null) -> void:
	_shovel_fertile[gp] = BattleClock.now_ms() + FERTILE_DURATION_MS
	if grid != null and grid.has_method("get_cell"):
		var cell: Node = grid.call("get_cell", gp.y, gp.x) as Node
		if cell != null and is_instance_valid(cell):
			var old: Node = cell.get_node_or_null("GoldenFertileFx")
			if old != null and is_instance_valid(old): old.queue_free()
			var fx: ColorRect = ColorRect.new()
			fx.name = "GoldenFertileFx"; fx.position = Vector2(-42.0, -34.0); fx.size = Vector2(84.0, 68.0)
			fx.color = Color(1.0, 0.86, 0.24, 0.28); fx.mouse_filter = Control.MOUSE_FILTER_IGNORE; fx.z_index = 1
			cell.add_child(fx)
			var tw: Tween = fx.create_tween()
			tw.tween_property(fx, "color:a", 0.0, float(FERTILE_DURATION_MS) / 1000.0)
			tw.tween_callback(fx.queue_free)


static func has_fertile_cell(gp: Vector2i) -> bool:
	return int(_shovel_fertile.get(gp, -1)) > BattleClock.now_ms()


static func consume_fertile_discount(gp: Vector2i) -> int:
	if not has_fertile_cell(gp):
		return 0
	_shovel_fertile.erase(gp)
	return get_shovel_fertile_discount()


static func is_golden_fertile_eligible(plant: Node) -> bool:
	if plant == null or not is_instance_valid(plant): return false
	if bool(plant.get_meta("chaos_morphed", false)): return false
	var pd: Resource = plant.get("plant_data") as Resource
	if pd == null or str(pd.get("plant_type")) == "bomber": return false
	var max_hp: float = float(plant.get("max_effective_health"))
	var cur_hp: float = float(plant.get("current_health"))
	if max_hp <= 0.0 or cur_hp < max_hp - 0.5: return false
	var spawn_ms: int = int(plant.get_meta("spawn_ms", BattleClock.now_ms()))
	return (BattleClock.now_ms() - spawn_ms) >= GOLDEN_FERTILE_MIN_ALIVE_MS


static func try_consume_free_mower_repair(rd: Node = null) -> bool:
	var r: Node = _rd(rd)
	if r == null or not can_free_auto_repair_mower(r):
		return false
	var act: int = maxi(1, int(r.get("current_act")))
	var mods: Dictionary = RunModifierHelper.get_mods(r)
	if int(mods.get(MOWER_FREE_ACT_KEY, 0)) == act:
		return false
	mods[MOWER_FREE_ACT_KEY] = act
	return true


static func apply_hud_slot_visuals(slots: Dictionary, rd: Node = null) -> void:
	var map_keys: Array[Dictionary] = [{"slot": "glove", "tool": "glove"}, {"slot": "bt", "tool": "chrono"}]
	for entry: Dictionary in map_keys:
		var sk: String = str(entry["slot"])
		if not slots.has(sk): continue
		var d: Dictionary = slots[sk] as Dictionary
		var btn: Button = d.get("btn", null) as Button
		if btn != null and is_instance_valid(btn):
			var c: Color = get_tier_tint(str(entry["tool"]), rd)
			btn.modulate = Color(1.0, 1.0, 1.0) if get_level(str(entry["tool"]), rd) <= 1 else c.lerp(Color.WHITE, 0.35)


static func _rd(rd: Node = null) -> Node:
	if rd != null:
		return rd
	var ml: SceneTree = Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("RunData") if (ml != null and ml.root != null) else null


static func get_level(tool_id: String, rd: Node = null) -> int:
	var r: Node = _rd(rd)
	if r == null:
		return 1
	var map_v: Variant = RunModifierHelper.get_mods(r).get(MOD_KEY, {})
	if not (map_v is Dictionary):
		return 1
	return clampi(int((map_v as Dictionary).get(tool_id, 1)), 1, 3)


static func set_level(rd: Node, tool_id: String, lv: int) -> void:
	if rd == null or not (tool_id in TOOLS):
		return
	var mods: Dictionary = RunModifierHelper.get_mods(rd)
	var cur: Dictionary = (mods.get(MOD_KEY, {}) as Dictionary).duplicate() if mods.get(MOD_KEY, null) is Dictionary else {}
	cur[tool_id] = clampi(lv, 1, 3)
	mods[MOD_KEY] = cur


static func can_upgrade(tool_id: String, rd: Node = null) -> bool:
	return (tool_id in TOOLS) and get_level(tool_id, rd) < 3


static func get_next_upgrade(tool_id: String, rd: Node = null) -> Dictionary:
	var cur_lv: int = get_level(tool_id, rd)
	if cur_lv >= 3 or not UPGRADE_CATALOG.has(tool_id):
		return {}
	var next_lv: int = cur_lv + 1
	var ov: Dictionary = ChaosShovelHelper.get_shovel_upgrade_override(next_lv, rd) if tool_id == "shovel" else {}
	var info: Dictionary = ov if not ov.is_empty() else ((UPGRADE_CATALOG[tool_id] as Dictionary).get(next_lv, {}) as Dictionary).duplicate(true)
	info["tool_id"] = tool_id
	info["level"] = next_lv
	return info


static func upgrade_tool(rd: Node, tool_id: String) -> Dictionary:
	var info: Dictionary = get_next_upgrade(tool_id, rd)
	if info.is_empty() or rd == null:
		return {}
	set_level(rd, tool_id, int(info["level"]))
	if rd.has_method("record_buff_acquired"):
		rd.call("record_buff_acquired", "工具·%s" % str(info["name"]), str(info["desc"]), "tool")
	return info


static func get_plant_weight(pd: PlantData) -> int:
	if pd == null:
		return WEIGHT_LIGHT
	if pd.occupies_multiple_cells():
		return WEIGHT_MULTI
	if pd.sun_cost >= 250 or ("heavy_ordnance" in pd.tags) or (pd.plant_id in HEAVY_SINGLE_IDS):
		return WEIGHT_HEAVY
	return WEIGHT_LIGHT


static func get_glove_max_weight(rd: Node = null) -> int:
	var lv: int = get_level("glove", rd)
	return WEIGHT_MULTI if lv >= 3 else (WEIGHT_HEAVY if lv >= 2 else WEIGHT_LIGHT)


static func get_glove_cooldown(base_cd: float, rd: Node = null, is_swap: bool = false) -> float:
	var lv: int = get_level("glove", rd)
	var is_tac: bool = BrainTraitService.get_active_brain_id(rd) == "tactician"
	var eff: float = base_cd
	if is_tac:
		var floor_cd: float = minf(base_cd, 4.0)
		eff = maxf(floor_cd, base_cd - float(lv - 1) * 0.5)
	else:
		var scale: float = 0.70 if lv >= 3 else (0.85 if lv >= 2 else 1.0)
		eff = base_cd * scale
	if is_swap and not is_tac:
		eff += GLOVE_SWAP_EXTRA_CD
	if ItemRelicBonusHelper.has_relic("relic_no_retreat", rd):
		eff *= 2.0
	return eff * VitalityItemEffects.get_cd_mult(rd)


static func get_glove_land_heal_ratio(rd: Node = null) -> float:
	return 0.08 if get_level("glove", rd) >= 2 else 0.0


static func is_swap_unlocked(rd: Node = null) -> bool:
	return BrainTraitService.get_active_brain_id(rd) == "tactician" or get_level("glove", rd) >= 3


static func get_shovel_refund_ratio(rd: Node = null) -> float:
	var lv: int = get_level("shovel", rd)
	var base: float = 0.55 if lv >= 3 else (0.35 if lv >= 2 else 0.0)
	if BrainTraitService.get_active_brain_id(rd) == "hyperactive":
		base = maxf(base, 0.35) + 0.15
	if BrainLevelTraitService.has_special(rd, "hyper_refund"):
		base += 0.10
	return minf(SHOVEL_REFUND_CAP, base)


static func is_shovel_blocked_by_relic(rd: Node = null) -> bool:
	return ItemRelicBonusHelper.has_relic("relic_no_retreat", rd)


static func get_shovel_fertile_discount() -> int:
	return GOLDEN_FERTILE_DISCOUNT


static func get_chrono_duration(rd: Node = null) -> float:
	var lv: int = get_level("chrono", rd)
	return 4.5 if lv >= 3 else 4.0


static func get_chrono_cooldown(rd: Node = null) -> float:
	var lv: int = get_level("chrono", rd)
	return (12.0 if lv >= 3 else (14.0 if lv >= 2 else 16.0)) * VitalityItemEffects.get_cd_mult(rd)


static func get_chrono_plant_speed_bonus(rd: Node = null) -> float:
	return 1.10 if get_level("chrono", rd) >= 2 else 1.0


static func has_chrono_burst_effect(rd: Node = null) -> bool:
	return get_level("chrono", rd) >= 3


static func get_chrono_burst_cd_reduce() -> float:
	return CHRONO_BURST_CD_REDUCE


static func try_consume_chrono_burst(rd: Node = null) -> bool:
	if not has_chrono_burst_effect(rd):
		return false
	var now_ms: int = BattleClock.now_ms()
	if now_ms < _chrono_burst_cd_until_ms:
		return false
	_chrono_burst_cd_until_ms = now_ms + CHRONO_BURST_ICD_MS
	return true


static func get_tier_tint(tool_id: String, rd: Node = null) -> Color:
	var lv: int = get_level(tool_id, rd)
	return Color(1.0, 0.88, 0.34) if lv >= 3 else (Color(0.56, 0.86, 1.0) if lv == 2 else Color(0.82, 0.84, 0.86))


static func get_mower_repair_discount(rd: Node = null) -> int:
	return 5 if get_level("mower", rd) >= 2 else 0


static func can_free_auto_repair_mower(rd: Node = null) -> bool:
	return get_level("mower", rd) >= 3
