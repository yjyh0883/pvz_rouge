extends RefCounted
class_name RunRngService

## 局级可复现随机种子与分域 RNG 派生服务（无 Autoload 静态引用）
## 覆盖地图生成、遭遇战、波次词条、商店货架、特价签、战后战利品、大脑芯片、Boss 圣物与事件

const SEED_MASK := 0x7FFFFFFF


static func _resolve_rd(run_data: Node = null) -> Node:
	if run_data != null:
		return run_data
	var ml := Engine.get_main_loop() as SceneTree
	return ml.root.get_node_or_null("RunData") if ml else null


static func generate_random_seed() -> int:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return rng.randi_range(1, SEED_MASK)


static func normalize_seed(seed_val: int) -> int:
	var m := seed_val & SEED_MASK
	return m if m > 0 else 1


static func parse_seed(raw: String) -> int:
	var s: String = raw.strip_edges()
	var colon: int = s.replace("：", ":").find(":")
	if colon >= 0 and s.substr(0, colon).strip_edges().to_upper() == "SEED":
		s = s.substr(colon + 1).strip_edges()
	if s.is_empty():
		return 0
	if s.is_valid_int():
		return normalize_seed(absi(s.to_int()))
	var h := _fnv_u32(s.to_upper())
	return normalize_seed(h)


static func format_seed(seed_val: int) -> String:
	if seed_val <= 0:
		return ""
	return str(normalize_seed(seed_val))


static func _fnv_u32(text: String) -> int:
	var h: int = 2166136261
	var bytes := text.to_utf8_buffer()
	for b in bytes:
		h = ((h ^ int(b)) * 16777619) & 0xFFFFFFFF
	return h


static func derive_seed(run_seed: int, domain: String, act: int = 1, floor_idx: int = 1, counter: int = 0) -> int:
	var base_s := normalize_seed(run_seed)
	var key := "%d|%s|%d|%d|%d" % [base_s, domain, act, floor_idx, counter]
	var h1 := _fnv_u32(key)
	var h2 := _fnv_u32("pvz:" + key + ":" + str(h1))
	var combined := ((h1 ^ (h2 << 11)) ^ (h2 >> 5)) & SEED_MASK
	return combined if combined > 0 else 1


static func derive_rng(run_seed: int, domain: String, act: int = 1, floor_idx: int = 1, counter: int = 0) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = derive_seed(run_seed, domain, act, floor_idx, counter)
	return rng


static func reset_run_rng(run_data: Node, seed_val: int = 0) -> int:
	var s := normalize_seed(seed_val) if seed_val > 0 else generate_random_seed()
	if run_data != null:
		run_data.set("run_seed", s)
		run_data.set("rng_counters", {})
	return s


static func next_for_run(run_data: Node, domain: String, floor_override: int = -1) -> RandomNumberGenerator:
	var rd := _resolve_rd(run_data)
	if rd == null:
		var fallback := RandomNumberGenerator.new()
		fallback.randomize()
		return fallback
	var rs := int(rd.get("run_seed"))
	if rs <= 0:
		rs = reset_run_rng(rd, 0)
	var act := maxi(1, int(rd.get("current_act")))
	var fl := floor_override
	if fl < 0:
		fl = int(rd.call("get_global_floor")) if rd.has_method("get_global_floor") else int(rd.get("current_wave"))
	var counters_v: Variant = rd.get("rng_counters")
	var counters: Dictionary = counters_v if counters_v is Dictionary else {}
	if not (counters_v is Dictionary):
		rd.set("rng_counters", counters)
	var key := "%s:%d:%d" % [domain, act, fl]
	var cnt := int(counters.get(key, 0))
	counters[key] = cnt + 1
	return derive_rng(rs, domain, act, fl, cnt)


static func shuffle_array(arr: Array, rng: RandomNumberGenerator) -> void:
	if arr.size() <= 1:
		return
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i) if rng != null else (randi() % (i + 1))
		if i != j:
			var tmp: Variant = arr[i]
			arr[i] = arr[j]
			arr[j] = tmp
