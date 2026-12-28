extends RefCounted
class_name BgmLayerController

## 动态 BGM 叠轨与环境音效控制器（配合 AudioManager 使用，严守 <=300 行与无 Autoload 直接引用）
## 负责 7 组 *_bass.ogg 旗帜/最终波同步加轨、环境循环声（如雨声）及世界主题 BGM 路由

const BASS_PAIRS := {
	"mist_night": "mist_night_bass",
	"twilight_terror": "twilight_terror_bass",
	"woody_tombstone": "woody_tombstone_bass",
	"world_rainforest": "world_rainforest_bass",
	"world_baiguling": "world_baiguling_bass",
	"world_pansidong": "world_pansidong_bass",
	"world_chinese_garden": "world_chinese_garden_bass",
}

const WORLD_BGM_IDS: Array[String] = [
	"mist_night", "frostbite_cave", "twilight_terror", "woody_tombstone",
	"world_rainforest", "world_rainforest_boss", "world_rainforest_dark",
	"world_baiguling", "world_pansidong", "world_chinese_garden", "world_west_boss",
	"world_backyard", "world_dragon_palace", "world_great_wall", "world_great_wall_pool",
	"world_huoyanshan", "world_japan", "world_leiyinsi", "world_niumogong", "world_pvz3",
]

const SPECIAL_PRESET_BGM := {
	"pansidong_cavern": "world_pansidong",
	"baiguling_ridge": "world_baiguling",
	"chinese_garden": "world_chinese_garden",
	"ice_lanes": "frostbite_cave",
	"frost_basin": "frostbite_cave",
	"frozen_lake": "frostbite_cave",
	"pool": "world_great_wall_pool",
	"pool_canal": "world_great_wall_pool",
	"lava_rift": "world_huoyanshan",
	"graves": "woody_tombstone",
	"cursed_crypt": "woody_tombstone",
	"scorch_roof": "twilight_terror",
	"roof": "world_great_wall",
}

const SPECIAL_PRESET_BOSS_BGM := {
	"pansidong_cavern": "world_west_boss",
	"baiguling_ridge": "world_west_boss",
	"scorch_roof": "boss",
	"roof": "boss",
	"graves": "twilight_terror",
	"cursed_crypt": "twilight_terror",
}

var bgm_intensity: int = 0
var active_bass_id: String = ""
var current_ambient_id: String = ""
var ambient_base_db: float = -10.0

var _bass_player: AudioStreamPlayer = null
var _ambient_player: AudioStreamPlayer = null
var _bass_tween: Tween = null
var _ambient_tween: Tween = null


func attach_to(owner: Node) -> void:
	if _bass_player == null:
		_bass_player = AudioStreamPlayer.new()
		_bass_player.name = "BgmBassPlayer"
		_bass_player.process_mode = Node.PROCESS_MODE_ALWAYS
		_bass_player.volume_db = -80.0
		owner.add_child(_bass_player)
	if _ambient_player == null:
		_ambient_player = AudioStreamPlayer.new()
		_ambient_player.name = "AmbientSfxPlayer"
		_ambient_player.process_mode = Node.PROCESS_MODE_ALWAYS
		_ambient_player.volume_db = -80.0
		owner.add_child(_ambient_player)


static func get_bass_id(bgm_id: String) -> String:
	if BASS_PAIRS.has(bgm_id):
		return str(BASS_PAIRS[bgm_id])
	if bgm_id != "" and not bgm_id.ends_with("_bass"):
		for ext in ["ogg", "wav", "mp3"]:
			if ResourceLoader.exists("res://assets/audio/bgm/%s_bass.%s" % [bgm_id, ext]):
				return "%s_bass" % bgm_id
	return ""


