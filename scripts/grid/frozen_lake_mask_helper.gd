extends RefCounted
class_name FrozenLakeMaskHelper

## 动态冰封湖面挖洞遮罩（256x108 RGBA 约90%单格覆盖）与深海渗水预警/碎冰特效绘制助手
## 零 Autoload 静态引用，兼容 tools/validate_data.gd 独立 SceneTree 编译边界。

const MASK_W: int = 256
const MASK_H: int = 108
const CELL_PX_W: int = 32
const CELL_PX_H: int = 36


static func build_broken_sig(smap: Dictionary) -> String:
	if smap.is_empty():
		return ""
	var parts: Array[String] = []
	for r: int in FrozenLakeService.LAKE_ROWS:
		for c: int in range(FrozenLakeService.LAKE_COL_MIN, FrozenLakeService.LAKE_COL_MAX + 1):
			var k: String = FrozenLakeService.cell_key(r, c)
			if smap.has(k) and bool((smap[k] as Dictionary).get("broken", false)):
				parts.append(k)
	return ",".join(parts)


static func build_mask_image(smap: Dictionary, out_img: Image = null) -> Image:
	var occ := PackedByteArray()
	occ.resize(MASK_W * MASK_H)
	occ.fill(0)

	var r_min: int = FrozenLakeService.LAKE_ROWS[0]
	var r_max: int = FrozenLakeService.LAKE_ROWS[FrozenLakeService.LAKE_ROWS.size() - 1]
	var c_min: int = FrozenLakeService.LAKE_COL_MIN
	var c_max: int = FrozenLakeService.LAKE_COL_MAX

	# 单格扩至约 88%-92% 覆盖（睡莲有充足水面空间），贴岸与相邻格无缝贯通消除细冰丝
	for ri: int in range(3):
		var r: int = r_min + ri
		for ci: int in range(8):
			var c: int = c_min + ci
			if not _is_broken(smap, r, c):
				continue
			var open_l: bool = _is_broken(smap, r, c - 1) or (c == c_min)
			var open_r: bool = _is_broken(smap, r, c + 1) or (c == c_max)
			var open_u: bool = _is_broken(smap, r - 1, c) or (r == r_min)
			var open_d: bool = _is_broken(smap, r + 1, c) or (r == r_max)
			_stamp_cell_hole(occ, ri, ci, r, c, open_l, open_r, open_u, open_d)

	# 补齐 2x2 全破角部接缝
	for ri: int in range(2):
		for ci: int in range(7):
			var r: int = r_min + ri
			var c: int = c_min + ci
			if _is_broken(smap, r, c) and _is_broken(smap, r + 1, c) and _is_broken(smap, r, c + 1) and _is_broken(smap, r + 1, c + 1):
				var cx: int = (ci + 1) * CELL_PX_W
				var cy: int = (ri + 1) * CELL_PX_H
				for dy: int in range(-8, 9):
					for dx: int in range(-8, 9):
						occ[clampi(cy + dy, 0, MASK_H - 1) * MASK_W + clampi(cx + dx, 0, MASK_W - 1)] = 1

	var f0 := PackedFloat32Array()
	f0.resize(MASK_W * MASK_H)
	for i: int in range(MASK_W * MASK_H):
		f0[i] = float(occ[i])
	var f2 := _blur_box_sep(_blur_box_sep(f0, 1), 1)

	var buf := PackedByteArray()
	buf.resize(MASK_W * MASK_H * 4)
	for i: int in range(MASK_W * MASK_H):
		var bi: int = i * 4
		buf[bi] = clampi(int(round(f2[i] * 255.0)), 0, 255)
		buf[bi + 1] = 255 if occ[i] == 1 else 0
		buf[bi + 2] = 0
		buf[bi + 3] = 255

	if out_img != null and out_img.get_width() == MASK_W and out_img.get_height() == MASK_H and out_img.get_format() == Image.FORMAT_RGBA8:
		out_img.set_data(MASK_W, MASK_H, false, Image.FORMAT_RGBA8, buf)
		return out_img
	return Image.create_from_data(MASK_W, MASK_H, false, Image.FORMAT_RGBA8, buf)


static func _blur_box_sep(src: PackedFloat32Array, rad: int) -> PackedFloat32Array:
	var tmp := PackedFloat32Array()
	tmp.resize(MASK_W * MASK_H)
	var dst := PackedFloat32Array()
	dst.resize(MASK_W * MASK_H)
	var denom: float = float(rad * 2 + 1)
	for y: int in range(MASK_H):
		var ro: int = y * MASK_W
		for x: int in range(MASK_W):
			var acc: float = 0.0
			for dx: int in range(-rad, rad + 1):
				acc += src[ro + clampi(x + dx, 0, MASK_W - 1)]
			tmp[ro + x] = acc / denom
	for y: int in range(MASK_H):
		for x: int in range(MASK_W):
			var acc: float = 0.0
			for dy: int in range(-rad, rad + 1):
				acc += tmp[clampi(y + dy, 0, MASK_H - 1) * MASK_W + x]
			dst[y * MASK_W + x] = acc / denom
	return dst


