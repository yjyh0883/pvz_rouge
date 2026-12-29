extends Node2D
class_name EnvironmentController



const MAX_LIGHTS: = 24
const LIMITED_VIEW_SHADER_PATH: = "res://assets/shaders/limited_view.gdshader"

var active_hazard: Dictionary = {}
var hazard_id: String = "clear"
var current_primary: String = "clear"
var current_overlay: String = "none"
var time_of_day: String = "day"
var is_cold_region: bool = false
var intensity: float = 1.0
var game_manager: GameManager = null
var soil: SoilEcologyService = SoilEcologyService.new()

var _fog_renderer: FogRenderer = null
var _blackout_rect: ColorRect = null
var _blackout_mat: ShaderMaterial = null
var _tint_rect: ColorRect = null
var _fx: WeatherFxHelper = WeatherFxHelper.new(); var _audio: WeatherAudioHelper = WeatherAudioHelper.new()
var _bolt_segments: Array[Array] = []
var _cached_lights: Array[Vector3] = []
var _is_frost_theme: bool = false; var _liquid_water_battle: bool = false
var _timeline: Array = []
var _phase_idx: int = 0
var _phase_timer: float = 0.0
var _warned_next: bool = false
var _cur_darkness: float = 0.0
var _target_darkness: float = 0.0
var _cur_tint: Color = Color(1, 1, 1, 0)
var _target_tint: Color = Color(1, 1, 1, 0)
var _fog_dispel_timer: float = 0.0
var _fog_alpha_mult: float = 1.0
var _lightning_timer: float = 4.2
var _lightning_count: int = 0
var _hail_timer: float = 2.4
var _flash_alpha: float = 0.0
var _light_sample_timer: float = 0.0
var tailwind_timer: float = 0.0
var tailwind_crit_bonus: bool = false; var tailwind_speed_bonus: bool = false
var _chain_arcs: Array = []
var _pending_strike: Dictionary = {}

func _ready() -> void :
	z_index = 40;add_to_group("environment_controller")
	_tint_rect = ColorRect.new();_tint_rect.position = Vector2(-560.0, -360.0);_tint_rect.size = Vector2(2400.0, 1440.0);_tint_rect.color = Color(1, 1, 1, 0)
	_tint_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE;_tint_rect.show_behind_parent = true;_tint_rect.visible = false;add_child(_tint_rect)
	_fog_renderer = FogRenderer.new();_fog_renderer.show_behind_parent = true;add_child(_fog_renderer)
	_blackout_rect = ColorRect.new();_blackout_rect.position = Vector2(-560.0, -360.0);_blackout_rect.size = Vector2(2400.0, 1440.0);_blackout_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh: = load(LIMITED_VIEW_SHADER_PATH) as Shader
	_blackout_mat = ShaderMaterial.new();_blackout_mat.shader = sh
	_blackout_mat.set_shader_parameter("rect_origin", _blackout_rect.position)
	_blackout_mat.set_shader_parameter("canvas_size", _blackout_rect.size)
	_blackout_rect.material = _blackout_mat;_blackout_rect.show_behind_parent = true;_blackout_rect.visible = false;add_child(_blackout_rect)

func apply_hazard(hazard: Dictionary, gm: GameManager) -> void :
	game_manager = gm
	var node: MapNode = RunData.get_pending_map_node()
	var tod: = node.time_of_day if node != null else ("night" if RunData.selected_theme_id == "mist_night" else "day")
	_liquid_water_battle = WaterWeatherPolicy.has_liquid_grid(gm.grid_manager if gm else null) or WaterWeatherPolicy.has_water_plan(hazard)
	_is_frost_theme = (RunData.selected_theme_id == "frostbite_cave") and not _liquid_water_battle
	var cold_flag: = _is_frost_theme or (node != null and (node.act_index == 2 or node.terrain_preset in ["ice_lanes", "frost_basin", "frozen_lake"]))
	var norm: = WaterWeatherPolicy.sanitize(WeatherCatalog.normalize_hazard(hazard, tod, cold_flag), _liquid_water_battle, tod)
	active_hazard = norm;hazard_id = str(norm.get("id", "clear"))
	intensity = clampf(float(norm.get("intensity", 1.0)), 0.0, 1.6)
	time_of_day = str(norm.get("time_of_day", tod));is_cold_region = bool(norm.get("is_cold", cold_flag))
	_timeline = (norm.get("timeline", []) as Array).duplicate(true);_phase_idx = 0
	_bolt_segments.clear();_cached_lights.clear();_pending_strike.clear()
	_fog_dispel_timer = 0.0;_fog_alpha_mult = 1.0;_flash_alpha = 0.0;_lightning_count = 0;_hail_timer = 2.2
	tailwind_timer = 0.0;tailwind_crit_bonus = false;tailwind_speed_bonus = false;_chain_arcs.clear()
	WeatherTrinketHelper.reset_wave_state()
	if FloodWeatherService.is_flood_hazard(active_hazard): FloodWeatherService.apply_battle_plan(gm, active_hazard)
	soil.season_index = int(active_hazard.get("season_index", -1));soil.is_ice_map = (node != null and node.terrain_preset in ["ice_lanes", "frost_basin", "frozen_lake"]);soil.reset(gm.grid_manager if gm else null)
	_enter_phase(0, true)

