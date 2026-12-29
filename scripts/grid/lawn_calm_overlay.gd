extends Node2D
class_name LawnCalmOverlay

## 仅针对明亮白天草坪格区的轻度暖橄榄柔化压光层（不动房屋、天空、马路、黑夜与冰原图）

const CALM_COLOR := Color(0.24, 0.22, 0.06, 0.10)
const SKIP_KEYWORDS: Array[String] = [
	"night", "dusk", "roof", "frost", "frozen", "ice",
	"pansidong", "baiguling", "chinese_garden", "waterpark", "unsodded",
]

var _active: bool = false
var _grid: GridManager = null


func _ready() -> void:
	name = "LawnCalmOverlay"
	z_index = -3
	set_process(false)


func sync_for_map(grid: GridManager, map_data: BattleMapData) -> void:
	_grid = grid
	_active = _should_calm(grid, map_data)
	visible = _active
	queue_redraw()


func _should_calm(grid: GridManager, map_data: BattleMapData) -> bool:
	if grid == null or grid.is_roof_layout:
		return false
	var id_low: String = str(map_data.map_id).to_lower() if map_data != null else ""
	for kw: String in SKIP_KEYWORDS:
		if kw in id_low:
			return false
	var gm: Node = grid.get_tree().get_first_node_in_group("game_manager") if grid.is_inside_tree() else null
	if gm != null:
		var bg: TextureRect = gm.get("background_rect") as TextureRect if gm.get("background_rect") is TextureRect else (gm.get_node_or_null("Background") as TextureRect)
		if bg != null and bg.texture != null:
			var p_low: String = str(bg.texture.resource_path).to_lower()
			for kw: String in SKIP_KEYWORDS:
				if kw in p_low:
					return false
	return true


func _draw() -> void:
	if not _active or _grid == null:
		return
	for r: int in range(GridManager.ROWS):
		var row_is_water: bool = true
		for c: int in range(GridManager.COLS):
			var cell: Cell = _grid.get_cell(r, c)
			if cell != null and cell.terrain_type != TerrainRule.TerrainType.WATER:
				row_is_water = false
				break
		if row_is_water:
			continue
		var y: float = GridManager.GRID_START_Y + float(r) * GridManager.CELL_SIZE.y
		draw_rect(Rect2(GridManager.GRID_START_X, y, float(GridManager.COLS) * GridManager.CELL_SIZE.x, GridManager.CELL_SIZE.y), CALM_COLOR)
