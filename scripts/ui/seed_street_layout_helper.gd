extends RefCounted
class_name SeedStreetLayoutHelper

## 选卡界面右侧僵尸群布局：小阵容同类补齐、紧致裁切真实比例、脚底像素测心与透视梯形随机分布（零 Autoload 静态引用）

const TARGET_MIN_CROWD: int = 10
const NO_DUP_IDS: Array[String] = [
	"flag", "baiguling_banner", "night_sprinter", "yeti_treasure",
	"gargantuar", "giga_gargantuar", "zomboni", "catapult", "frost_ice_roller",
	"dr_zomboss", "baiguling_lord", "red_eye_tyrant", "pansidong_queen",
	"frontyard_bucket_breaker", "frontyard_tackle_captain", "frost_rime_guard",
]
const GRUNT_IDS: Array[String] = [
	"basic", "imp", "duck_tube", "baiguling_skull", "pansidong_spiderling", "rainforest_scout",
]
const INFANTRY_IDS: Array[String] = [
	"cone", "frost_cone", "duck_cone", "bucket", "frost_bucket", "duck_bucket",
	"newspaper", "screendoor", "football", "polevault",
]
const TALL_HEAVY_IDS: Array[String] = [
	"gargantuar", "giga_gargantuar", "dr_zomboss", "red_eye_tyrant",
	"baiguling_lord", "pansidong_queen", "frontyard_bucket_breaker",
	"frontyard_tackle_captain", "frost_rime_guard",
]
const VEHICLE_IDS: Array[String] = ["zomboni", "catapult", "bobsled", "frost_ice_roller"]
const SMALL_IDS: Array[String] = ["imp", "pansidong_spiderling"]

## 仅缓存纯值字典（used/foot_cx_norm/raw_w/raw_h），严禁静态持有 Resource/Texture2D 防止退出泄漏
static var _metrics_cache: Dictionary = {}