func _enter_phase(idx: int, instant: bool) -> void :
	var ph: Dictionary = _timeline[idx] if idx < _timeline.size() else {"primary": "clear", "overlay": "none", "duration": 36.0}
	current_primary = WaterWeatherPolicy.compatible_primary(str(ph.get("primary", "clear")), _liquid_water_battle)
	current_overlay = WeatherCatalog.resolve_overlay_for_primary(current_primary, str(ph.get("overlay", "none")), time_of_day)
	_phase_timer = maxf(18.0, float(ph.get("duration", 26.0)));_warned_next = false
	_apply_weather_state(instant)

func force_transition_to(primary: String, overlay: String = "none", instant: bool = false) -> void :
	current_primary = WaterWeatherPolicy.compatible_primary(primary, _liquid_water_battle)
	current_overlay = WeatherCatalog.resolve_overlay_for_primary(current_primary, overlay, time_of_day)
	_apply_weather_state(instant)

func _apply_weather_state(instant: bool) -> void :
	_target_darkness = WeatherCatalog.get_target_darkness(current_primary, time_of_day, intensity)
	_target_tint = WeatherCatalog.get_primary_def(current_primary).get("tint", Color(1, 1, 1, 0)) as Color
	if instant:
		_cur_darkness = _target_darkness;_cur_tint = _target_tint
	if _tint_rect:
		_tint_rect.color = _cur_tint;_tint_rect.visible = _cur_tint.a > 0.01 or _target_tint.a > 0.01
	if _blackout_rect and _blackout_mat:
		_blackout_rect.visible = _cur_darkness > 0.01 or _target_darkness > 0.01 or _flash_alpha > 0.01
		_blackout_mat.set_shader_parameter("darkness", _cur_darkness)
		_blackout_mat.set_shader_parameter("night_tint", Color(0.015, 0.025, 0.07) if current_primary == "thunderstorm" else Color(0.025, 0.035, 0.1))
	if _fog_renderer:
		if current_overlay != "none": _fog_renderer.configure_gradient(current_overlay, intensity, 4, instant)
		elif instant: _fog_renderer.clear_fog()
		else: _fog_renderer.configure_gradient("none", intensity, 0, false)
	_fx.configure(FloodWeatherService.visual_primary(current_primary), intensity, _is_frost_theme, game_manager.grid_manager if game_manager else null, instant)
	_audio.apply(self, FloodWeatherService.visual_primary(current_primary), current_overlay, time_of_day, 0.65)
	if game_manager != null: MapFallbackHelper.refresh_shelters(game_manager)
	soil.refresh_temperature(game_manager.grid_manager if game_manager else null, current_primary, time_of_day, int(active_hazard.get("season_index", -1)))
	if game_manager != null and game_manager.hud != null and game_manager.hud.get("left_hint_toast") != null:
		game_manager.hud.get("left_hint_toast").notify_weather_seen(current_primary)
		if current_overlay != "none": game_manager.hud.get("left_hint_toast").notify_weather_seen(current_overlay)
	_update_lights();_sync_zombies_fog_visibility();queue_redraw()

