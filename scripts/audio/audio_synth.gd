extends RefCounted
class_name AudioSynth

## 零版权内置音效合成器（AudioStreamWAV 16-bit PCM，用作外部音频缺失时的安全回退）

const SAMPLE_RATE := 22050
static var _sfx_cache: Dictionary = {}

const SFX_IDS: Array[String] = [
	"plant_place", "shovel_dig", "glove_pick", "glove_drop",
	"shoot_pea", "shoot_ice", "shoot_spore", "cherry_boom", "jalapeno_flame", "ice_freeze", "spike_stab", "imitater_morph",
	"hit_flesh", "hit_plastic", "hit_metal", "hit_paper", "hit_ice", "armor_break", "newspaper_rip",
	"zombie_chomp", "zombie_groan", "lifeguard_whistle", "zombie_die", "zombie_ash", "yeti_alert", "yeti_flee", "mower_start", "house_hit",
	"sun_collect", "gold_drop", "gold_collect", "ui_click", "ui_error", "shop_buy", "shop_reroll",
	"card_ready", "level_up", "relic_gain", "stamp_hit", "wave_horn", "bullet_time_on", "bullet_time_off", "focus_fire",
	"boss_telegraph_rise", "boss_impact_heavy", "boss_ground_crack", "boss_phase_roar", "boss_penalty_sting", "boss_parry_clang",
]


static func get_all_sfx_ids() -> Array[String]:
	return SFX_IDS.duplicate()


