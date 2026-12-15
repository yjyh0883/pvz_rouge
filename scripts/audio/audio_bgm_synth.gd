extends RefCounted
class_name AudioBgmSynth

## 零版权内置旋律合成器：生成无缝循环的背景音乐 (BGM) 与胜利/失败提示乐段

const BGM_IDS: Array[String] = ["menu", "map", "act_1", "act_2", "act_3", "boss", "shop"]
const JINGLE_IDS: Array[String] = ["victory", "defeat"]

static var _bgm_cache: Dictionary = {}
static var _jingle_cache: Dictionary = {}


static func get_all_bgm_ids() -> Array[String]:
	return BGM_IDS.duplicate()


static func get_all_jingle_ids() -> Array[String]:
	return JINGLE_IDS.duplicate()


static func get_bgm(bgm_id: String) -> AudioStreamWAV:
	var key := bgm_id if (bgm_id in BGM_IDS) else "menu"
	if _bgm_cache.has(key):
		return _bgm_cache[key] as AudioStreamWAV
	var wav := _build_bgm(key)
	_bgm_cache[key] = wav
	return wav


static func get_jingle(jingle_id: String) -> AudioStreamWAV:
	var key := jingle_id if (jingle_id in JINGLE_IDS) else "victory"
	if _jingle_cache.has(key):
		return _jingle_cache[key] as AudioStreamWAV
	var wav := _build_jingle(key)
	_jingle_cache[key] = wav
	return wav


static func _midi_hz(midi: int) -> float:
	return 440.0 * pow(2.0, float(midi - 69) / 12.0)


static func _add_note(buf: PackedFloat32Array, t0: float, dur: float, midi: int, amp: float, voice: String = "pluck") -> void:
	if midi <= 0:
		return
	var sr := AudioSynth.SAMPLE_RATE
	var i0 := clampi(int(t0 * float(sr)), 0, buf.size())
	var n := int(dur * float(sr))
	if n <= 1:
		return
	var freq := _midi_hz(midi)
	for k: int in range(n):
		var idx := (i0 + k) % buf.size()
		var u := float(k) / float(n)
		var env := minf(1.0, u / 0.05) * pow(1.0 - u, 1.55)
		var t := float(k) / float(sr)
		var ph := TAU * freq * t
		var s := 0.0
		match voice:
			"bass":
				s = sin(ph) * 0.78 + sin(ph * 2.0) * 0.16
			"bell":
				s = sin(ph) * 0.72 + sin(ph * 3.0) * 0.22 * pow(1.0 - u, 2.0)
			"pad":
				s = (sin(ph) * 0.65 + (2.0 * absf(2.0 * fposmod(freq * t, 1.0) - 1.0) - 1.0) * 0.25)
			_:
				s = sin(ph) * 0.70 + (2.0 * absf(2.0 * fposmod(freq * t, 1.0) - 1.0) - 1.0) * 0.24
		buf[idx] += s * env * amp


static func _build_pattern_loop(step_sec: float, bass_seq: Array, lead_seq: Array, lead_voice: String) -> AudioStreamWAV:
	var steps := maxi(bass_seq.size(), lead_seq.size())
	var total_sec := float(steps) * step_sec
	var buf := PackedFloat32Array()
	buf.resize(maxi(128, int(round(total_sec * float(AudioSynth.SAMPLE_RATE)))))
	for i: int in range(steps):
		var t0 := float(i) * step_sec
		if i < bass_seq.size():
			_add_note(buf, t0, step_sec * 1.15, int(bass_seq[i]), 0.28, "bass")
		if i < lead_seq.size():
			_add_note(buf, t0, step_sec * 0.92, int(lead_seq[i]), 0.26, lead_voice)
	return AudioSynth.make_wav(buf, true)


static func _build_bgm(bgm_id: String) -> AudioStreamWAV:
	match bgm_id:
		"act_1":
			return _build_pattern_loop(
				0.26,
				[48, 0, 55, 0, 45, 0, 52, 0, 41, 0, 48, 0, 43, 0, 50, 0],
				[72, 76, 79, 76, 72, 0, 74, 72, 69, 72, 76, 72, 74, 71, 67, 0],
				"pluck"
			)
		"act_2":
			return _build_pattern_loop(
				0.28,
				[50, 0, 57, 0, 46, 0, 53, 0, 48, 0, 55, 0, 45, 0, 52, 0],
				[74, 77, 81, 0, 82, 81, 77, 74, 72, 76, 79, 0, 77, 76, 72, 0],
				"bell"
			)
		"act_3":
			return _build_pattern_loop(
				0.25,
				[40, 0, 47, 43, 40, 0, 48, 47, 45, 0, 52, 48, 47, 0, 50, 47],
				[76, 0, 79, 76, 75, 76, 79, 0, 77, 76, 72, 0, 71, 72, 74, 0],
				"pad"
			)
		"boss":
			return _build_pattern_loop(
				0.19,
				[40, 40, 43, 40, 45, 40, 47, 45, 40, 40, 43, 40, 48, 47, 43, 42],
				[64, 67, 71, 76, 75, 71, 67, 64, 64, 68, 72, 76, 79, 76, 75, 71],
				"pad"
			)
		"shop":
			return _build_pattern_loop(
				0.32,
				[48, 0, 55, 0, 50, 0, 57, 0, 48, 0, 55, 0, 43, 0, 50, 0],
				[72, 0, 76, 79, 74, 0, 77, 76, 72, 74, 76, 0, 74, 72, 67, 0],
				"bell"
			)
		"map":
			return _build_pattern_loop(
				0.30,
				[48, 0, 55, 0, 45, 0, 52, 0, 43, 0, 50, 0, 48, 0, 55, 0],
				[67, 72, 74, 0, 76, 74, 72, 0, 71, 74, 76, 0, 79, 76, 72, 0],
				"pluck"
			)
		_:
			return _build_pattern_loop(
				0.28,
				[48, 0, 52, 55, 45, 0, 48, 52, 41, 0, 45, 48, 43, 0, 47, 50],
				[72, 0, 74, 76, 72, 0, 76, 79, 77, 76, 74, 72, 74, 0, 71, 0],
				"pluck"
			)


static func _build_jingle(jingle_id: String) -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(int(1.65 * float(AudioSynth.SAMPLE_RATE)))
	if jingle_id == "defeat":
		var notes := [64, 63, 62, 61]
		var times := [0.04, 0.36, 0.68, 1.00]
		var durs := [0.30, 0.30, 0.30, 0.60]
		for i: int in range(notes.size()):
			_add_note(buf, float(times[i]), float(durs[i]), int(notes[i]), 0.42, "pad")
			_add_note(buf, float(times[i]), float(durs[i]), int(notes[i]) - 12, 0.24, "bass")
	else:
		var notes := [60, 64, 67, 72, 76]
		var times := [0.02, 0.14, 0.26, 0.38, 0.56]
		var durs := [0.16, 0.16, 0.16, 0.24, 0.85]
		for i: int in range(notes.size()):
			_add_note(buf, float(times[i]), float(durs[i]), int(notes[i]), 0.36, "bell")
		_add_note(buf, 0.56, 0.85, 60, 0.25, "bass")
		_add_note(buf, 0.56, 0.85, 67, 0.22, "pluck")
	return AudioSynth.make_wav(buf, false)
