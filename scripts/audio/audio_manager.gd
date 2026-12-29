extends Node

## 全局音频管理器 (AudioManager) - 自动加载单例（禁止声明 class_name）
## BGM 与胜负乐段加载 assets/audio/bgm/ 原版 PvZ 音频素材；SFX 优先加载 assets/audio/sfx/，缺失时回退至 AudioSynth

const SFX_POOL_SIZE := 12; const SFX_COOLDOWN_MS := 45; const JINGLE_COOLDOWN_MS := 900
const AUDIO_EXTS: Array[String] = ["ogg", "wav", "mp3"]
const BGM_IDS: Array[String] = [
	"menu", "map", "act_1", "act_2", "act_3", "boss", "shop", "zombies_on_your_lawn",
	"mist_night", "frostbite_cave", "twilight_terror", "woody_tombstone",
	"world_rainforest", "world_rainforest_boss", "world_rainforest_dark",
	"world_baiguling", "world_pansidong", "world_chinese_garden", "world_west_boss",
	"world_backyard", "world_dragon_palace", "world_great_wall", "world_great_wall_pool",
	"world_huoyanshan", "world_japan", "world_leiyinsi", "world_niumogong", "world_pvz3",
]
const JINGLE_IDS: Array[String] = ["victory", "final_victory", "defeat"]
var bgm_volume: float = 0.72; var sfx_volume: float = 0.85; var is_muted: bool = false; var current_bgm_id: String = ""
var _bgm_players: Array[AudioStreamPlayer] = []; var _bgm_active_idx: int = 0; var _bgm_tween: Tween = null; var _duck_tween: Tween = null
var _sfx_players: Array[AudioStreamPlayer] = []; var _sfx_cursor: int = 0; var _jingle_player: AudioStreamPlayer = null
var _sfx_last_ms: Dictionary = {}; var _jingle_last_ms: Dictionary = {}; var _last_jingle_id: String = ""
var _sfx_path_cache: Dictionary = {}; var _bgm_path_cache: Dictionary = {}; var _stream_cache: Dictionary = {}
var _pending_bgm_after_jingle: String = ""
var layers: BgmLayerController = BgmLayerController.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	bgm_volume = SaveService.get_audio_bgm_volume()
	sfx_volume = SaveService.get_audio_sfx_volume()
	is_muted = SaveService.is_audio_muted()
	_build_players()
	_connect_event_bus()


func _exit_tree() -> void:
	if _bgm_tween != null and is_instance_valid(_bgm_tween): _bgm_tween.kill()
	if _duck_tween != null and is_instance_valid(_duck_tween): _duck_tween.kill()
	_bgm_tween = null; _duck_tween = null
	for bp: AudioStreamPlayer in _bgm_players:
		if is_instance_valid(bp): bp.stop(); bp.stream = null
	for sp: AudioStreamPlayer in _sfx_players:
		if is_instance_valid(sp): sp.stop(); sp.stream = null
	if _jingle_player != null and is_instance_valid(_jingle_player): _jingle_player.stop(); _jingle_player.stream = null
	_stream_cache.clear(); layers.cleanup()


func _build_players() -> void:
	for i: int in range(2):
		var bp := AudioStreamPlayer.new(); bp.name = "BgmPlayer_%d" % i; bp.process_mode = Node.PROCESS_MODE_ALWAYS; bp.volume_db = -80.0
		add_child(bp); _bgm_players.append(bp)
	for i: int in range(SFX_POOL_SIZE):
		var sp := AudioStreamPlayer.new(); sp.name = "SfxPlayer_%d" % i; sp.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(sp); _sfx_players.append(sp)
	_jingle_player = AudioStreamPlayer.new(); _jingle_player.name = "JinglePlayer"; _jingle_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_jingle_player.finished.connect(_on_jingle_finished)
	add_child(_jingle_player); layers.attach_to(self)


func is_jingle_playing() -> bool:
	return _jingle_player != null and is_instance_valid(_jingle_player) and _jingle_player.playing


func _on_jingle_finished() -> void:
	if _pending_bgm_after_jingle != "":
		var next_bgm := _pending_bgm_after_jingle
		_pending_bgm_after_jingle = ""
		play_bgm(next_bgm, 0.65, false)


func _connect_event_bus() -> void:
	var eb := get_node_or_null("/root/EventBus")
	if eb == null:
		return
	eb.plant_placed.connect(func(p: Node, _pos: Vector2i) -> void:
		var is_water := p != null and int(p.get("cell_terrain")) == TerrainRule.TerrainType.WATER
		play_sfx("plant_water" if is_water else "plant_place", 0.07, -2.0)
		var pd := p.get("plant_data") as PlantData if p != null else null
		if pd != null and pd.plant_id == "plantern":
			play_sfx("plantern_glow", 0.04, -2.0)
	)
	eb.sun_collected.connect(func(_amt: int) -> void: play_sfx("sun_collect", 0.08, -3.0))
	eb.zombie_reached_house.connect(func(_z: Node) -> void:
		var gm := get_tree().get_first_node_in_group("game_manager") if get_tree() != null else null
		if gm != null and bool(gm.get_meta("debug_god_mode", false)):
			return
		play_sfx("house_hit", 0.02, 0.0)
	)
	eb.zombie_died.connect(func(_z: Node) -> void: play_sfx("zombie_die", 0.10, -5.0))