static func _stamp_cell_hole(
	occ: PackedByteArray, ri: int, ci: int, r: int, c: int,
	open_l: bool, open_r: bool, open_u: bool, open_d: bool
) -> void:
	var x0: int = ci * CELL_PX_W
	var y0: int = ri * CELL_PX_H
	var seed_f: float = float(r * 17 + c * 31)
	var base_in_l: float = 0.0 if open_l else 1.6
	var base_in_r: float = 0.0 if open_r else 1.6
	var base_in_u: float = 0.0 if open_u else 1.8
	var base_in_d: float = 0.0 if open_d else 1.5
	var corner_r: float = 4.0

	for ly: int in range(CELL_PX_H):
		var vn: float = float(ly) / float(CELL_PX_H - 1)
		var min_lx: float = base_in_l + (0.0 if open_l else _jag(vn, seed_f + 1.1))
		var max_lx: float = float(CELL_PX_W - 1) - base_in_r - (0.0 if open_r else _jag(vn, seed_f + 4.7))
		for lx: int in range(CELL_PX_W):
			var un: float = float(lx) / float(CELL_PX_W - 1)
			var min_ly: float = base_in_u + (0.0 if open_u else _jag(un, seed_f + 2.9))
			var max_ly: float = float(CELL_PX_H - 1) - base_in_d - (0.0 if open_d else _jag(un, seed_f + 7.3))
			var flx: float = float(lx)
			var fly: float = float(ly)
			if flx < min_lx or flx > max_lx or fly < min_ly or fly > max_ly:
				continue
			if not open_l and not open_u and flx < min_lx + corner_r and fly < min_ly + corner_r and Vector2(flx - (min_lx + corner_r), fly - (min_ly + corner_r)).length() > corner_r:
				continue
			if not open_r and not open_u and flx > max_lx - corner_r and fly < min_ly + corner_r and Vector2(flx - (max_lx - corner_r), fly - (min_ly + corner_r)).length() > corner_r:
				continue
			if not open_l and not open_d and flx < min_lx + corner_r and fly > max_ly - corner_r and Vector2(flx - (min_lx + corner_r), fly - (max_ly - corner_r)).length() > corner_r:
				continue
			if not open_r and not open_d and flx > max_lx - corner_r and fly > max_ly - corner_r and Vector2(flx - (max_lx - corner_r), fly - (max_ly - corner_r)).length() > corner_r:
				continue
			occ[(y0 + ly) * MASK_W + (x0 + lx)] = 1


static func _jag(t: float, seed_f: float) -> float:
	return clampf(sin(t * TAU * 2.0 + seed_f) * 0.72 + sin(t * TAU * 4.5 + seed_f * 1.7) * 0.42, -1.0, 1.1)


static func _is_broken(smap: Dictionary, r: int, c: int) -> bool:
	var k: String = FrozenLakeService.cell_key(r, c)
	return smap.has(k) and bool((smap[k] as Dictionary).get("broken", false))


static func spawn_shatter_burst(shards: Array[Dictionary], world_pos: Vector2) -> void:
	for i: int in range(8):
		var ang: float = TAU * float(i) / 8.0 + float(i % 3) * 0.22
		var spd: float = 78.0 + float((i * 29) % 72)
		shards.append({
			"kind": "shard", "pos": world_pos + Vector2(cos(ang) * 14.0, sin(ang) * 10.0),
			"vel": Vector2(cos(ang) * spd, sin(ang) * spd - 52.0), "rot": ang,
			"size": 18.0 + float((i * 11) % 10), "life": 0.52, "max_life": 0.52,
		})
	for j: int in range(10):
		var j_ang: float = -PI * (0.14 + 0.72 * float(j) / 9.0)
		var j_spd: float = 95.0 + float((j * 37) % 85)
		shards.append({
			"kind": "drop", "pos": world_pos + Vector2(cos(j_ang) * 16.0, 4.0 + sin(j_ang) * 8.0),
			"vel": Vector2(cos(j_ang) * j_spd * 0.78, sin(j_ang) * j_spd - 42.0), "rot": 0.0,
			"size": 2.8 + float((j * 7) % 3), "life": 0.42, "max_life": 0.42,
		})


