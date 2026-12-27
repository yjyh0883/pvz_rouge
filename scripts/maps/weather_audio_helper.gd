extends RefCounted
class_name WeatherAudioHelper

## 天气白噪音与环境音效分层控制器（零 Autoload 静态引用）
## 主音轨委托 AudioManager.set_ambient；副音轨负责暴雨/冰雹的风声叠层；雷暴期间定期触发远雷滚响

const AUDIO_EXTS: Array[String] = ["ogg", "wav", "mp3"]
const THUNDER_RUMBLE_ID: String = "weather_thunder_rumble"

var _sub_player: AudioStreamPlayer = null
var _sub_tween: Tween = null
var _sub_id: String = ""
var _sub_base_db: float = -12.0
var _primary_id: String = ""
var _current_weather: String = ""
var _thunder_cd: float = 4.5
var _stream_cache: Dictionary = {}
var _last_sfx_vol: float = -1.0
var _last_muted: bool = false


static func resolve_layers(primary: String, overlay: String, time_of_day: String) -> Dictionary:
	var is_night := time_of_day in ["night", "dusk"]
	var has_fog := overlay in ["haze_fog", "dense_fog"]
	match primary:
		"rain":
			return {"main": "weather_rain_loop", "main_db": -11.0, "sub": "", "sub_db": -80.0}
		"thunderstorm":
			return {"main": "weather_storm_loop", "main_db": -7.5, "sub": "weather_wind_loop", "sub_db": -13.5}
		"overcast":
			return {"main": "weather_wind_loop", "main_db": -16.5 if has_fog else -18.5, "sub": "", "sub_db": -80.0}
		"snow":
			return {"main": "weather_wind_loop", "main_db": -13.5, "sub": "", "sub_db": -80.0}
		"blizzard":
			return {"main": "weather_blizzard_loop", "main_db": -9.0, "sub": "", "sub_db": -80.0}
		"hail":
			return {"main": "weather_wind_loop", "main_db": -11.0, "sub": "weather_storm_loop", "sub_db": -16.5}
		"clear", "heatwave":
			if is_night:
				return {"main": "weather_night_loop", "main_db": -14.5, "sub": "", "sub_db": -80.0}
			if has_fog:
				return {"main": "weather_wind_loop", "main_db": -18.5, "sub": "", "sub_db": -80.0}
			return {"main": "", "main_db": -80.0, "sub": "", "sub_db": -80.0}
		_:
			if has_fog:
				return {"main": "weather_wind_loop", "main_db": -17.5, "sub": "", "sub_db": -80.0}
			return {"main": "", "main_db": -80.0, "sub": "", "sub_db": -80.0}


func apply(host: Node, primary: String, overlay: String, time_of_day: String, fade_sec: float = 0.65) -> void:
	_current_weather = primary
	var cfg := resolve_layers(primary, overlay, time_of_day)
	var main_id := str(cfg["main"])
	var main_db := float(cfg["main_db"])
	if main_id != "" and not _exists_sfx(main_id) and main_id.contains("rain"):
		main_id = "rain_loop"
	_primary_id = main_id
	if main_id != "" and _exists_sfx(main_id):
		Sfx.set_ambient(main_id, main_db, fade_sec)
	else:
		Sfx.stop_ambient(fade_sec)

	var sub_id := str(cfg["sub"])
	var sub_db := float(cfg["sub_db"])
	_apply_sub(host, sub_id, sub_db, fade_sec)
	if primary == "thunderstorm":
		_thunder_cd = minf(_thunder_cd, randf_range(2.5, 6.0))
	else:
		_thunder_cd = 6.0


func tick(delta: float) -> void:
	if _sub_player != null and is_instance_valid(_sub_player) and _sub_player.playing and _sub_id != "":
		var st := _read_audio_state()
		var sv := float(st["sfx_vol"])
		var mut := bool(st["muted"])
		if absf(sv - _last_sfx_vol) > 0.01 or mut != _last_muted:
			_last_sfx_vol = sv
			_last_muted = mut
			if _sub_tween == null or not is_instance_valid(_sub_tween) or not _sub_tween.is_running():
				_sub_player.volume_db = _to_db(sv, _sub_base_db, mut)
	if _current_weather != "thunderstorm":
		return
	_thunder_cd -= delta
	if _thunder_cd <= 0.0:
		_thunder_cd = randf_range(9.0, 15.5)
		Sfx.play(THUNDER_RUMBLE_ID, 0.08, -7.0)


