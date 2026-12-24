extends RefCounted
class_name ZombieSpatialCache

## 每帧按行分桶的僵尸空间索引缓存（消除弹道/射手逐帧全组扫描，零 Autoload 静态引用）

static var _frame: int = -1
static var _tree_id: int = 0
static var _all: Array = []
static var _by_row: Dictionary = {}


static func invalidate() -> void:
	_frame = -1
	_tree_id = 0
	_all.clear()
	_by_row.clear()


static func _ensure(tree: SceneTree) -> void:
	if tree == null:
		_all.clear()
		_by_row.clear()
		return
	var f := int(Engine.get_process_frames())
	var tid := tree.get_instance_id()
	if _frame == f and _tree_id == tid:
		return
	_frame = f
	_tree_id = tid
	_all.clear()
	_by_row.clear()
	for zv in tree.get_nodes_in_group("zombies"):
		if zv is Node2D and is_instance_valid(zv) and bool(zv.get("is_active")):
			var z := zv as Node2D
			_all.append(z)
			var zbc := z.get_node_or_null("ZombossBattleController")
			if zbc != null and zbc.has_method("get_my_covered_rows"):
				for zr_v in (zbc.call("get_my_covered_rows") as Array):
					var zr := int(zr_v)
					if not _by_row.has(zr): _by_row[zr] = []
					(_by_row[zr] as Array).append(z)
				continue
			var rv: Variant = z.call("get_row") if z.has_method("get_row") else z.get("row")
			var r := int(rv) if rv != null else 0
			if not _by_row.has(r):
				_by_row[r] = []
			(_by_row[r] as Array).append(z)


static func get_all(tree: SceneTree) -> Array:
	_ensure(tree)
	return _all


static func get_in_row(tree: SceneTree, row: int) -> Array:
	_ensure(tree)
	return _by_row.get(row, []) as Array


static func get_in_rows(tree: SceneTree, rows: Array[int]) -> Array:
	_ensure(tree)
	var out: Array = []
	for r in rows:
		var bucket: Array = _by_row.get(r, []) as Array
		if not bucket.is_empty():
			out.append_array(bucket)
	return out


static func get_near_rows(tree: SceneTree, center_row: int, span: int = 1) -> Array:
	_ensure(tree)
	var out: Array = []
	for r in range(center_row - span, center_row + span + 1):
		var bucket: Array = _by_row.get(r, []) as Array
		if not bucket.is_empty():
			out.append_array(bucket)
	return out


static func count_alive(tree: SceneTree) -> int:
	_ensure(tree)
	var cnt := 0
	for z_v in _all:
		if is_instance_valid(z_v) and bool((z_v as Node).get("is_active")):
			cnt += 1
	return cnt