func _exit_tree() -> void : _fx.cleanup();_audio.cleanup()
func has_active_fog() -> bool: return _fog_renderer != null and _fog_renderer.has_fog()
func get_fog_visibility_at(world_pos: Vector2) -> float: return _fog_renderer.get_visibility_at(world_pos) if _fog_renderer else 1.0
func is_pos_hidden_in_fog(world_pos: Vector2) -> bool: return _fog_renderer != null and _fog_renderer.is_pos_hidden(world_pos)
func get_active_hazard() -> Dictionary: return active_hazard
func get_cell_eco(row: int, col: int) -> Dictionary: return soil.get_cell_state(row, col)
func get_puddle_count() -> int: return soil.count_active_puddles()
func splash_puddle(row: int, col: int, wetness_val: float = 1.18) -> bool: return soil.splash_puddle(row, col, wetness_val, game_manager.grid_manager if game_manager else null)
func can_place_plant_eco(row: int, col: int, pd: PlantData) -> Dictionary: return soil.can_place_plant(row, col, pd, game_manager.grid_manager if game_manager else null)
func on_row_flame(row: int, star_level: int = 1, col: int = -1) -> Dictionary: return soil.on_row_flame(row, game_manager.grid_manager if game_manager else null, star_level, col, current_primary, time_of_day)
func trigger_gust_for_preview() -> void : _fx.trigger_gust_burst()
func activate_tailwind(duration: float, with_crit: bool = false, with_speed: bool = false) -> void :
	tailwind_timer = maxf(tailwind_timer, duration + WeatherTrinketHelper.get_tailwind_extra_duration())
	tailwind_crit_bonus = tailwind_crit_bonus or with_crit; tailwind_speed_bonus = tailwind_speed_bonus or with_speed
func has_tailwind_crit() -> bool: return tailwind_timer > 0.0 and tailwind_crit_bonus
func has_tailwind_speed() -> bool: return tailwind_timer > 0.0 and tailwind_speed_bonus
func add_chain_arc(pts: Array) -> void : _chain_arcs.append({"pts": pts, "timer": 0.38})
func get_sky_sun_interval_mult() -> float: return float(WeatherCatalog.get_primary_def(current_primary).get("sky_sun_mult", 1.0))
func shorten_phase_timer(ratio: float) -> void : _phase_timer *= clampf(ratio, 0.1, 1.0)
func get_zombie_speed_mult() -> float: return 1.12 if (FloodWeatherService.visual_primary(current_primary) == "rain" and _fx.is_gust_active()) else (1.06 if current_primary == "blizzard" else 1.0)
func get_projectile_wind_mult(is_heavy: bool = false) -> float:
	if tailwind_timer > 0.0: return 1.25
	var w: = float(WeatherCatalog.get_primary_def(current_primary).get("wind", 0.0))
	if w >= 0.45 and WeatherTrinketHelper.has_item("tailwind_vane"): return 1.12
	return 1.0 if is_heavy else clampf(1.0 - w * 0.25, 0.76, 1.0)

func get_weather_state() -> Dictionary:
	var has_next: = _phase_idx + 1 < _timeline.size()
	var nxt: Dictionary = _timeline[_phase_idx + 1] if has_next else {}
	var next_p: = str(nxt.get("primary", "")); var next_o: = str(nxt.get("overlay", "none"))
	return {
		"primary": current_primary, "overlay": current_overlay, "time_of_day": time_of_day, 
		"title": WeatherCatalog.format_weather_title(current_primary, current_overlay), "flood_plan": FloodWeatherService.get_plan(active_hazard),
		"wind": float(WeatherCatalog.get_primary_def(current_primary).get("wind", 0.0)), 
		"next_primary": next_p, "next_title": WeatherCatalog.format_weather_title(next_p, next_o) if has_next else "", 
		"seconds_to_next": _phase_timer if has_next else -1.0, 
		"ambient_temp": WeatherCatalog.get_ambient_temp(current_primary, time_of_day, int(active_hazard.get("season_index", -1))), 
	}

func dispel_fog(duration: float = 3.5, ignore_rain_penalty: bool = false) -> void :
	if not has_active_fog(): return
	var dur: = duration if (ignore_rain_penalty or not (current_primary in ["rain", "flood_rain", "thunderstorm"])) else duration * 0.8
	_fog_dispel_timer = maxf(_fog_dispel_timer, dur)
	if game_manager: FeedbackFX.spawn_floating_text(game_manager, Vector2(820, 150), "迷雾已驱散！", Color(0.55, 0.95, 1.0), 19, 60)

func _sync_zombies_fog_visibility() -> void :
	var tree: = get_tree()
	if tree == null: return
	for z in tree.get_nodes_in_group("zombies"):
		if is_instance_valid(z) and z.has_method("set_fog_visibility"):
			z.call("set_fog_visibility", get_fog_visibility_at(z.position))

func trigger_lightning_now(forced_pos: Vector2 = Vector2(-1.0, -1.0)) -> void :
	_pending_strike.clear();_lightning_count += 1
	_bolt_segments = WeatherStrikeHelper.build_lightning_strike(get_tree(), game_manager, soil, _lightning_count, forced_pos)
	_flash_alpha = 0.85
	var tw: = create_tween()
	tw.tween_property(self, "_flash_alpha", 0.18, 0.1);tw.tween_property(self, "_flash_alpha", 0.65, 0.07)
	tw.tween_property(self, "_flash_alpha", 0.0, 0.34);tw.tween_callback( func() -> void : _bolt_segments.clear())
	if game_manager: FeedbackFX.shake_node(game_manager, 5.5, 0.22)