func _linear_to_db_safe(linear: float, offset_db: float = 0.0) -> float:
	if is_muted or linear <= 0.005:
		return -80.0
	return clampf(linear_to_db(linear) + offset_db, -80.0, 6.0)


func resolve_sfx_source(sfx_id: String) -> String:
	if _sfx_path_cache.has(sfx_id):
		var cached: Array = _sfx_path_cache[sfx_id] as Array
		return "synth" if cached.is_empty() else ("external:" + str(cached[0]))
	var found: Array[String] = []
	for ext: String in AUDIO_EXTS:
		var p := "res://assets/audio/sfx/%s.%s" % [sfx_id, ext]
		if ResourceLoader.exists(p):
			found.append(p)
	for v: int in [1, 2, 3, 4, 5, 6]:
		for ext: String in AUDIO_EXTS:
			var vp := "res://assets/audio/sfx/%s_%d.%s" % [sfx_id, v, ext]
			if ResourceLoader.exists(vp):
				found.append(vp)
	_sfx_path_cache[sfx_id] = found
	return "synth" if found.is_empty() else ("external:" + found[0])


func get_all_bgm_ids() -> Array[String]: return BGM_IDS.duplicate()
func get_all_jingle_ids() -> Array[String]: return JINGLE_IDS.duplicate()
func get_all_bass_pairs() -> Dictionary: return BgmLayerController.BASS_PAIRS.duplicate()
func set_bgm_intensity(level: int, fade_sec: float = 0.75) -> void:
	layers.set_intensity(self, current_bgm_id, level, _bgm_players[_bgm_active_idx] if _bgm_players.size() >= 2 else null, bgm_volume, is_muted, fade_sec)
func set_ambient(amb_id: String, vol_db: float = -10.0, fade_sec: float = 0.55) -> void:
	layers.set_ambient(self, amb_id, vol_db, sfx_volume, is_muted, fade_sec)
func stop_ambient(fade_sec: float = 0.5) -> void: layers.stop_ambient(fade_sec)


func resolve_bgm_source(bgm_id: String) -> String:
	if _bgm_path_cache.has(bgm_id):
		var c := str(_bgm_path_cache[bgm_id])
		return "missing" if c == "" else ("external:" + c)
	var chosen := ""
	for ext: String in AUDIO_EXTS:
		var p := "res://assets/audio/bgm/%s.%s" % [bgm_id, ext]
		if ResourceLoader.exists(p):
			chosen = p
			break
	_bgm_path_cache[bgm_id] = chosen
	return "missing" if chosen == "" else ("external:" + chosen)


func _load_sfx_stream(sfx_id: String) -> AudioStream:
	resolve_sfx_source(sfx_id)
	var variants: Array = _sfx_path_cache.get(sfx_id, []) as Array
	if not variants.is_empty():
		var path := str(variants[randi() % variants.size()])
		return _load_cached_stream(path, false)
	return AudioSynth.get_sfx(sfx_id)


func _load_bgm_stream(bgm_id: String) -> AudioStream:
	var src := resolve_bgm_source(bgm_id)
	if src.begins_with("external:"):
		return _load_cached_stream(src.substr(9), true)
	var key := bgm_id if (bgm_id in BGM_IDS) else "menu"
	if key != bgm_id:
		src = resolve_bgm_source(key)
		if src.begins_with("external:"):
			return _load_cached_stream(src.substr(9), true)
	push_warning("AudioManager: missing BGM asset for '%s'" % bgm_id)
	return null


func _load_jingle_stream(jingle_id: String) -> AudioStream:
	var key := jingle_id if (jingle_id in JINGLE_IDS) else "victory"
	var src := resolve_bgm_source(key)
	if src.begins_with("external:"):
		return _load_cached_stream(src.substr(9), false)
	push_warning("AudioManager: missing Jingle asset for '%s'" % key)
	return null


