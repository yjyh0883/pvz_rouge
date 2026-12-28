extends RefCounted
class_name FrozenLakeWaterHazardHelper

## 冰封湖面「压冰成渊，入明水即沉」规则助手（Plan A）：
## - 普通重型载具（zomboni/catapult）驶入已破明水格 -> 0.75s 栽头冒烟沉没淘汰
## - 精英/Boss/词缀重型载具（含 frost_ice_roller）入水 -> 扣 38% 最大生命 + 短路停滞 2.5s
## - 普通非水生僵尸落水 -> 冰水失温 -45% 移速 + 冰蓝寒霜染色（离开水域自动清除）
## 零 Autoload 静态引用，兼容 tools/validate_data.gd 独立 SceneTree 编译边界。

const VEHICLE_IDS: Array[String] = ["zomboni", "catapult", "frost_ice_roller"]
const CHILL_KEY: String = "frozen_lake_chill"
const SINK_KEY: String = "frozen_lake_sink"
const STALL_KEY: String = "frozen_lake_stall"
const SINK_DURATION: float = 0.75
const STALL_DURATION: float = 2.5
const STALL_COOLDOWN: float = 6.0
const ELITE_WATER_DMG_RATIO: float = 0.38
const HYPOTHERMIA_MULT: float = 0.55


static func process_zombies(grid: GridManager, gm: Node, step: float) -> void:
	if grid == null or not grid.is_inside_tree():
		return
	for zv: Variant in grid.get_tree().get_nodes_in_group("zombies"):
		var z := zv as Node2D
		if z == null or not is_instance_valid(z) or not bool(z.get("is_active")):
			continue
		var z_st: Variant = z.get("trait_state")
		if z_st is Dictionary:
			var tsd: Dictionary = z_st as Dictionary
			if bool(tsd.get("flying", false)) or str(tsd.get("digger_phase", "")) == "tunnel":
				continue
		var zd: Resource = z.get("zombie_data") as Resource
		var zid: String = str(zd.get("zombie_id")) if zd != null else ""
		var is_vehicle: bool = zid in VEHICLE_IDS
		var zrow: int = int(z.get("row"))
		var zcol: int = RoofLayoutHelper.world_col(grid, z.position.x)
		var in_lake_water: bool = FrozenLakeService.is_lake_coord(zrow, zcol) and grid.get_terrain_at(zrow, zcol) == TerrainRule.TerrainType.WATER

		if is_vehicle:
			_process_vehicle(z, zid, zd, in_lake_water, gm, step)
		else:
			_process_regular_chill(z, zd, in_lake_water)


static func _process_vehicle(z: Node2D, zid: String, zd: Resource, in_water: bool, gm: Node, step: float) -> void:
	var sf := z.get("speed_factors") as FactorComposer
	var tc := z.get("tint_comp") as TintCompositor
	var anim := z.get("anim_sprite") as CanvasItem

	if bool(z.get_meta("_fl_sinking", false)):
		var rem: float = float(z.get_meta("_fl_sink_timer", SINK_DURATION)) - step
		z.set_meta("_fl_sink_timer", rem)
		var prog: float = clampf(1.0 - rem / SINK_DURATION, 0.0, 1.0)
		if anim != null and is_instance_valid(anim):
			var base_p: Variant = z.get("_base_sprite_pos")
			var bp: Vector2 = base_p as Vector2 if base_p is Vector2 else Vector2.ZERO
			anim.set("rotation", lerpf(0.0, -0.44, prog))
			anim.set("position", Vector2(bp.x, bp.y + prog * 46.0))
			BodyShaderHelper.apply_body_clip(anim, z.position.y + 14.0, 5.0, false, 10.0)
			if tc != null:
				tc.set_factor(SINK_KEY, Color(0.62, 0.74, 0.88), anim)
		if rem <= 0.0:
			z.call("take_damage", 999999.0, "execute")
		return

	var stall_cd: float = maxf(0.0, float(z.get_meta("_fl_stall_cd", 0.0)) - step)
	z.set_meta("_fl_stall_cd", stall_cd)
	var stall_rem: float = float(z.get_meta("_fl_stall_rem", 0.0))
	if stall_rem > 0.0:
		stall_rem = maxf(0.0, stall_rem - step)
		z.set_meta("_fl_stall_rem", stall_rem)
		if stall_rem <= 0.0:
			if sf != null:
				sf.clear_factor(STALL_KEY)
			if tc != null:
				tc.clear_factor(STALL_KEY, anim)

	if not in_water:
		return

	var is_elite_or_boss: bool = bool(z.get("is_boss")) or zid == "frost_ice_roller" or str(z.get("affix_id")) != ""
	if not is_elite_or_boss:
		_begin_vehicle_sink(z, gm, sf, tc, anim)
	elif stall_cd <= 0.0:
		var base_hp: float = float(zd.get("max_health")) if zd != null else 1000.0
		var hp_mult: float = maxf(0.01, float(z.get("custom_hp_mult")))
		var dmg: float = base_hp * hp_mult * ELITE_WATER_DMG_RATIO
		z.call("take_damage", dmg, "water")
		z.set_meta("_fl_stall_rem", STALL_DURATION)
		z.set_meta("_fl_stall_cd", STALL_COOLDOWN)
		if sf != null:
			sf.set_factor(STALL_KEY, 0.0)
		if tc != null:
			tc.set_factor(STALL_KEY, Color(0.68, 0.86, 1.18), anim)
		if gm != null and DisplayServer.get_name() != "headless":
			Sfx.play("water_enter", 0.08, -2.0)
			FeedbackFX.spawn_floating_text(gm, z.position + Vector2(0.0, -56.0), "进水短路!", Color(0.62, 0.92, 1.0), 15)