func _begin_lightning_telegraph() -> void :
	var info: = WeatherStrikeHelper.select_lightning_target(get_tree(), game_manager)
	_pending_strike = {"pos": info["pos"], "kind": str(info["kind"]), "timer": 0.65, "max": 0.65}

func _process(delta: float) -> void :
	_tick_phase_timeline(delta)
	WeatherTrinketHelper.tick(delta)
	_cur_darkness = move_toward(_cur_darkness, _target_darkness, delta / 4.2)
	_cur_tint = _cur_tint.lerp(_target_tint, minf(1.0, delta * 1.4))
	if _tint_rect: _tint_rect.color = _cur_tint;_tint_rect.visible = _cur_tint.a > 0.01
	if _fog_renderer:
		if has_active_fog() and _fog_dispel_timer > 0.0:
			_fog_dispel_timer -= delta;_fog_alpha_mult = lerpf(_fog_alpha_mult, 0.06, minf(1.0, delta * 12.0))
		else:
			_fog_alpha_mult = lerpf(_fog_alpha_mult, 1.0, minf(1.0, delta * 2.2))
		_fog_renderer.tick(delta, _fog_alpha_mult);_sync_zombies_fog_visibility()
	_light_sample_timer -= delta
	if _light_sample_timer <= 0.0: _light_sample_timer = 0.1;_update_lights()
	if _blackout_rect and _blackout_mat:
		_blackout_rect.visible = _cur_darkness > 0.01 or _flash_alpha > 0.01
		_blackout_mat.set_shader_parameter("darkness", _cur_darkness)
		var mpos: = get_local_mouse_position()
		_blackout_mat.set_shader_parameter("cursor_light", _pack_light_vec4(mpos.x, mpos.y, 28.0, 148.0))
		_blackout_mat.set_shader_parameter("flash_alpha", _flash_alpha)
	if current_primary == "thunderstorm":
		if not _pending_strike.is_empty():
			_pending_strike["timer"] = float(_pending_strike["timer"]) - delta
			if float(_pending_strike["timer"]) <= 0.0:
				var p_pos: = _pending_strike["pos"] as Vector2
				trigger_lightning_now(p_pos)
		else:
			_lightning_timer -= delta
			if _lightning_timer <= 0.0:
				_lightning_timer = randf_range(3.8, 5.8) / maxf(0.85, intensity * 0.9)
				_begin_lightning_telegraph()
	elif current_primary == "hail":
		_hail_timer -= delta
		if _hail_timer <= 0.0: _hail_timer = 2.4;WeatherStrikeHelper.drop_hail_impact(get_tree(), game_manager, _fx)
	if tailwind_timer > 0.0:
		tailwind_timer = maxf(0.0, tailwind_timer - delta)
		if tailwind_timer <= 0.0: tailwind_crit_bonus = false; tailwind_speed_bonus = false
	for i in range(_chain_arcs.size() - 1, -1, -1):
		var arc: = _chain_arcs[i] as Dictionary
		arc["timer"] = float(arc["timer"]) - delta
		if float(arc["timer"]) <= 0.0: _chain_arcs.remove_at(i)
	if game_manager != null and game_manager.game_state == GameManager.GameState.PLAYING and game_manager.grid_manager:
		FloodWeatherService.tick_shallow_puddles(game_manager, soil, delta, current_primary)
		soil.tick(delta, current_primary, current_overlay, time_of_day, game_manager.grid_manager, game_manager, tailwind_timer > 0.0)
		_fx.update_ground_snapshot(soil.get_render_snapshot(game_manager.grid_manager, current_primary, time_of_day), delta)
	_audio.tick(delta);_fx.tick(delta, FloodWeatherService.visual_primary(current_primary), intensity, _is_frost_theme);queue_redraw()