static func build_crowd_roster(preview: Array, seed_val: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in range(preview.size()):
		var entry: Dictionary = (preview[i] as Dictionary).duplicate()
		entry["copy_idx"] = 0
		entry["orig_idx"] = i
		out.append(entry)
	if preview.size() >= TARGET_MIN_CROWD or preview.is_empty():
		return out

	var cands: Array[Dictionary] = []
	for i: int in range(preview.size()):
		var z: Dictionary = preview[i] as Dictionary
		var zid: String = str(z.get("id", "basic"))
		if bool(z.get("is_boss", false)) or (zid in NO_DUP_IDS):
			continue
		var w: int = 1
		var max_extra: int = 2
		if zid in GRUNT_IDS:
			w = 4; max_extra = 5
		elif zid in INFANTRY_IDS:
			w = 2; max_extra = 2
		cands.append({"orig_idx": i, "weight": w, "rem": max_extra, "copies": 0})
	if cands.is_empty():
		for i: int in range(preview.size()):
			var z2: Dictionary = preview[i] as Dictionary
			if not bool(z2.get("is_boss", false)):
				cands.append({"orig_idx": i, "weight": 1, "rem": 1, "copies": 0})

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val ^ 0x2C1B3C
	while out.size() < TARGET_MIN_CROWD:
		var total_w: int = 0
		for c: Dictionary in cands:
			if int(c["rem"]) > 0:
				total_w += int(c["weight"])
		if total_w <= 0:
			break
		var pick: int = rng.randi_range(0, total_w - 1)
		var chosen_i: int = -1
		for ci: int in range(cands.size()):
			var c: Dictionary = cands[ci]
			if int(c["rem"]) <= 0:
				continue
			pick -= int(c["weight"])
			if pick < 0:
				chosen_i = ci
				break
		if chosen_i < 0:
			break
		var cc: Dictionary = cands[chosen_i]
		cc["rem"] = int(cc["rem"]) - 1
		cc["copies"] = int(cc["copies"]) + 1
		var orig_i: int = int(cc["orig_idx"])
		var dup: Dictionary = (preview[orig_i] as Dictionary).duplicate()
		dup["copy_idx"] = int(cc["copies"])
		dup["orig_idx"] = orig_i
		out.append(dup)
	return out


static func get_pose_data(z_entry: Dictionary, copy_idx: int) -> Dictionary:
	var zid: String = str(z_entry.get("id", "basic"))
	var is_b: bool = bool(z_entry.get("is_boss", false))
	var raw: Texture2D = null
	var cache_key: String = ""
	if is_b:
		raw = BattleZombieIntelRenderer.get_card_texture(z_entry, false)
		cache_key = "boss:%s:%s" % [zid, str(z_entry.get("portrait_path", ""))]
	else:
		var sf: SpriteFrames = ZombieVisualAssets.get_zombie_frames(zid)
		if sf != null and sf.has_animation("walk") and sf.get_frame_count("walk") > 0:
			var fc: int = sf.get_frame_count("walk")
			var slot: int = posmod(copy_idx, 4)
			var fidx: int = int(floor(float(slot) * float(fc) / 4.0)) % fc
			raw = sf.get_frame_texture("walk", fidx)
			cache_key = "z:%s:%d" % [zid, fidx]
		else:
			raw = BattleZombieIntelRenderer.get_card_texture(z_entry, false)
			cache_key = "z:%s:fb" % zid

	if raw == null:
		return {"tex": null, "base_size": Vector2(64.0, 92.0), "foot_cx_norm": 0.5}

	var m: Dictionary = _get_or_compute_metrics(cache_key, raw)
	var rw: int = int(m["raw_w"])
	var rh: int = int(m["raw_h"])
	var used: Rect2i = m["used"] as Rect2i
	var cx0: int = maxi(0, used.position.x - 1)
	var cy0: int = maxi(0, used.position.y - 1)
	var cx1: int = mini(rw, used.position.x + used.size.x + 1)
	var cy1: int = mini(rh, used.position.y + used.size.y + 1)
	var crop := Rect2i(cx0, cy0, maxi(1, cx1 - cx0), maxi(1, cy1 - cy0))

	var at := AtlasTexture.new()
	if raw is AtlasTexture:
		var src_at := raw as AtlasTexture
		at.atlas = src_at.atlas
		at.region = Rect2(src_at.region.position + Vector2(crop.position), Vector2(crop.size))
	else:
		at.atlas = raw
		at.region = Rect2(crop)

	var layout: Dictionary = ZombieVisualAssets.get_sprite_layout(zid)
	var lscale: Vector2 = layout.get("scale", Vector2(0.78, 0.78)) as Vector2
	var base_sz := Vector2(float(crop.size.x) * lscale.x, float(crop.size.y) * lscale.y)
	if is_b:
		if base_sz.y < 126.0 and base_sz.y > 1.0:
			base_sz *= 126.0 / base_sz.y
		elif base_sz.y > 164.0:
			base_sz *= 164.0 / base_sz.y
	else:
		if base_sz.y > 152.0:
			base_sz *= 152.0 / base_sz.y
		elif base_sz.y < 54.0 and base_sz.y > 1.0:
			base_sz *= 54.0 / base_sz.y
	return {"tex": at, "base_size": base_sz, "foot_cx_norm": float(m["foot_cx_norm"])}


static func _get_or_compute_metrics(cache_key: String, raw: Texture2D) -> Dictionary:
	if _metrics_cache.has(cache_key):
		return _metrics_cache[cache_key] as Dictionary
	var rw: int = maxi(1, int(raw.get_width()))
	var rh: int = maxi(1, int(raw.get_height()))
	var out: Dictionary = {"used": Rect2i(0, 0, rw, rh), "foot_cx_norm": 0.5, "raw_w": rw, "raw_h": rh}
	var img: Image = raw.get_image()
	if img != null and not img.is_empty():
		if img.is_compressed():
			if img.decompress() != OK:
				_metrics_cache[cache_key] = out
				return out
		var used: Rect2i = img.get_used_rect()
		if used.size.x > 2 and used.size.y > 2:
			var iw: int = img.get_width()
			var ih: int = img.get_height()
			var band_h: int = maxi(2, int(round(float(used.size.y) * 0.18)))
			var y_start: int = clampi(used.position.y + used.size.y - band_h, 0, ih - 1)
			var y_end: int = clampi(used.position.y + used.size.y, 1, ih)
			var x_start: int = clampi(used.position.x, 0, iw - 1)
			var x_end: int = clampi(used.position.x + used.size.x, 1, iw)
			var sum_x: float = 0.0
			var sum_w: float = 0.0
			for y: int in range(y_start, y_end):
				for x: int in range(x_start, x_end):
					var a: float = img.get_pixel(x, y).a
					if a > 0.25:
						sum_x += float(x) * a
						sum_w += a
			var foot_cx: float = 0.5
			if sum_w > 0.01:
				foot_cx = clampf(((sum_x / sum_w) - float(used.position.x)) / maxf(1.0, float(used.size.x)), 0.22, 0.78)
			out = {"used": used, "foot_cx_norm": foot_cx, "raw_w": iw, "raw_h": ih}
	_metrics_cache[cache_key] = out
	return out


static func get_zone_trapezoid(bg_path: String) -> Dictionary:
	var lp: String = bg_path.to_lower()
	if "pool" in lp:
		return {"v_top": 0.26, "v_bot": 0.89, "u_top_l": 0.812, "u_top_r": 0.946, "u_bot_l": 0.822, "u_bot_r": 0.956}
	if "roof" in lp:
		return {"v_top": 0.36, "v_bot": 0.85, "u_top_l": 0.765, "u_top_r": 0.935, "u_bot_l": 0.775, "u_bot_r": 0.945}
	return {"v_top": 0.27, "v_bot": 0.89, "u_top_l": 0.755, "u_top_r": 0.868, "u_bot_l": 0.796, "u_bot_r": 0.940}


static func sample_random_slots(roster: Array[Dictionary], seed_val: int) -> Array[Dictionary]:
	var n: int = roster.size()
	var out: Array[Dictionary] = []
	out.resize(n)
	if n == 0:
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val ^ 0x51F15E
	var heavy_order: Array[int] = []
	var rest_order: Array[int] = []
	for i: int in range(n):
		var z: Dictionary = roster[i]
		var zid: String = str(z.get("id", "basic"))
		if bool(z.get("is_boss", false)) or (zid in TALL_HEAVY_IDS) or (zid in VEHICLE_IDS):
			heavy_order.append(i)
		else:
			rest_order.append(i)
	for k: int in range(rest_order.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, k)
		var tmp: int = rest_order[k]
		rest_order[k] = rest_order[j]
		rest_order[j] = tmp
	var order: Array[int] = heavy_order + rest_order
	var placed: Array[Vector2] = []
	var rx: float = 0.28 if n <= 12 else 0.21
	var ry: float = 0.16 if n <= 12 else 0.11

	for idx: int in order:
		var z: Dictionary = roster[idx]
		var zid: String = str(z.get("id", "basic"))
		var is_b: bool = bool(z.get("is_boss", false))
		var vt_lo: float = 0.02
		var vt_hi: float = 0.96
		if is_b or (zid in TALL_HEAVY_IDS):
			vt_lo = 0.04; vt_hi = 0.56
		elif zid in VEHICLE_IDS:
			vt_lo = 0.56; vt_hi = 0.96
		elif zid in SMALL_IDS:
			vt_lo = 0.34; vt_hi = 0.96
		var best := Vector2(0.5, 0.5)
		var best_score: float = -1.0
		for _t: int in range(24):
			var cand := Vector2(rng.randf_range(0.05, 0.95), rng.randf_range(vt_lo, vt_hi))
			var min_d: float = 10.0
			for p: Vector2 in placed:
				var dx: float = (cand.x - p.x) / rx
				var dy: float = (cand.y - p.y) / ry
				var d: float = sqrt(dx * dx + dy * dy)
				if d < min_d:
					min_d = d
			var score: float = min_d + rng.randf_range(0.0, 0.08)
			if score > best_score:
				best_score = score
				best = cand
		placed.append(best)
		out[idx] = {"u_t": best.x, "v_t": best.y}
	return out


static func get_crowd_scale(total_count: int) -> float:
	if total_count <= 11:
		return 1.0
	if total_count <= 15:
		return 0.90
	if total_count <= 19:
		return 0.84
	return 0.78


static func project_point(bg_rect: Rect2, trap: Dictionary, u_t: float, v_t: float, min_x: float, max_x: float) -> Vector2:
	var vt: float = clampf(v_t, 0.0, 1.0)
	var ut: float = clampf(u_t, 0.0, 1.0)
	var v: float = lerpf(float(trap["v_top"]), float(trap["v_bot"]), vt)
	var u_l: float = lerpf(float(trap["u_top_l"]), float(trap["u_bot_l"]), vt)
	var u_r: float = lerpf(float(trap["u_top_r"]), float(trap["u_bot_r"]), vt)
	var u: float = lerpf(u_l, u_r, ut)
	var sx: float = clampf(bg_rect.position.x + u * bg_rect.size.x, min_x, maxf(min_x, max_x))
	var sy: float = bg_rect.position.y + v * bg_rect.size.y
	return Vector2(roundf(sx), roundf(sy))
