extends RefCounted
class_name BossTelegraphBuilder

## Boss 技能配色与攻击范围预警规格构造器（从 BossCinematicDirector 拆分以严守 <=300 行）


static func skill_color(skill_id: String, cfg: BossSkillConfig) -> Color:
	match skill_id:
		"crimson_double_slam": return Color(1.0, 0.20, 0.16)
		"blitz_charge": return Color(1.0, 0.30, 0.18)
		"siege_volley": return Color(1.0, 0.56, 0.14)
		"glacial_trail": return Color(0.38, 0.86, 1.0)
		"silk_bind_matrix": return Color(0.76, 0.32, 0.96)
		"music_box_pulse": return Color(1.0, 0.34, 0.62)
		"bone_shatter", "bone_barricade": return Color(0.56, 0.94, 0.90)
		"bone_sweep", "bone_dash_slash": return Color(0.68, 0.96, 0.86)
		"elemental_barrage":
			var m: String = cfg.element_mode if cfg != null else "fire"
			return Color(0.45, 0.88, 1.0) if m == "ice" else (Color(0.75, 0.52, 1.0) if m == "grave" else Color(1.0, 0.48, 0.18))
	return cfg.accent_color if cfg != null else Color(1.0, 0.46, 0.22)


static func build_spec(zb: Node2D, sid: String, col: Color, phase: int) -> Dictionary:
	var grid: GridManager = zb.call("_get_grid_manager") as GridManager if zb.has_method("_get_grid_manager") else null
	var row: int = int(zb.get("row"))
	var st: Dictionary = zb.get("trait_state") as Dictionary
	var col_c: int = clampi(int((zb.position.x - GridManager.GRID_START_X) / GridManager.CELL_SIZE.x), 0, GridManager.COLS - 1)
	var spec: Dictionary = {"shape": "circle", "center": zb.position, "radius": 110.0, "color": col, "phase": phase, "skill_id": sid}
	st.erase("_boss_telegraph_cells")
	match sid:
		"blitz_charge":
			spec = {"shape": "lane", "row": row, "color": col, "phase": phase, "skill_id": sid}
		"music_box_pulse":
			spec = {"shape": "circle", "center": zb.position, "radius": 170.0, "color": col, "phase": phase, "skill_id": sid}
		"glacial_trail":
			var cells: Array[Vector2i] = []
			for dc: int in range(3 if phase >= 3 else 2):
				cells.append(Vector2i(clampi(col_c - dc, 2, GridManager.COLS - 1), row))
			st["_boss_telegraph_cells"] = cells
			spec = {"shape": "cells", "cells": cells, "color": col, "phase": phase, "skill_id": sid}
		"crimson_double_slam", "shockwave_stomp":
			var cells: Array[Vector2i] = []
			var dcs: Array = [-1, 0] if sid == "crimson_double_slam" else [-2, -1, 0]
			for dr: int in [-1, 0, 1]:
				var rr: int = row + dr
				if rr < 0 or rr >= GridManager.ROWS: continue
				for dc_v in dcs:
					var cc: int = col_c + int(dc_v)
					if cc >= 0 and cc < GridManager.COLS: cells.append(Vector2i(cc, rr))
			st["_boss_telegraph_cells"] = cells
			spec = {"shape": "cells", "cells": cells, "color": col, "phase": phase, "skill_id": sid}
		"siege_volley", "silk_bind_matrix", "elemental_barrage":
			var cells: Array[Vector2i] = []
			if grid != null:
				var occ: Array = grid.get_occupied_cells()
				if sid == "siege_volley":
					occ.sort_custom(func(a: Variant, b: Variant) -> bool: return (a as Cell).grid_pos.x < (b as Cell).grid_pos.x)
				else:
					occ.shuffle()
				var n: int = mini((3 if phase >= 3 else 2) if sid != "elemental_barrage" else (2 if phase >= 3 else 1), occ.size())
				for i: int in range(n):
					cells.append((occ[i] as Cell).grid_pos)
			st["_boss_telegraph_cells"] = cells
			spec = {"shape": "cells", "cells": cells, "color": col, "phase": phase, "skill_id": sid}
		"bone_shatter":
			var bm: Node = zb.get_node_or_null("BoneMarshalBattle")
			var mw: Node2D = bm.get("marked_wall") as Node2D if bm != null else null
			var mp: Node2D = bm.get("marked_plant") as Node2D if bm != null else null
			if is_instance_valid(mw) and is_instance_valid(mp):
				spec = {"shape": "line", "origin": mw.position, "dest": mp.position, "color": col, "phase": phase, "skill_id": sid}
		"bone_sweep", "bone_dash_slash":
			var lc: Array = st.get("lord_cells", []) as Array
			spec = {"shape": "cells", "cells": lc.duplicate(), "color": col, "phase": phase, "skill_id": sid}
	return spec