static func resolve_battle_bgm_id(theme: ThemeData, active_node: MapNode, current_act: int) -> String:
	var is_boss := active_node != null and active_node.node_type == MapNode.NodeType.BOSS
	var end_ov := EndingRouteCatalog.resolve_act_override(current_act, {})
	if end_ov.has("ending_route_id"):
		var end_bgm := str(end_ov.get("boss_bgm_id" if is_boss else "bgm_id", ""))
		if end_bgm != "":
			return end_bgm
	var preset := active_node.terrain_preset if active_node != null else ""
	if is_boss:
		if preset != "" and SPECIAL_PRESET_BOSS_BGM.has(preset):
			return str(SPECIAL_PRESET_BOSS_BGM[preset])
		if theme != null and theme.boss_bgm_id != "":
			return theme.boss_bgm_id
		return "boss"
	if preset != "" and SPECIAL_PRESET_BGM.has(preset):
		return str(SPECIAL_PRESET_BGM[preset])
	if theme != null and theme.bgm_id != "":
		return theme.bgm_id
	if active_node != null and active_node.time_of_day == "night":
		return "twilight_terror" if current_act >= 3 else "mist_night"
	return "act_%d" % clampi(current_act, 1, 3)


static func _db(linear: float, offset_db: float, muted: bool) -> float:
	if muted or linear <= 0.005:
		return -80.0
	return clampf(linear_to_db(linear) + offset_db, -80.0, 6.0)


func on_bgm_changed(_bgm_id: String, fade_sec: float) -> void:
	bgm_intensity = 0
	active_bass_id = ""
	if _bass_tween != null and is_instance_valid(_bass_tween):
		_bass_tween.kill()
		_bass_tween = null
	if _bass_player == null or not _bass_player.playing:
		return
	if fade_sec <= 0.02 or not _bass_player.is_inside_tree():
		_bass_player.stop()
		return
	_bass_tween = _create_tween(_bass_player)
	_bass_tween.tween_property(_bass_player, "volume_db", -80.0, fade_sec)
	_bass_tween.tween_callback(func() -> void:
		if is_instance_valid(_bass_player):
			_bass_player.stop()
	)


func set_intensity(owner: Node, bgm_id: String, level: int, base_player: AudioStreamPlayer, bgm_vol: float, muted: bool, fade_sec: float = 0.75) -> void:
	bgm_intensity = clampi(level, 0, 2)
	if _bass_tween != null and is_instance_valid(_bass_tween):
		_bass_tween.kill()
		_bass_tween = null
	if bgm_intensity <= 0:
		active_bass_id = ""
		if base_player != null and base_player.playing:
			base_player.volume_db = _db(bgm_vol, -4.0, muted)
		if _bass_player != null and _bass_player.playing:
			if fade_sec <= 0.02 or not _bass_player.is_inside_tree():
				_bass_player.stop()
			else:
				_bass_tween = _create_tween(_bass_player)
				_bass_tween.tween_property(_bass_player, "volume_db", -80.0, fade_sec)
				_bass_tween.tween_callback(func() -> void:
					if is_instance_valid(_bass_player):
						_bass_player.stop()
				)
		return

	var bass_id := get_bass_id(bgm_id)
	if bass_id == "" or owner == null or _bass_player == null:
		active_bass_id = ""
		if base_player != null and base_player.playing:
			var boost_off := -2.5 if bgm_intensity == 1 else -1.2
			base_player.volume_db = _db(bgm_vol, boost_off, muted)
		return

	var bass_st := owner.call("_load_bgm_stream", bass_id) as AudioStream
	if bass_st == null:
		active_bass_id = ""
		return
	active_bass_id = bass_id
	var target_db := _db(bgm_vol, -5.0 if bgm_intensity == 1 else -1.5, muted)
	if _bass_player.stream != bass_st or not _bass_player.playing:
		_bass_player.stream = bass_st
		_bass_player.volume_db = -80.0 if fade_sec > 0.02 else target_db
		if DisplayServer.get_name() != "headless":
			var sync_pos := 0.0
			if base_player != null and base_player.playing and bass_st.get_length() > 0.1:
				sync_pos = fposmod(base_player.get_playback_position(), bass_st.get_length())
			_bass_player.play(sync_pos)
	if fade_sec <= 0.02 or not _bass_player.is_inside_tree():
		_bass_player.volume_db = target_db
	else:
		_bass_tween = _create_tween(_bass_player)
		_bass_tween.tween_property(_bass_player, "volume_db", target_db, fade_sec)