func get_active_layers() -> Dictionary:
	return {"main": _primary_id, "sub": _sub_id, "weather": _current_weather}


func cleanup() -> void:
	_primary_id = ""
	_sub_id = ""
	_current_weather = ""
	if _sub_tween != null and is_instance_valid(_sub_tween):
		_sub_tween.kill()
	_sub_tween = null
	if _sub_player != null and is_instance_valid(_sub_player):
		_sub_player.stop()
		_sub_player.stream = null
		_sub_player.queue_free()
	_sub_player = null
	_stream_cache.clear()
	Sfx.stop_ambient(0.25)


func _apply_sub(host: Node, sub_id: String, sub_db: float, fade_sec: float) -> void:
	if sub_id == "" or not _exists_sfx(sub_id):
		_stop_sub(fade_sec)
		return
	if host == null or not is_instance_valid(host):
		return
	if _sub_player == null or not is_instance_valid(_sub_player):
		_sub_player = AudioStreamPlayer.new()
		_sub_player.name = "WeatherSubAmbientPlayer"
		_sub_player.process_mode = Node.PROCESS_MODE_ALWAYS
		_sub_player.volume_db = -80.0
		host.add_child(_sub_player)
	var st := _read_audio_state()
	_last_sfx_vol = float(st["sfx_vol"])
	_last_muted = bool(st["muted"])
	_sub_base_db = sub_db
	var target_db := _to_db(_last_sfx_vol, sub_db, _last_muted)
	if _sub_id == sub_id and _sub_player.stream != null:
		_fade_sub_to(host, target_db, fade_sec)
		return
	var stream := _load_loop(sub_id)
	if stream == null:
		return
	_sub_id = sub_id
	_sub_player.stream = stream
	_sub_player.volume_db = -80.0 if fade_sec > 0.02 else target_db
	if DisplayServer.get_name() != "headless":
		_sub_player.play()
	_fade_sub_to(host, target_db, fade_sec)


func _stop_sub(fade_sec: float) -> void:
	_sub_id = ""
	if _sub_tween != null and is_instance_valid(_sub_tween):
		_sub_tween.kill()
		_sub_tween = null
	if _sub_player == null or not is_instance_valid(_sub_player) or not _sub_player.playing:
		return
	if fade_sec <= 0.02 or not _sub_player.is_inside_tree():
		_sub_player.stop()
		return
	_sub_tween = _sub_player.create_tween()
	_sub_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_sub_tween.set_ignore_time_scale(true)
	_sub_tween.tween_property(_sub_player, "volume_db", -80.0, fade_sec)
	_sub_tween.tween_callback(func() -> void:
		if is_instance_valid(_sub_player):
			_sub_player.stop()
	)


func _fade_sub_to(host: Node, target_db: float, fade_sec: float) -> void:
	if _sub_tween != null and is_instance_valid(_sub_tween):
		_sub_tween.kill()
		_sub_tween = null
	if fade_sec <= 0.02 or not host.is_inside_tree():
		_sub_player.volume_db = target_db
		return
	_sub_tween = host.create_tween()
	_sub_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_sub_tween.set_ignore_time_scale(true)
	_sub_tween.tween_property(_sub_player, "volume_db", target_db, fade_sec)


func _load_loop(amb_id: String) -> AudioStream:
	if _stream_cache.has(amb_id):
		return _stream_cache[amb_id] as AudioStream
	for ext: String in AUDIO_EXTS:
		var path := "res://assets/audio/sfx/%s.%s" % [amb_id, ext]
		if ResourceLoader.exists(path):
			var st := load(path) as AudioStream
			if st != null:
				if st is AudioStreamWAV:
					(st as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
				elif "loop" in st:
					st.set("loop", true)
			_stream_cache[amb_id] = st
			return st
	return null


func _exists_sfx(sfx_id: String) -> bool:
	for ext: String in AUDIO_EXTS:
		if ResourceLoader.exists("res://assets/audio/sfx/%s.%s" % [sfx_id, ext]):
			return true
	return false


func _read_audio_state() -> Dictionary:
	var mgr := Sfx.get_manager()
	if mgr == null:
		return {"sfx_vol": 0.85, "muted": false}
	return {"sfx_vol": float(mgr.get("sfx_volume")), "muted": bool(mgr.get("is_muted"))}


static func _to_db(linear: float, offset_db: float, muted: bool) -> float:
	if muted or linear <= 0.005:
		return -80.0
	return clampf(linear_to_db(linear) + offset_db, -80.0, 6.0)