static func _begin_vehicle_sink(z: Node2D, gm: Node, sf: FactorComposer, tc: TintCompositor, anim: CanvasItem) -> void:
	z.set_meta("_fl_sinking", true)
	z.set_meta("_fl_sink_timer", SINK_DURATION)
	z.set("is_eating", false)
	if sf != null:
		sf.set_factor(SINK_KEY, 0.0)
	var shadow := z.get("shadow_sprite") as CanvasItem
	if shadow != null and is_instance_valid(shadow):
		shadow.visible = false
	if tc != null:
		tc.set_factor(SINK_KEY, Color(0.65, 0.76, 0.88), anim)
	if DisplayServer.get_name() != "headless":
		Sfx.play("water_enter", 0.06, -1.0)
		if gm != null:
			FeedbackFX.spawn_ring_burst(gm, z.position + Vector2(-12.0, 18.0), Color(0.72, 0.94, 1.0, 0.92), 54.0, 0.42)
			FeedbackFX.spawn_floating_text(gm, z.position + Vector2(0.0, -54.0), "沉没!", Color(0.66, 0.92, 1.0), 15)
			_spawn_sink_smoke(gm, z.position + Vector2(-8.0, -10.0))


static func _spawn_sink_smoke(parent: Node, pos: Vector2) -> void:
	for i: int in range(4):
		var puff := ColorRect.new()
		puff.size = Vector2(12.0 + float(i * 3), 10.0 + float(i * 2))
		puff.position = pos + Vector2(float(i - 2) * 10.0, -float(i) * 4.0)
		puff.color = Color(0.24, 0.30, 0.38, 0.68)
		puff.z_index = 4
		puff.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(puff)
		var tw := puff.create_tween().set_parallel(true)
		tw.tween_property(puff, "position", puff.position + Vector2(float(i - 1) * 12.0, -34.0), 0.55)
		tw.tween_property(puff, "modulate:a", 0.0, 0.55)
		tw.chain().tween_callback(puff.queue_free)


static func _process_regular_chill(z: Node2D, zd: Resource, in_water: bool) -> void:
	var sf := z.get("speed_factors") as FactorComposer
	var tc := z.get("tint_comp") as TintCompositor
	var anim := z.get("anim_sprite") as CanvasItem
	var is_aquatic: bool = (zd != null and RowSpawnSelector.resolve_zombie_affinity(zd as ZombieData) == "water") or ZombieDuckTube.is_duck(z)
	if is_aquatic:
		return
	if in_water:
		if sf != null:
			sf.set_factor(CHILL_KEY, HYPOTHERMIA_MULT)
		if tc != null:
			tc.set_factor(CHILL_KEY, Color(0.68, 0.86, 1.15), anim)
	else:
		if sf != null and sf.has_factor(CHILL_KEY):
			sf.clear_factor(CHILL_KEY)
		if tc != null and tc.has_factor(CHILL_KEY):
			tc.clear_factor(CHILL_KEY, anim)
