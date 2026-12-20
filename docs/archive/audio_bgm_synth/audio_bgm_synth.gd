extends RefCounted
class_name AudioBgmSynth

## 零版权 4 声道蓝白机 (NES 2A03) 芯片音乐合成器：参考原版 PvZ 配乐重置全套无缝循环 BGM 与胜负乐段

const ScoresCore := preload("res://scripts/audio/audio_bgm_scores_core.gd")
const ScoresActs := preload("res://scripts/audio/audio_bgm_scores_acts.gd")

const BGM_IDS: Array[String] = ["menu", "map", "act_1", "act_2", "act_3", "boss", "shop"]
const JINGLE_IDS: Array[String] = ["victory", "defeat"]
const SR := AudioSynth.SAMPLE_RATE

static var _bgm_cache: Dictionary = {}
static var _jingle_cache: Dictionary = {}
static var _midi_hz_lut: PackedFloat32Array = PackedFloat32Array()


static func get_all_bgm_ids() -> Array[String]:
	return BGM_IDS.duplicate()


static func get_all_jingle_ids() -> Array[String]:
	return JINGLE_IDS.duplicate()


static func get_bgm(bgm_id: String) -> AudioStreamWAV:
	var key := bgm_id if (bgm_id in BGM_IDS) else "menu"
	if _bgm_cache.has(key):
		return _bgm_cache[key] as AudioStreamWAV
	var spec := _lookup_bgm_spec(key)
	var wav := _render_track(spec, true)
	_bgm_cache[key] = wav
	return wav


static func get_jingle(jingle_id: String) -> AudioStreamWAV:
	var key := jingle_id if (jingle_id in JINGLE_IDS) else "victory"
	if _jingle_cache.has(key):
		return _jingle_cache[key] as AudioStreamWAV
	var spec := ScoresCore.get_jingle_spec(key)
	var wav := _render_track(spec, false)
	_jingle_cache[key] = wav
	return wav


static func _lookup_bgm_spec(bgm_id: String) -> Dictionary:
	if bgm_id in ["menu", "map", "act_1", "shop"]:
		return ScoresCore.get_bgm_spec(bgm_id)
	return ScoresActs.get_bgm_spec(bgm_id)


static func _midi_hz(midi: int) -> float:
	if _midi_hz_lut.is_empty():
		_midi_hz_lut.resize(128)
		for m: int in range(128):
			_midi_hz_lut[m] = 440.0 * pow(2.0, float(m - 69) / 12.0)
	return _midi_hz_lut[clampi(midi, 0, 127)]


static func _add_pulse(buf: PackedFloat32Array, t0: float, dur: float, midi: int, amp: float, duty: float, loop: bool, vibrato: bool = false) -> void:
	if midi <= 0 or dur <= 0.002 or amp <= 0.0:
		return
	var buf_len := buf.size()
	var i0 := int(t0 * float(SR))
	var n := int(dur * float(SR))
	if n <= 2:
		return
	var base_inc := _midi_hz(midi) / float(SR)
	var vib_start := int(0.14 * float(SR))
	var vib_step := TAU * 5.5 / float(SR)
	var vib_ph := 0.0
	var use_vib := vibrato and dur >= 0.36
	var atk_n := maxi(1, int(0.006 * float(SR)))
	var rel_n := maxi(1, int(0.008 * float(SR)))
	var inv_n := 1.0 / float(n)
	var ph := 0.0
	for k: int in range(n):
		var idx := (i0 + k) % buf_len if loop else (i0 + k)
		if idx < 0 or idx >= buf_len:
			if loop: idx = posmod(idx, buf_len)
			else: break
		var inc := base_inc
		if use_vib and k > vib_start:
			vib_ph += vib_step
			inc *= 1.0 + 0.007 * sin(vib_ph)
		ph += inc
		if ph >= 1.0: ph -= float(int(ph))
		var env := 1.0 - 0.55 * float(k) * inv_n
		if k < atk_n: env *= float(k) / float(atk_n)
		elif n - k <= rel_n: env *= float(n - k) / float(rel_n)
		buf[idx] += (1.0 if ph < duty else -1.0) * env * amp


