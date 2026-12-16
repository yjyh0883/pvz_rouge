extends RefCounted
class_name RowSpawnSelector

## 双历史平滑选行器与水陆亲和过滤器
## 记录各行近两次被选中的间隔，叠加水陆地形与特殊行权重，避免连续多只僵尸扎堆同一路

var _rows: int = GridManager.ROWS
var _water_rows: Array[bool] = []
var _last_picked: Array[int] = []
var _second_last_picked: Array[int] = []
var _initialized: bool = false


func configure_from_grid(grid: GridManager, rows: int = GridManager.ROWS) -> void:
	var flags: Array[bool] = []
	for r: int in range(maxi(1, rows)):
		var water_cnt := 0
		if grid != null:
			for c: int in range(GridManager.COLS):
				if grid.get_terrain_at(r, c) == TerrainRule.TerrainType.WATER:
					water_cnt += 1
		flags.append(water_cnt >= 5 or water_cnt > GridManager.COLS / 2)
	configure_row_types(flags)


func configure_row_types(water_rows: Array[bool]) -> void:
	_rows = maxi(1, water_rows.size())
	_water_rows = water_rows.duplicate()
	_last_picked.resize(_rows)
	_second_last_picked.resize(_rows)
	reset_history()
	_initialized = true


func has_water_rows() -> bool:
	return true in _water_rows


func is_water_row(row: int) -> bool:
	return row >= 0 and row < _water_rows.size() and _water_rows[row]


func reset_history() -> void:
	_last_picked.fill(0)
	_second_last_picked.fill(0)


func record_spawn(row: int) -> void:
	if not _initialized:
		var flags: Array[bool] = []
		flags.resize(_rows)
		flags.fill(false)
		configure_row_types(flags)
	if row < 0 or row >= _rows:
		return
	for i: int in range(_rows):
		_last_picked[i] += 1
		_second_last_picked[i] += 1
	_second_last_picked[row] = _last_picked[row]
	_last_picked[row] = 0


func calculate_smooth_weights(affinity: String = "land", special_weights: Array = []) -> Array[float]:
	if not _initialized:
		var flags: Array[bool] = []
		flags.resize(GridManager.ROWS)
		flags.fill(false)
		configure_row_types(flags)

	var terrain_weights: Array[float] = []
	var terrain_sum := 0.0
	for r: int in range(_rows):
		var tw := 1.0
		if affinity == "water":
			tw = 1.0 if _water_rows[r] else 0.0
		elif affinity == "land":
			tw = 0.0 if _water_rows[r] else 1.0
		terrain_weights.append(tw)
		terrain_sum += tw

	# 当前地图缺少匹配地形（例如旱图刷水生怪或全水图刷陆行怪）时兜底回退，防止波次卡死
	if special_weights.is_empty() and terrain_sum <= 0.0:
		for r: int in range(_rows):
			terrain_weights[r] = 1.0

	var use_special := not special_weights.is_empty() and special_weights.size() == _rows
	var base_weights: Array[float] = []
	var total_base := 0.0
	for r: int in range(_rows):
		var w := terrain_weights[r] if not use_special else float(special_weights[r])
		if terrain_weights[r] <= 0.0 or not is_finite(w) or w <= 0.0:
			w = 0.0
		base_weights.append(w)
		total_base += w

	var smooth: Array[float] = []
	if not is_finite(total_base) or total_base <= 0.0:
		smooth.resize(_rows)
		smooth.fill(0.0)
		return smooth

	for r: int in range(_rows):
		if base_weights[r] <= 0.0:
			smooth.append(0.0)
			continue
		var p := base_weights[r] / total_base
		var w_last := (6.0 * float(_last_picked[r]) * p + 6.0 * p - 3.0) / 4.0
		var w_prev := (float(_second_last_picked[r]) * p + p - 1.0) / 4.0
		smooth.append(p * clampf(w_last + w_prev, 0.01, 100.0))
	return smooth


func select_row(affinity: String = "land", special_weights: Array = [], rng: RandomNumberGenerator = null) -> int:
	var smooth := calculate_smooth_weights(affinity, special_weights)
	var total := 0.0
	for w: float in smooth:
		total += w
	if total <= 0.0:
		return -1

	var roll := rng.randf_range(0.0, total) if rng != null else randf_range(0.0, total)
	var acc := 0.0
	var last_valid := -1
	for r: int in range(smooth.size()):
		if smooth[r] <= 0.0:
			continue
		last_valid = r
		acc += smooth[r]
		if roll < acc:
			record_spawn(r)
			return r
	if last_valid >= 0:
		record_spawn(last_valid)
	return last_valid


static func resolve_zombie_affinity(z_data: ZombieData) -> String:
	if z_data == null:
		return "land"
	if z_data.lane_affinity != "" and z_data.lane_affinity != "land":
		return z_data.lane_affinity
	if "aquatic" in z_data.theme_tags:
		return "water"
	if "amphibious" in z_data.theme_tags or z_data.zombie_id == "yeti_treasure":
		return "both"
	return "land"