func _tick_phase_timeline(delta: float) -> void :
	if _phase_idx + 1 >= _timeline.size() or game_manager == null or game_manager.game_state != GameManager.GameState.PLAYING: return
	_phase_timer -= delta * PowerCurseItemEffects.get_weather_tick_mult(RunData)
	if not _warned_next and _phase_timer <= 5.2:
		_warned_next = true
		var nxt: = _timeline[_phase_idx + 1] as Dictionary
		var title: = WeatherCatalog.format_weather_title(str(nxt["primary"]), str(nxt.get("overlay", "none")))
		if game_manager.hud and game_manager.hud.has_method("show_toast"):
			game_manager.hud.show_toast("5s后转为「%s」" % title, Color(0.74, 0.92, 1.0))
	if _phase_timer <= 0.0: _phase_idx += 1;_enter_phase(_phase_idx, false);trigger_phase_transition_bonus()

func trigger_phase_transition_bonus() -> void :
	if not WeatherTrinketHelper.has_item("barometer_dial"): return
	WeatherTrinketHelper.trigger_barometer_surge(8.0)
	if game_manager != null and game_manager.hud != null:
		var cards: Variant = game_manager.hud.get("plant_cards")
		if cards is Array:
			for c_v in (cards as Array):
				var c: = c_v as Node
				if c != null and is_instance_valid(c) and bool(c.get("is_on_cooldown")):
					c.set("cooldown_remaining", maxf(0.05, float(c.get("cooldown_remaining")) - 2.0))
		if game_manager.hud.has_method("show_toast"):
			game_manager.hud.show_toast("气压跃迁：速+15% / CD-2s / 血+12%", Color(0.52, 0.96, 1.0))
	if game_manager != null and game_manager.grid_manager != null:
		for pv in game_manager.grid_manager.get_all_plants():
			var p: = pv as Node
			if p == null or not is_instance_valid(p) or not bool(p.get("is_active")): continue
			p.set("eco_cold_exposure", 0.0)
			if p.has_method("heal_eco"): p.call("heal_eco", float(p.get("max_effective_health")) * 0.12)

func _update_lights() -> void :
	var res: = WeatherStrikeHelper.sample_lights(game_manager, MAX_LIGHTS)
	var packed: Array[Vector3] = res["packed"] as Array[Vector3]
	_cached_lights = packed.duplicate()
	if _fog_renderer: _fog_renderer.set_light_sources(res["fog_lights"] as Array[Vector3])
	if _blackout_mat:
		var cnt: = packed.size()
		var params: Array[Vector4] = []
		for lp: Vector3 in packed:
			params.append(_pack_light_vec4(lp.x, lp.y, maxf(14.0, lp.z * 0.28), maxf(24.0, lp.z)))
		while params.size() < MAX_LIGHTS:
			params.append(Vector4.ZERO)
		_blackout_mat.set_shader_parameter("light_count", cnt)
		_blackout_mat.set_shader_parameter("light_params", params)


static func _pack_light_vec4(x: float, y: float, r_in: float, r_out: float) -> Vector4:
	var r_in_sq: = r_in * r_in
	var span_sq: = maxf(1.0, r_out * r_out - r_in_sq)
	return Vector4(x, y, r_in_sq, 1.0 / span_sq)

func _draw() -> void :
	_fx.draw_weather(self, FloodWeatherService.visual_primary(current_primary), _flash_alpha, _bolt_segments, _cached_lights, _cur_darkness)
	EcoAuraHelper.draw_eco_fx(self, game_manager.grid_manager if game_manager else null, tailwind_timer, _chain_arcs)
	if not _pending_strike.is_empty():
		var spos: = _pending_strike["pos"] as Vector2
		var ratio: = clampf(float(_pending_strike["timer"]) / maxf(0.01, float(_pending_strike["max"])), 0.0, 1.0)
		var r: = lerpf(16.0, 46.0, ratio)
		var is_plant_warn: = str(_pending_strike.get("kind", "")) == "plant"
		var wcol: = Color(1.0, 0.8, 0.28, 0.85) if is_plant_warn else Color(0.45, 0.92, 1.0, 0.85)
		draw_circle(spos, r, Color(wcol.r, wcol.g, wcol.b, 0.16 * (1.0 - ratio * 0.5)))
		draw_arc(spos, r, 0.0, TAU, 24, wcol, 2.4)
		draw_arc(spos, maxf(6.0, r * 0.45), 0.0, TAU, 16, Color(1.0, 1.0, 1.0, 0.72), 1.6)
	if _bolt_segments.size() > 0 and _flash_alpha > 0.05:
		for seg in _bolt_segments:
			var arr: Array = seg
			for i in range(arr.size() - 1):
				draw_line(arr[i], arr[i + 1], Color(0.55, 0.85, 1.0, _flash_alpha * 0.55), 8.0)
				draw_line(arr[i], arr[i + 1], Color(0.96, 0.98, 1.0, _flash_alpha), 2.8)