static func make_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var n := samples.size()
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i: int in range(n):
		var v := clampf(samples[i], -1.0, 1.0)
		var iv := clampi(int(round(v * 32767.0)), -32768, 32767)
		if iv < 0:
			iv += 65536
		bytes[i * 2] = iv & 0xFF
		bytes[i * 2 + 1] = (iv >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	if loop and n > 0:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = n
	return wav


static func get_sfx(sfx_id: String) -> AudioStreamWAV:
	var key := sfx_id if (sfx_id in SFX_IDS) else "ui_click"
	if _sfx_cache.has(key):
		return _sfx_cache[key] as AudioStreamWAV
	var wav := _build_sfx(key)
	_sfx_cache[key] = wav
	return wav


static func _mix_tone(buf: PackedFloat32Array, t0: float, dur: float, f0: float, f1: float, amp: float, shape: String = "sine") -> void:
	var i0 := clampi(int(t0 * float(SAMPLE_RATE)), 0, buf.size())
	var n := int(dur * float(SAMPLE_RATE))
	if n <= 1:
		return
	var phase := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = int(f0 * 31.0 + dur * 997.0)
	var lp := 0.0
	for k: int in range(n):
		var idx := i0 + k
		if idx >= buf.size():
			break
		var u := float(k) / float(n)
		var freq := lerpf(f0, f1, u)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := minf(1.0, u / 0.08) * pow(1.0 - u, 1.45)
		var w := 0.0
		match shape:
			"tri":
				w = 2.0 * absf(2.0 * fposmod(phase / TAU, 1.0) - 1.0) - 1.0
			"soft_sq":
				w = tanh(sin(phase) * 2.2)
			"noise":
				lp = lerpf(lp, rng.randf_range(-1.0, 1.0), clampf(freq / 6000.0, 0.05, 0.95))
				w = lp
			_:
				w = sin(phase)
		buf[idx] += w * env * amp


static func _alloc(sec: float) -> PackedFloat32Array:
	var arr := PackedFloat32Array()
	arr.resize(maxi(64, int(sec * float(SAMPLE_RATE))))
	return arr


static func _build_sfx(sfx_id: String) -> AudioStreamWAV:
	var b: PackedFloat32Array
	match sfx_id:
		"plant_place":
			b = _alloc(0.16); _mix_tone(b, 0.0, 0.11, 220.0, 110.0, 0.55, "tri"); _mix_tone(b, 0.01, 0.10, 1400.0, 600.0, 0.25, "noise"); _mix_tone(b, 0.04, 0.09, 340.0, 520.0, 0.30, "sine")
		"shovel_dig":
			b = _alloc(0.18); _mix_tone(b, 0.0, 0.14, 2200.0, 750.0, 0.42, "noise"); _mix_tone(b, 0.02, 0.12, 320.0, 140.0, 0.42, "tri")
		"glove_pick":
			b = _alloc(0.14); _mix_tone(b, 0.0, 0.11, 320.0, 640.0, 0.44, "sine"); _mix_tone(b, 0.02, 0.07, 900.0, 1500.0, 0.15, "noise")
		"glove_drop":
			b = _alloc(0.16); _mix_tone(b, 0.0, 0.12, 520.0, 210.0, 0.48, "tri"); _mix_tone(b, 0.05, 0.09, 240.0, 310.0, 0.25, "sine")
		"shoot_pea":
			b = _alloc(0.11); _mix_tone(b, 0.0, 0.09, 620.0, 220.0, 0.50, "sine"); _mix_tone(b, 0.0, 0.06, 1200.0, 500.0, 0.16, "tri")
		"shoot_ice":
			b = _alloc(0.13); _mix_tone(b, 0.0, 0.11, 980.0, 460.0, 0.42, "sine"); _mix_tone(b, 0.01, 0.10, 2600.0, 1600.0, 0.20, "tri")
		"shoot_spore":
			b = _alloc(0.10); _mix_tone(b, 0.0, 0.08, 420.0, 190.0, 0.45, "sine"); _mix_tone(b, 0.0, 0.05, 1100.0, 650.0, 0.18, "noise")
		"cherry_boom":
			b = _alloc(0.55); _mix_tone(b, 0.0, 0.48, 180.0, 38.0, 0.72, "tri"); _mix_tone(b, 0.0, 0.50, 950.0, 180.0, 0.62, "noise")
		"jalapeno_flame":
			b = _alloc(0.50); _mix_tone(b, 0.0, 0.46, 3200.0, 420.0, 0.58, "noise"); _mix_tone(b, 0.0, 0.36, 280.0, 85.0, 0.45, "soft_sq")
		"ice_freeze":
			b = _alloc(0.45); _mix_tone(b, 0.0, 0.35, 1600.0, 920.0, 0.36, "sine"); _mix_tone(b, 0.04, 0.36, 2400.0, 1240.0, 0.28, "tri"); _mix_tone(b, 0.0, 0.22, 4200.0, 2200.0, 0.24, "noise")
		"spike_stab":
			b = _alloc(0.12); _mix_tone(b, 0.0, 0.08, 920.0, 340.0, 0.38, "tri"); _mix_tone(b, 0.0, 0.07, 2400.0, 900.0, 0.24, "noise")
		"imitater_morph":
			b = _alloc(0.32); _mix_tone(b, 0.0, 0.14, 360.0, 720.0, 0.38, "sine"); _mix_tone(b, 0.10, 0.20, 540.0, 1080.0, 0.36, "tri")
		"hit_flesh":
			b = _alloc(0.10); _mix_tone(b, 0.0, 0.08, 280.0, 95.0, 0.52, "tri"); _mix_tone(b, 0.0, 0.06, 1350.0, 520.0, 0.24, "noise")
		"hit_plastic":
			b = _alloc(0.11); _mix_tone(b, 0.0, 0.09, 480.0, 340.0, 0.46, "soft_sq"); _mix_tone(b, 0.0, 0.05, 1800.0, 950.0, 0.18, "tri")
		"hit_metal":
			b = _alloc(0.15); _mix_tone(b, 0.0, 0.14, 1320.0, 1260.0, 0.42, "sine"); _mix_tone(b, 0.0, 0.12, 1980.0, 1910.0, 0.28, "sine")
		"hit_paper":
			b = _alloc(0.10); _mix_tone(b, 0.0, 0.08, 3400.0, 1400.0, 0.45, "noise"); _mix_tone(b, 0.0, 0.05, 520.0, 300.0, 0.18, "tri")
		"hit_ice":
			b = _alloc(0.14); _mix_tone(b, 0.0, 0.12, 1840.0, 1120.0, 0.38, "sine"); _mix_tone(b, 0.01, 0.10, 3600.0, 2100.0, 0.22, "noise")
		"armor_break":
			b = _alloc(0.24); _mix_tone(b, 0.0, 0.18, 920.0, 260.0, 0.48, "soft_sq"); _mix_tone(b, 0.02, 0.18, 2200.0, 700.0, 0.38, "noise")
		"newspaper_rip":
			b = _alloc(0.26); _mix_tone(b, 0.0, 0.16, 4200.0, 1800.0, 0.50, "noise"); _mix_tone(b, 0.08, 0.16, 220.0, 340.0, 0.36, "soft_sq")
		"zombie_chomp":
			b = _alloc(0.14); _mix_tone(b, 0.0, 0.09, 190.0, 90.0, 0.48, "soft_sq"); _mix_tone(b, 0.01, 0.08, 1600.0, 620.0, 0.30, "noise")
		"lifeguard_whistle":
			b = _alloc(0.28); _mix_tone(b, 0.0, 0.12, 2140.0, 2400.0, 0.36, "sine"); _mix_tone(b, 0.135, 0.13, 2400.0, 2110.0, 0.30, "sine"); _mix_tone(b, 0.01, 0.23, 4120.0, 4350.0, 0.11, "sine")
		"zombie_groan":
			b = _alloc(0.36); _mix_tone(b, 0.0, 0.32, 145.0, 112.0, 0.44, "soft_sq"); _mix_tone(b, 0.02, 0.28, 290.0, 224.0, 0.18, "tri")
		"zombie_die":
			b = _alloc(0.24); _mix_tone(b, 0.0, 0.16, 220.0, 78.0, 0.44, "tri"); _mix_tone(b, 0.08, 0.13, 1200.0, 420.0, 0.28, "noise")
		"zombie_ash":
			b = _alloc(0.28); _mix_tone(b, 0.0, 0.25, 2800.0, 520.0, 0.44, "noise"); _mix_tone(b, 0.02, 0.18, 150.0, 55.0, 0.32, "sine")
		"yeti_alert":
			b = _alloc(0.30); _mix_tone(b, 0.0, 0.12, 523.25, 523.25, 0.36, "sine"); _mix_tone(b, 0.10, 0.18, 783.99, 1046.5, 0.42, "sine")
		"yeti_flee":
			b = _alloc(0.26); _mix_tone(b, 0.0, 0.22, 680.0, 340.0, 0.40, "tri"); _mix_tone(b, 0.05, 0.18, 1100.0, 620.0, 0.20, "sine")
		"mower_start":
			b = _alloc(0.42); _mix_tone(b, 0.0, 0.38, 95.0, 210.0, 0.50, "soft_sq"); _mix_tone(b, 0.0, 0.38, 1400.0, 820.0, 0.28, "noise")
		"house_hit":
			b = _alloc(0.34); _mix_tone(b, 0.0, 0.30, 140.0, 58.0, 0.62, "soft_sq"); _mix_tone(b, 0.02, 0.24, 210.0, 88.0, 0.36, "tri")
		"sun_collect":
			b = _alloc(0.20); _mix_tone(b, 0.0, 0.10, 659.25, 783.99, 0.38, "sine"); _mix_tone(b, 0.06, 0.12, 987.77, 1318.5, 0.34, "sine")
		"gold_drop":
			b = _alloc(0.18); _mix_tone(b, 0.0, 0.14, 1567.98, 1567.98, 0.32, "sine"); _mix_tone(b, 0.04, 0.12, 2093.0, 2093.0, 0.26, "sine")
		"gold_collect":
			b = _alloc(0.24); _mix_tone(b, 0.0, 0.10, 987.77, 987.77, 0.36, "sine"); _mix_tone(b, 0.07, 0.15, 1318.51, 1567.98, 0.38, "sine")
		"ui_error":
			b = _alloc(0.18); _mix_tone(b, 0.0, 0.09, 190.0, 145.0, 0.42, "soft_sq"); _mix_tone(b, 0.07, 0.09, 150.0, 110.0, 0.38, "soft_sq")
		"shop_buy":
			b = _alloc(0.24); _mix_tone(b, 0.0, 0.10, 523.25, 523.25, 0.34, "sine"); _mix_tone(b, 0.06, 0.12, 659.25, 659.25, 0.34, "sine"); _mix_tone(b, 0.12, 0.11, 783.99, 1046.5, 0.34, "sine")
		"shop_reroll":
			b = _alloc(0.18); _mix_tone(b, 0.0, 0.08, 440.0, 660.0, 0.34, "tri"); _mix_tone(b, 0.06, 0.10, 587.33, 880.0, 0.30, "sine")
		"card_ready":
			b = _alloc(0.14); _mix_tone(b, 0.0, 0.11, 880.0, 1174.66, 0.28, "sine")
		"level_up":
			b = _alloc(0.38); _mix_tone(b, 0.0, 0.12, 523.25, 523.25, 0.34, "sine"); _mix_tone(b, 0.09, 0.12, 659.25, 659.25, 0.34, "sine"); _mix_tone(b, 0.18, 0.18, 783.99, 1046.5, 0.40, "sine")
		"relic_gain":
			b = _alloc(0.42); _mix_tone(b, 0.0, 0.14, 587.33, 587.33, 0.32, "sine"); _mix_tone(b, 0.09, 0.16, 880.0, 880.0, 0.34, "sine"); _mix_tone(b, 0.18, 0.22, 1174.66, 1174.66, 0.38, "sine")
		"stamp_hit":
			b = _alloc(0.20); _mix_tone(b, 0.0, 0.16, 195.0, 68.0, 0.62, "tri"); _mix_tone(b, 0.0, 0.10, 1400.0, 480.0, 0.30, "noise")
		"wave_horn":
			b = _alloc(0.45); _mix_tone(b, 0.0, 0.40, 233.08, 220.0, 0.46, "soft_sq"); _mix_tone(b, 0.06, 0.34, 349.23, 329.63, 0.30, "tri")
		"bullet_time_on":
			b = _alloc(0.28); _mix_tone(b, 0.0, 0.26, 760.0, 260.0, 0.40, "sine")
		"bullet_time_off":
			b = _alloc(0.22); _mix_tone(b, 0.0, 0.20, 280.0, 740.0, 0.38, "sine")
		"focus_fire":
			b = _alloc(0.18); _mix_tone(b, 0.0, 0.14, 620.0, 940.0, 0.36, "tri")
		"boss_telegraph_rise":
			b = _alloc(0.55); _mix_tone(b, 0.0, 0.52, 165.0, 540.0, 0.38, "tri"); _mix_tone(b, 0.0, 0.45, 110.0, 260.0, 0.24, "soft_sq"); _mix_tone(b, 0.05, 0.14, 92.0, 52.0, 0.34, "sine"); _mix_tone(b, 0.28, 0.16, 98.0, 54.0, 0.38, "sine")
		"boss_impact_heavy":
			b = _alloc(0.46); _mix_tone(b, 0.0, 0.42, 72.0, 28.0, 0.78, "sine"); _mix_tone(b, 0.0, 0.34, 125.0, 40.0, 0.48, "soft_sq"); _mix_tone(b, 0.0, 0.32, 1200.0, 180.0, 0.56, "noise")
		"boss_ground_crack":
			b = _alloc(0.30); _mix_tone(b, 0.0, 0.16, 2600.0, 720.0, 0.48, "noise"); _mix_tone(b, 0.05, 0.20, 380.0, 95.0, 0.44, "tri"); _mix_tone(b, 0.11, 0.15, 1900.0, 540.0, 0.34, "noise")
		"boss_phase_roar":
			b = _alloc(0.62); _mix_tone(b, 0.0, 0.56, 150.0, 92.0, 0.52, "soft_sq"); _mix_tone(b, 0.02, 0.54, 225.0, 138.0, 0.38, "tri"); _mix_tone(b, 0.0, 0.40, 680.0, 240.0, 0.28, "noise")
		"boss_penalty_sting":
			b = _alloc(0.34); _mix_tone(b, 0.0, 0.28, 146.0, 92.0, 0.50, "soft_sq"); _mix_tone(b, 0.0, 0.28, 155.0, 98.0, 0.46, "soft_sq"); _mix_tone(b, 0.04, 0.22, 620.0, 220.0, 0.22, "noise")
		"boss_parry_clang":
			b = _alloc(0.32); _mix_tone(b, 0.0, 0.28, 988.0, 1318.5, 0.44, "sine"); _mix_tone(b, 0.0, 0.24, 1480.0, 1976.0, 0.34, "tri"); _mix_tone(b, 0.0, 0.08, 3200.0, 1600.0, 0.22, "noise")
		_:
			b = _alloc(0.08); _mix_tone(b, 0.0, 0.07, 720.0, 920.0, 0.34, "sine")
	return make_wav(b, false)