static func draw_decals(
	target: CanvasItem, grid: GridManager, smap: Dictionary, pond_pos: Vector2, phase: float,
	tex_l: Texture2D, tex_lb: Texture2D, tex_h: Texture2D, tex_b: Texture2D
) -> void:
	for raw_v: Variant in smap.values():
		var st: Dictionary = raw_v as Dictionary
		if st.is_empty():
			continue
		var r: int = int(st.get("row", -1))
		var c: int = int(st.get("col", -1))
		var stage: int = int(st.get("stage", FrozenLakeService.Stage.INTACT))
		if stage == FrozenLakeService.Stage.INTACT or stage == FrozenLakeService.Stage.BROKEN:
			continue
		var local_c: Vector2 = grid.grid_to_world(r, c) - pond_pos
		var flash: float = float(st.get("flash", 0.0))
		var fx: float = -1.0 if ((r * 3 + c * 5) % 2 == 1) else 1.0
		if stage == FrozenLakeService.Stage.LIGHT_CRACK:
			var t_use: Texture2D = tex_lb if (((r + c) % 2 == 1) and tex_lb != null) else tex_l
			if t_use != null:
				_draw_flipped(target, t_use, local_c, GridManager.CELL_SIZE * 0.94, fx, Color(1.0, 1.0, 1.0, 0.92 + flash * 0.08))
		elif stage == FrozenLakeService.Stage.HEAVY_CRACK and tex_h != null:
			var bm: float = 1.0 + flash * 0.14
			_draw_flipped(target, tex_h, local_c, GridManager.CELL_SIZE * 1.06, fx, Color(bm, bm, bm, 0.99))
		elif stage == FrozenLakeService.Stage.WARNING and tex_b != null:
			# 渗水压暗（深海蓝 #174C78）与亮青白快闪替代暖粉红色调制
			var wt: float = maxf(0.0, float(st.get("warn_timer", 0.0)))
			var spd: float = 22.0 if wt < 0.6 else 12.0
			var pulse: float = 0.5 + 0.5 * sin(phase * spd)
			var si: int = r * 13 + c * 7
			var jit: Vector2 = Vector2(sin(phase * 42.0 + float(si)), cos(phase * 37.0 + float(si))) * (2.1 if wt < 0.6 else 1.3)
			var seep_tint: Color = Color(0.54, 0.78, 1.06).lerp(Color(1.16, 1.24, 1.28), pulse)
			_draw_flipped(target, tex_b, local_c + jit, GridManager.CELL_SIZE * 1.04, fx, seep_tint)


static func draw_fx(target: CanvasItem, grid: GridManager, smap: Dictionary, shards: Array[Dictionary], tex_shard: Texture2D, phase: float) -> void:
	for raw_v: Variant in smap.values():
		var st: Dictionary = raw_v as Dictionary
		if st.is_empty() or int(st.get("stage", 0)) != FrozenLakeService.Stage.WARNING:
			continue
		var r: int = int(st.get("row", -1))
		var c: int = int(st.get("col", -1))
		var wt: float = maxf(0.0, float(st.get("warn_timer", 0.0)))
		var ratio: float = clampf(wt / FrozenLakeService.WARN_DURATION, 0.0, 1.0)
		var pulse: float = 0.5 + 0.5 * sin(phase * (20.0 if wt < 0.6 else 11.0))
		var center: Vector2 = grid.grid_to_world(r, c)
		# 轻量居中缩圈进度环（不放小数黑底圆牌，不被车轮遮挡）
		var ring_r: float = 16.0 + 14.0 * ratio
		var ring_col: Color = Color(0.28, 0.72, 0.98, 0.55).lerp(Color(0.92, 0.99, 1.0, 0.95), pulse)
		target.draw_arc(center, ring_r, 0.0, TAU, 28, Color(0.08, 0.28, 0.48, 0.35), 3.0)
		target.draw_arc(center, ring_r, -PI * 0.5, -PI * 0.5 + TAU * ratio, 28, ring_col, 3.2)
		# 冰缝渗水细小气泡粒子
		for bi: int in range(4):
			var cyc: float = fposmod(phase * 1.6 + float(bi) * 0.27 + float(r + c) * 0.19, 1.0)
			var bx: float = center.x + sin(phase * 3.0 + float(bi * 2)) * 18.0 + float(bi - 1.5) * 8.0
			var by: float = center.y + 16.0 - cyc * 34.0
			var br: float = 2.0 + float(bi % 2) * 1.3
			target.draw_circle(Vector2(bx, by), br, Color(0.84, 0.97, 1.0, (1.0 - cyc) * 0.80))
	for s: Dictionary in shards:
		var a: float = clampf(float(s["life"]) / float(s["max_life"]), 0.0, 1.0)
		var sz: float = float(s["size"])
		if str(s.get("kind", "shard")) == "drop":
			var dp: Vector2 = s["pos"] as Vector2
			target.draw_circle(dp, sz, Color(0.56, 0.90, 1.0, a * 0.88))
			target.draw_circle(dp + Vector2(-sz * 0.28, -sz * 0.28), sz * 0.45, Color(0.96, 1.0, 1.0, a * 0.95))
		elif tex_shard != null:
			target.draw_set_transform(s["pos"] as Vector2, float(s["rot"]), Vector2.ONE)
			target.draw_texture_rect(tex_shard, Rect2(-sz * 0.5, -sz * 0.5, sz, sz), false, Color(1.0, 1.0, 1.0, a))
	target.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _draw_flipped(target: CanvasItem, tex: Texture2D, center: Vector2, draw_sz: Vector2, fx: float, col: Color) -> void:
	target.draw_set_transform(center, 0.0, Vector2(fx, 1.0))
	target.draw_texture_rect(tex, Rect2(-draw_sz * 0.5, draw_sz), false, col)
	target.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