func _load_cached_stream(path: String, as_loop: bool) -> AudioStream:
	var key := "%s:%s" % [path, str(as_loop)]
	if _stream_cache.has(key):
		return _stream_cache[key] as AudioStream
	var st := load(path) as AudioStream
	if st != null:
		if st is AudioStreamWAV:
			(st as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD if as_loop else AudioStreamWAV.LOOP_DISABLED
		elif "loop" in st:
			st.set("loop", as_loop)
	_stream_cache[key] = st
	return st


func play_sfx(sfx_id: String, pitch_jitter: float = 0.06, volume_db: float = 0.0) -> void:
	if _sfx_players.is_empty():
		return
	var now_ms := Time.get_ticks_msec()
	var prev_ms := int(_sfx_last_ms.get(sfx_id, -9999))
	if now_ms - prev_ms < SFX_COOLDOWN_MS:
		return
	_sfx_last_ms[sfx_id] = now_ms

	var p := _sfx_players[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_players.size()
	p.stream = _load_sfx_stream(sfx_id)
	p.volume_db = _linear_to_db_safe(sfx_volume, volume_db)
	p.pitch_scale = 1.0 + (randf_range(-pitch_jitter, pitch_jitter) if pitch_jitter > 0.0 else 0.0)
	if DisplayServer.get_name() != "headless": p.play()


func play_bgm(bgm_id: String, fade_sec: float = 0.45, keep_jingle: bool = false) -> void:
	if keep_jingle and is_jingle_playing():
		_pending_bgm_after_jingle = bgm_id
		return
	_pending_bgm_after_jingle = ""
	if _jingle_player != null and _jingle_player.playing:
		_jingle_player.stop()
	if _bgm_players.size() < 2:
		return
	var cur := _bgm_players[_bgm_active_idx]
	if current_bgm_id == bgm_id and cur.playing:
		return
	current_bgm_id = bgm_id
	layers.on_bgm_changed(bgm_id, fade_sec)

	var st := _load_bgm_stream(bgm_id)
	if st == null:
		return
	var next_idx := 1 - _bgm_active_idx
	var nxt := _bgm_players[next_idx]
	var target_db := _linear_to_db_safe(bgm_volume, -4.0)
	nxt.stream = st
	nxt.volume_db = -80.0 if fade_sec > 0.02 else target_db
	if DisplayServer.get_name() != "headless": nxt.play()

	if _bgm_tween != null and is_instance_valid(_bgm_tween):
		_bgm_tween.kill()
	if fade_sec <= 0.02:
		cur.stop()
		_bgm_active_idx = next_idx
		return
	_bgm_tween = create_tween().set_parallel(true)
	_bgm_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_bgm_tween.set_ignore_time_scale(true)
	_bgm_tween.tween_property(nxt, "volume_db", target_db, fade_sec)
	if cur.playing:
		_bgm_tween.tween_property(cur, "volume_db", -80.0, fade_sec)
	var old_player := cur
	_bgm_tween.chain().tween_callback(func() -> void:
		if is_instance_valid(old_player):
			old_player.stop()
	)
	_bgm_active_idx = next_idx


func play_jingle(jingle_id: String) -> void:
	if _jingle_player == null:
		return
	var now_ms := Time.get_ticks_msec()
	if _jingle_player.playing and _last_jingle_id == jingle_id and now_ms - int(_jingle_last_ms.get(jingle_id, -9999)) < 3000:
		return
	if now_ms - int(_jingle_last_ms.get(jingle_id, -9999)) < JINGLE_COOLDOWN_MS:
		return
	_jingle_last_ms[jingle_id] = now_ms
	_last_jingle_id = jingle_id
	_pending_bgm_after_jingle = ""

	var j_stream := _load_jingle_stream(jingle_id)
	if j_stream == null:
		return
	_jingle_player.stream = j_stream
	_jingle_player.volume_db = _linear_to_db_safe(bgm_volume * 0.75 + sfx_volume * 0.25, -1.0)
	_jingle_player.play()
	layers.on_bgm_changed(current_bgm_id, 0.28)

	var cur := _bgm_players[_bgm_active_idx]
	if cur.playing:
		if _bgm_tween != null and is_instance_valid(_bgm_tween):
			_bgm_tween.kill()
		_bgm_tween = create_tween()
		_bgm_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_bgm_tween.set_ignore_time_scale(true)
		_bgm_tween.tween_property(cur, "volume_db", -80.0, 0.28)
		_bgm_tween.tween_callback(func() -> void:
			if is_instance_valid(cur):
				cur.stop()
		)


func set_volumes(new_bgm: float, new_sfx: float, muted: bool) -> void:
	bgm_volume = clampf(new_bgm, 0.0, 1.0); sfx_volume = clampf(new_sfx, 0.0, 1.0); is_muted = muted
	SaveService.set_audio_settings(bgm_volume, sfx_volume, is_muted)
	layers.sync_volumes(bgm_volume, sfx_volume, is_muted, _bgm_players[_bgm_active_idx] if _bgm_players.size() >= 2 else null)
	for sp: AudioStreamPlayer in _sfx_players:
		if sp.playing: sp.volume_db = _linear_to_db_safe(sfx_volume, 0.0)


func duck_bgm(drop_db: float = -4.5, hold_sec: float = 0.16, recover_sec: float = 0.35) -> void:
	if is_muted or DisplayServer.get_name() == "headless" or _bgm_players.size() < 2: return
	var cur := _bgm_players[_bgm_active_idx]
	if cur == null or not is_instance_valid(cur) or not cur.playing: return
	if _duck_tween != null and is_instance_valid(_duck_tween): _duck_tween.kill()
	var base_db := _linear_to_db_safe(bgm_volume, -4.0)
	_duck_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ignore_time_scale(true)
	_duck_tween.tween_property(cur, "volume_db", clampf(base_db + drop_db, -80.0, 6.0), 0.04); _duck_tween.tween_interval(maxf(0.02, hold_sec)); _duck_tween.tween_property(cur, "volume_db", base_db, maxf(0.08, recover_sec))