static func _add_arp(buf: PackedFloat32Array, t0: float, dur: float, pitch_data: Variant, amp: float, duty: float, loop: bool) -> void:
	if not (pitch_data is Array):
		_add_pulse(buf, t0, dur, int(pitch_data), amp, duty, loop, false)
		return
	var notes: Array = pitch_data as Array
	if notes.is_empty():
		return
	if notes.size() == 1:
		_add_pulse(buf, t0, dur, int(notes[0]), amp, duty, loop, false)
		return
	var buf_len := buf.size()
	var i0 := int(t0 * float(SR))
	var n := int(dur * float(SR))
	if n <= 2:
		return
	var step_samples := maxi(64, int(0.036 * float(SR)))
	var atk_n := maxi(1, int(0.004 * float(SR)))
	var rel_n := maxi(1, int(0.007 * float(SR)))
	var inv_n := 1.0 / float(n)
	var note_count := notes.size()
	var incs := PackedFloat32Array()
	incs.resize(note_count)
	for j: int in range(note_count):
		incs[j] = _midi_hz(int(notes[j])) / float(SR)
	var ph := 0.0
	for k: int in range(n):
		var idx := (i0 + k) % buf_len if loop else (i0 + k)
		if idx < 0 or idx >= buf_len:
			if loop: idx = posmod(idx, buf_len)
			else: break
		ph += incs[(k / step_samples) % note_count]
		if ph >= 1.0: ph -= float(int(ph))
		var env := 1.0 - 0.45 * float(k) * inv_n
		if k < atk_n: env *= float(k) / float(atk_n)
		elif n - k <= rel_n: env *= float(n - k) / float(rel_n)
		buf[idx] += (1.0 if ph < duty else -1.0) * env * amp


static func _add_tri(buf: PackedFloat32Array, t0: float, dur: float, midi: int, amp: float, loop: bool) -> void:
	if midi <= 0 or dur <= 0.002 or amp <= 0.0:
		return
	var buf_len := buf.size()
	var i0 := int(t0 * float(SR))
	var n := int(dur * float(SR))
	if n <= 2:
		return
	var inc := _midi_hz(midi) / float(SR)
	var atk_n := maxi(1, int(0.003 * float(SR)))
	var rel_n := maxi(1, int(0.010 * float(SR)))
	var ph := 0.0
	for k: int in range(n):
		var idx := (i0 + k) % buf_len if loop else (i0 + k)
		if idx < 0 or idx >= buf_len:
			if loop: idx = posmod(idx, buf_len)
			else: break
		ph += inc
		if ph >= 1.0: ph -= float(int(ph))
		var t := (4.0 * ph - 1.0) if ph < 0.5 else (3.0 - 4.0 * ph)
		t = floorf(t * 7.5 + 0.5) / 7.5
		var env := 1.0
		if k < atk_n: env = float(k) / float(atk_n)
		elif n - k <= rel_n: env = float(n - k) / float(rel_n)
		buf[idx] += t * env * amp


static func _add_drum(buf: PackedFloat32Array, t0: float, kind: String, amp: float, loop: bool) -> void:
	if amp <= 0.0:
		return
	if kind == "B": _add_drum(buf, t0, "K", amp, loop); _add_drum(buf, t0, "H", amp, loop); return
	if kind == "X": _add_drum(buf, t0, "S", amp, loop); _add_drum(buf, t0, "H", amp, loop); return
	if kind == "C": _add_drum(buf, t0, "K", amp, loop); _add_drum(buf, t0, "O", amp, loop); return
	if kind == "R": _add_drum(buf, t0, "T", amp, loop); _add_drum(buf, t0, "H", amp, loop); return
	var dur := 0.075; var gain := 0.34
	if kind == "S": dur = 0.095; gain = 0.26
	elif kind == "H": dur = 0.028; gain = 0.14
	elif kind == "O": dur = 0.110; gain = 0.18
	elif kind == "T": dur = 0.040; gain = 0.19
	else: kind = "K"
	var buf_len := buf.size(); var i0 := int(t0 * float(SR)); var n := int(dur * float(SR))
	if n <= 2: return
	var inv_n := 1.0 / float(n); var ph := 0.0; var lfsr := 0x1357246B; var lp := 0.0; var prev_n := 0.0
	var total_amp := gain * amp
	for k: int in range(n):
		var idx := (i0 + k) % buf_len if loop else (i0 + k)
		if idx < 0 or idx >= buf_len:
			if loop: idx = posmod(idx, buf_len)
			else: break
		var u := float(k) * inv_n
		var env := (1.0 - u) * (1.0 - u)
		var w := 0.0
		if kind == "K":
			ph += lerpf(170.0, 44.0, sqrt(u)) / float(SR)
			if ph >= 1.0: ph -= float(int(ph))
			w = (4.0 * ph - 1.0) if ph < 0.5 else (3.0 - 4.0 * ph)
		elif kind == "T":
			ph += lerpf(740.0, 520.0, u) / float(SR)
			if ph >= 1.0: ph -= float(int(ph))
			w = 1.0 if ph < 0.5 else -1.0
		else:
			lfsr = (lfsr * 1664525 + 1013904223) & 0x7FFFFFFF
			var rnd := float((lfsr >> 16) & 0x7FFF) / 16383.5 - 1.0
			if kind == "S":
				lp = lerpf(lp, rnd, 0.55)
				ph += lerpf(190.0, 110.0, u) / float(SR)
				if ph >= 1.0: ph -= float(int(ph))
				w = lp * 0.72 + (1.0 if ph < 0.5 else -1.0) * 0.38 * (1.0 - u)
			else:
				w = clampf((rnd - prev_n * 0.65) * 0.75, -1.0, 1.0)
				prev_n = rnd
		buf[idx] += w * env * total_amp


