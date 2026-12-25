extends Node2D
class_name BiomeEnvRuntime

## 三大主题专属天气与节日运行时节点容器（group: "biome_env_runtime"）
## 零 Autoload 静态引用，_exit_tree() 清理状态防 ObjectDB 泄漏。

var game_manager: Node = null
var weather: BiomeWeatherHelper = BiomeWeatherHelper.new()
var festival: BiomeFestivalHelper = BiomeFestivalHelper.new()
var active_primary: String = "clear"
var _sync_timer: float = 0.0


func _ready() -> void:
	z_index = 25
	add_to_group("biome_env_runtime")
	set_process(false)


func _exit_tree() -> void:
	dispose()


func dispose() -> void:
	game_manager = null
	weather.reset()
	festival.setup("", 0, 1)
	set_process(false)


func setup_for_battle(gm: Node, node: MapNode, wave_mod: Dictionary, env_hazard: Dictionary) -> void:
	game_manager = gm
	weather.reset()
	active_primary = str(env_hazard.get("primary", env_hazard.get("id", "clear")))
	var fid := str(wave_mod.get("festival_id", ""))
	var fidx := int(wave_mod.get("festival_flag_idx", 0))
	var sub_w := node.sub_waves if node != null else 4
	festival.setup(fid, fidx, sub_w)
	set_process(BiomeEnvCatalog.is_biome_weather(active_primary) or fid != "")
	queue_redraw()


func get_env_primary() -> String:
	var tree := get_tree()
	if tree != null:
		var env := tree.get_first_node_in_group("environment_controller")
		if env != null:
			active_primary = str(env.get("current_primary"))
	return active_primary


func _process(delta: float) -> void:
	if game_manager == null or not is_instance_valid(game_manager):
		return
	var pri := get_env_primary()
	var grid := game_manager.get("grid_manager") as GridManager
	weather.tick(self, grid, pri, delta)
	festival.tick(self, game_manager, grid, delta)
	_sync_timer -= delta
	if _sync_timer <= 0.0:
		_sync_timer = 0.25
		_sync_zombies(pri)
	queue_redraw()


func _input(event: InputEvent) -> void:
	if festival.festival_id != "soul_lantern" or festival.souls.is_empty():
		return
	if event is InputEventMouseMotion:
		festival.handle_pointer_hover(get_global_mouse_position(), self, game_manager)
	elif event is InputEventScreenDrag:
		festival.handle_pointer_hover((event as InputEventScreenDrag).position, self, game_manager)


func _draw() -> void:
	var grid := game_manager.get("grid_manager") as GridManager if game_manager != null else null
	weather.draw_fx(self, grid, active_primary)
	BiomeFestivalFx.draw_festival(self, grid, festival)


func _sync_zombies(pri: String) -> void:
	var tree := get_tree()
	if tree == null:
		return
	var now_ms := BattleClock.now_ms()
	for zv in tree.get_nodes_in_group("zombies"):
		var z := zv as ZombieBase
		if z == null or not is_instance_valid(z) or not z.is_active or z.zombie_data == null:
			continue
		if festival.is_on_loom_row(z.row):
			festival.ensure_silk_shield(z)
		var m := 1.0
		if pri == "silk_miasma" and ("pansidong" in z.zombie_data.theme_tags): m *= 1.16
		elif pri == "bone_gale" and ("baiguling" in z.zombie_data.theme_tags): m *= 1.15
		elif pri == "osmanthus_mist" and (z.zombie_data.zombie_id == "garden_lantern" or z.zombie_data.is_armored): m *= 0.85
		if festival.festival_id == "firecracker_fest" and festival.is_active and (("chinese_garden" in z.zombie_data.theme_tags) or z.zombie_data.is_armored): m *= 1.16
		if now_ms < int(z.get_meta("_soul_frenzy_until", 0)): m *= 1.20
		z.speed_factors.set_factor("biome_env", m)


static func on_blover_gust(tree: SceneTree) -> void:
	var rt := BiomeEnvCombatHooks.get_rt(tree)
	if rt != null: rt.weather.on_blover_gust(rt)


static func on_ash_exploded(bomb: Node2D, mode: String, dmg_range: float) -> void:
	var rt := BiomeEnvCombatHooks.get_rt(bomb)
	if rt == null: return
	rt.weather.on_ash_exploded(rt, bomb, mode, dmg_range)
	rt.festival.on_ash_exploded(rt, rt.game_manager)


static func get_banner_info(node_or_tree: Variant) -> Dictionary:
	var rt := BiomeEnvCombatHooks.get_rt(node_or_tree)
	return rt.festival.get_banner_info() if rt != null else {"visible": false, "text": "", "accent": Color.WHITE, "tooltip": ""}