func set_ambient(owner: Node, amb_id: String, vol_db: float, sfx_vol: float, muted: bool, fade_sec: float = 0.55) -> void:
	if amb_id == "":
		stop_ambient(fade_sec)
		return
	ambient_base_db = vol_db
	var target_db := _db(sfx_vol, vol_db, muted)
	if current_ambient_id == amb_id and _ambient_player != null and _ambient_player.stream != null:
		if fade_sec <= 0.02 or not _ambient_player.is_inside_tree():
			_ambient_player.volume_db = target_db
		else:
			if _ambient_tween != null and is_instance_valid(_ambient_tween):
				_ambient_tween.kill()
			_ambient_tween = _create_tween(_ambient_player)
			_ambient_tween.tween_property(_ambient_player, "volume_db", target_db, fade_sec)
		return

	var st := _load_ambient_stream(owner, amb_id)
	if st == null or _ambient_player == null:
		return
	current_ambient_id = amb_id
	if _ambient_tween != null and is_instance_valid(_ambient_tween):
		_ambient_tween.kill()
		_ambient_tween = null
	_ambient_player.stream = st
	_ambient_player.volume_db = -80.0 if fade_sec > 0.02 else target_db
	if DisplayServer.get_name() != "headless":
		_ambient_player.play()
	if fade_sec <= 0.02 or not _ambient_player.is_inside_tree():
		_ambient_player.volume_db = target_db
	else:
		_ambient_tween = _create_tween(_ambient_player)
		_ambient_tween.tween_property(_ambient_player, "volume_db", target_db, fade_sec)


func stop_ambient(fade_sec: float = 0.5) -> void:
	current_ambient_id = ""
	if _ambient_tween != null and is_instance_valid(_ambient_tween):
		_ambient_tween.kill()
		_ambient_tween = null
	if _ambient_player == null or not _ambient_player.playing:
		return
	if fade_sec <= 0.02 or not _ambient_player.is_inside_tree():
		_ambient_player.stop()
		return
	_ambient_tween = _create_tween(_ambient_player)
	_ambient_tween.tween_property(_ambient_player, "volume_db", -80.0, fade_sec)
	_ambient_tween.tween_callback(func() -> void:
		if is_instance_valid(_ambient_player):
			_ambient_player.stop()
	)


func sync_volumes(bgm_vol: float, sfx_vol: float, muted: bool, base_player: AudioStreamPlayer) -> void:
	if base_player != null and base_player.playing:
		var base_off := -4.0
		if active_bass_id == "" and bgm_intensity > 0:
			base_off = -2.5 if bgm_intensity == 1 else -1.2
		base_player.volume_db = _db(bgm_vol, base_off, muted)
	if _bass_player != null and _bass_player.playing and bgm_intensity > 0:
		_bass_player.volume_db = _db(bgm_vol, -5.0 if bgm_intensity == 1 else -1.5, muted)
	if _ambient_player != null and _ambient_player.playing and current_ambient_id != "":
		_ambient_player.volume_db = _db(sfx_vol, ambient_base_db, muted)


func cleanup() -> void:
	if _bass_tween != null and is_instance_valid(_bass_tween):
		_bass_tween.kill()
	if _ambient_tween != null and is_instance_valid(_ambient_tween):
		_ambient_tween.kill()
	_bass_tween = null
	_ambient_tween = null
	if _bass_player != null and is_instance_valid(_bass_player):
		_bass_player.stop()
		_bass_player.stream = null
	if _ambient_player != null and is_instance_valid(_ambient_player):
		_ambient_player.stop()
		_ambient_player.stream = null


func _load_ambient_stream(owner: Node, amb_id: String) -> AudioStream:
	if owner == null:
		return null
	for ext in ["ogg", "wav", "mp3"]:
		var path := "res://assets/audio/sfx/%s.%s" % [amb_id, ext]
		if ResourceLoader.exists(path):
			return owner.call("_load_cached_stream", path, true) as AudioStream
	return null


func _create_tween(host: Node) -> Tween:
	var tw := host.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_ignore_time_scale(true)
	return tw