static func _render_track(spec: Dictionary, loop: bool) -> AudioStreamWAV:
	var step_sec := float(spec.get("step_sec", 0.13))
	var steps := maxi(8, int(spec.get("steps", 128)))
	var total_sec := float(steps) * step_sec
	var buf := PackedFloat32Array()
	buf.resize(maxi(128, int(round(total_sec * float(SR)))))

	var lead_duty := float(spec.get("lead_duty", 0.25))
	var harm_duty := float(spec.get("harm_duty", 0.125))
	var lead_amp := float(spec.get("lead_amp", 0.24))
	var harm_amp := float(spec.get("harm_amp", 0.15))
	var bass_amp := float(spec.get("bass_amp", 0.34))
	var drum_amp := float(spec.get("drum_amp", 0.85))
	var vib := bool(spec.get("vibrato", true))

	for ev_v: Variant in (spec.get("lead", []) as Array):
		var ev: Array = ev_v as Array
		if ev.size() < 3: continue
		var vel := float(ev[3]) if ev.size() >= 4 else 1.0
		_add_pulse(buf, float(ev[0]) * step_sec, float(ev[1]) * step_sec * 0.92, int(ev[2]), lead_amp * vel, lead_duty, loop, vib)

	for ev_v: Variant in (spec.get("harm", []) as Array):
		var ev: Array = ev_v as Array
		if ev.size() < 3: continue
		var vel := float(ev[3]) if ev.size() >= 4 else 1.0
		_add_arp(buf, float(ev[0]) * step_sec, float(ev[1]) * step_sec * 0.88, ev[2], harm_amp * vel, harm_duty, loop)

	for ev_v: Variant in (spec.get("bass", []) as Array):
		var ev: Array = ev_v as Array
		if ev.size() < 3: continue
		var vel := float(ev[3]) if ev.size() >= 4 else 1.0
		_add_tri(buf, float(ev[0]) * step_sec, float(ev[1]) * step_sec * 0.92, int(ev[2]), bass_amp * vel, loop)

	var raw_drums := str(spec.get("drums", "")).replace("|", "").replace(" ", "")
	if not raw_drums.is_empty():
		var d_len := raw_drums.length()
		var d_limit := steps if loop else mini(steps, d_len)
		for s: int in range(d_limit):
			var ch := raw_drums[s % d_len]
			if ch != ".":
				_add_drum(buf, float(s) * step_sec, ch, drum_amp, loop)

	_polish_master(buf, loop)
	return AudioSynth.make_wav(buf, loop)


static func _polish_master(buf: PackedFloat32Array, loop: bool) -> void:
	var n := buf.size()
	if n <= 0:
		return
	var prev := 0.0
	if loop:
		var warm := mini(64, n)
		for i: int in range(n - warm, n):
			prev = lerpf(prev, buf[i], 0.56)
	var peak := 0.0
	for i: int in range(n):
		prev = lerpf(prev, buf[i], 0.56)
		var v := prev / (1.0 + absf(prev) * 0.25)
		buf[i] = v
		var av := absf(v)
		if av > peak:
			peak = av
	if peak > 0.001:
		var scale := 0.86 / maxf(peak, 0.45)
		if not is_equal_approx(scale, 1.0):
			for i: int in range(n):
				buf[i] *= scale
