extends Node

## 全局音频管理器 (AudioManager) - 自动加载单例（禁止声明 class_name）
## 优先加载 assets/audio/{bgm,sfx}/ 外部素材，缺失时无缝回退到内置零版权合成 AudioStreamWAV

const SFX_POOL_SIZE := 12
const SFX_COOLDOWN_MS := 45
const JINGLE_COOLDOWN_MS := 900
const AUDIO_EXTS: Array[String] = ["ogg", "wav", "mp3"]

var bgm_volume: float = 0.72
var sfx_volume: float = 0.85
var is_muted: bool = false
var current_bgm_id: String = ""

var _bgm_players: Array[AudioStreamPlayer] = []
var _bgm_active_idx: int = 0
var _bgm_tween: Tween = null
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0
var _jingle_player: AudioStreamPlayer = null

var _sfx_last_ms: Dictionary = {}
var _jingle_last_ms: Dictionary = {}
var _sfx_path_cache: Dictionary = {}
var _bgm_path_cache: Dictionary = {}
var _stream_cache: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	bgm_volume = SaveService.get_audio_bgm_volume()
	sfx_volume = SaveService.get_audio_sfx_volume()
	is_muted = SaveService.is_audio_muted()
	_build_players()
	_connect_event_bus()


func _build_players() -> void:
	for i: int in range(2):
		var bp := AudioStreamPlayer.new()
		bp.name = "BgmPlayer_%d" % i
		bp.process_mode = Node.PROCESS_MODE_ALWAYS
		bp.volume_db = -80.0
		add_child(bp)
		_bgm_players.append(bp)

	for i: int in range(SFX_POOL_SIZE):
		var sp := AudioStreamPlayer.new()
		sp.name = "SfxPlayer_%d" % i
		sp.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(sp)
		_sfx_players.append(sp)

	_jingle_player = AudioStreamPlayer.new()
	_jingle_player.name = "JinglePlayer"
	_jingle_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_jingle_player)


func _connect_event_bus() -> void:
	var eb := get_node_or_null("/root/EventBus")
	if eb == null:
		return
	eb.plant_placed.connect(func(_p: Node, _pos: Vector2i) -> void: play_sfx("plant_place", 0.07, -2.0))
	eb.sun_collected.connect(func(_amt: int) -> void: play_sfx("sun_collect", 0.08, -3.0))
	eb.wave_started.connect(func(_idx: int) -> void: play_sfx("wave_horn", 0.02, -2.0))
	eb.wave_cleared.connect(func(_idx: int) -> void: play_jingle("victory"))
	eb.zombie_reached_house.connect(func(_z: Node) -> void: play_sfx("house_hit", 0.02, 0.0))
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
	for v: int in [1, 2, 3]:
		for ext: String in AUDIO_EXTS:
			var vp := "res://assets/audio/sfx/%s_%d.%s" % [sfx_id, v, ext]
			if ResourceLoader.exists(vp):
				found.append(vp)
	_sfx_path_cache[sfx_id] = found
	return "synth" if found.is_empty() else ("external:" + found[0])


func resolve_bgm_source(bgm_id: String) -> String:
	if _bgm_path_cache.has(bgm_id):
		var c := str(_bgm_path_cache[bgm_id])
		return "synth" if c == "" else ("external:" + c)
	var chosen := ""
	for ext: String in AUDIO_EXTS:
		var p := "res://assets/audio/bgm/%s.%s" % [bgm_id, ext]
		if ResourceLoader.exists(p):
			chosen = p
			break
	_bgm_path_cache[bgm_id] = chosen
	return "synth" if chosen == "" else ("external:" + chosen)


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
	return AudioBgmSynth.get_bgm(bgm_id)


func _load_jingle_stream(jingle_id: String) -> AudioStream:
	var src := resolve_bgm_source(jingle_id)
	if src.begins_with("external:"):
		return _load_cached_stream(src.substr(9), false)
	return AudioBgmSynth.get_jingle(jingle_id)


func _load_cached_stream(path: String, as_loop: bool) -> AudioStream:
	var key := "%s:%s" % [path, str(as_loop)]
	if _stream_cache.has(key):
		return _stream_cache[key] as AudioStream
	var st := load(path) as AudioStream
	if st != null and as_loop:
		if st is AudioStreamWAV:
			(st as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
		elif "loop" in st:
			st.set("loop", true)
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
	p.play()


func play_bgm(bgm_id: String, fade_sec: float = 0.45) -> void:
	if _bgm_players.size() < 2:
		return
	var cur := _bgm_players[_bgm_active_idx]
	if current_bgm_id == bgm_id and cur.playing:
		return
	current_bgm_id = bgm_id

	var next_idx := 1 - _bgm_active_idx
	var nxt := _bgm_players[next_idx]
	var target_db := _linear_to_db_safe(bgm_volume, -4.0)
	nxt.stream = _load_bgm_stream(bgm_id)
	nxt.volume_db = -80.0 if fade_sec > 0.02 else target_db
	nxt.play()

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
	if now_ms - int(_jingle_last_ms.get(jingle_id, -9999)) < JINGLE_COOLDOWN_MS:
		return
	_jingle_last_ms[jingle_id] = now_ms

	_jingle_player.stream = _load_jingle_stream(jingle_id)
	_jingle_player.volume_db = _linear_to_db_safe(bgm_volume * 0.75 + sfx_volume * 0.25, -1.0)
	_jingle_player.play()

	var cur := _bgm_players[_bgm_active_idx]
	if cur.playing and not is_muted:
		var duck_tw := create_tween()
		duck_tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		duck_tw.set_ignore_time_scale(true)
		var base_db := _linear_to_db_safe(bgm_volume, -4.0)
		duck_tw.tween_property(cur, "volume_db", minf(base_db, base_db - 9.0), 0.12)
		duck_tw.tween_interval(1.2)
		duck_tw.tween_property(cur, "volume_db", _linear_to_db_safe(bgm_volume, -4.0), 0.45)


func set_volumes(new_bgm: float, new_sfx: float, muted: bool) -> void:
	bgm_volume = clampf(new_bgm, 0.0, 1.0)
	sfx_volume = clampf(new_sfx, 0.0, 1.0)
	is_muted = muted
	SaveService.set_audio_settings(bgm_volume, sfx_volume, is_muted)
	if _bgm_players.size() >= 2:
		var active := _bgm_players[_bgm_active_idx]
		if active.playing:
			active.volume_db = _linear_to_db_safe(bgm_volume, -4.0)
	for sp: AudioStreamPlayer in _sfx_players:
		if sp.playing:
			sp.volume_db = _linear_to_db_safe(sfx_volume, 0.0)
