extends RefCounted
class_name Sfx

## 音频门面工具（供任意脚本与 RefCounted 辅助器安全调用 AudioManager，不直接引用 Autoload）


static func get_manager() -> Node:
	var ml := Engine.get_main_loop()
	if ml is SceneTree:
		return (ml as SceneTree).root.get_node_or_null("AudioManager")
	return null


static func play(sfx_id: String, pitch_jitter: float = 0.06, volume_db: float = 0.0) -> void:
	var mgr := get_manager()
	if mgr != null and mgr.has_method("play_sfx"):
		mgr.call("play_sfx", sfx_id, pitch_jitter, volume_db)


static func bgm(bgm_id: String, fade_sec: float = 0.45, keep_jingle: bool = false) -> void:
	var mgr := get_manager()
	if mgr != null and mgr.has_method("play_bgm"):
		mgr.call("play_bgm", bgm_id, fade_sec, keep_jingle)


static func is_jingle_playing() -> bool:
	var mgr := get_manager()
	return bool(mgr.call("is_jingle_playing")) if (mgr != null and mgr.has_method("is_jingle_playing")) else false


static func jingle(jingle_id: String) -> void:
	var mgr := get_manager()
	if mgr != null and mgr.has_method("play_jingle"):
		mgr.call("play_jingle", jingle_id)


static func set_volumes(bgm_vol: float, sfx_vol: float, muted: bool) -> void:
	var mgr := get_manager()
	if mgr != null and mgr.has_method("set_volumes"):
		mgr.call("set_volumes", bgm_vol, sfx_vol, muted)


static func set_bgm_intensity(level: int, fade_sec: float = 0.75) -> void:
	var mgr := get_manager()
	if mgr != null and mgr.has_method("set_bgm_intensity"):
		mgr.call("set_bgm_intensity", level, fade_sec)


static func set_ambient(amb_id: String, vol_db: float = -10.0, fade_sec: float = 0.55) -> void:
	var mgr := get_manager()
	if mgr != null and mgr.has_method("set_ambient"):
		mgr.call("set_ambient", amb_id, vol_db, fade_sec)


static func stop_ambient(fade_sec: float = 0.5) -> void:
	var mgr := get_manager()
	if mgr != null and mgr.has_method("stop_ambient"):
		mgr.call("stop_ambient", fade_sec)


static func duck_bgm(drop_db: float = -4.5, hold_sec: float = 0.16, recover_sec: float = 0.35) -> void:
	var mgr := get_manager()
	if mgr != null and mgr.has_method("duck_bgm"):
		mgr.call("duck_bgm", drop_db, hold_sec, recover_sec)
