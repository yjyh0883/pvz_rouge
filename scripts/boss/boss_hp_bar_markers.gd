extends RefCounted
class_name BossHpBarMarkers

## 首领细血槽机制刻度标、蓄势能量豆、精简血量文案与第 1 行重叠检测（零 Autoload 静态引用）

const PIP_COUNT_MAP := {
	"red_eye_tyrant": 3,
	"baiguling_lord": 3,
	"baiguling_banner": 4,
}


static func build_milestone_dividers(host: Control, bar_w: float, track_h: float, boss: ZombieBase, cfg: BossSkillConfig, theme_id: String, vertical: bool = false) -> void:
	BossHpBarThemes.clear_children(host)
	if host == null or not is_instance_valid(host):
		return
	var th := BossHpBarThemes.get_theme(theme_id)
	var div_col := th.get("divider_color", Color(0.88, 0.80, 0.62, 0.78)) as Color
	var p2_r: float = cfg.phase2_hp_ratio if cfg != null else 0.65
	var p3_r: float = cfg.phase3_hp_ratio if cfg != null else 0.30
	var zid: String = boss.zombie_data.zombie_id if (boss != null and boss.zombie_data != null) else ""
	if zid == "pansidong_queen":
		_add_tick(host, bar_w, track_h, p2_r, div_col, vertical)
		_add_tick(host, bar_w, track_h, p3_r, div_col, vertical)
		_add_spider_egg_marker(host, bar_w, track_h, 0.50, vertical)
		return
	var has_ps: bool = zid in ["baiguling_banner", "baiguling_lord", "red_eye_tyrant"]
	for r_val: float in ([0.70, 0.35] if has_ps else [p3_r, p2_r]):
		_add_tick(host, bar_w, track_h, r_val, div_col, vertical)
		if has_ps:
			_add_shield_chevron(host, bar_w, track_h, r_val, Color(0.76, 0.88, 0.96, 0.88), vertical)


static func _add_tick(host: Control, bar_w: float, track_h: float, ratio: float, col: Color, vertical: bool) -> void:
	var r: float = clampf(ratio, 0.06, 0.94)
	var seam := ColorRect.new()
	seam.color = Color(col.r, col.g, col.b, 0.68)
	seam.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if vertical:
		var ny: float = 2.0 + bar_w * (1.0 - r) - 0.75
		seam.position = Vector2(2.0, ny)
		seam.size = Vector2(track_h - 4.0, 1.5)
	else:
		var nx: float = 2.0 + bar_w * r - 0.75
		seam.position = Vector2(nx, 2.0)
		seam.size = Vector2(1.5, track_h - 4.0)
	host.add_child(seam)


static func _add_spider_egg_marker(host: Control, bar_w: float, track_h: float, ratio: float, vertical: bool) -> void:
	var r: float = clampf(ratio, 0.08, 0.92)
	var cx: float = (track_h * 0.5) if vertical else (2.0 + bar_w * r)
	var cy: float = (2.0 + bar_w * (1.0 - r)) if vertical else (track_h * 0.5)
	var egg := Control.new()
	egg.name = "MilestoneSpiderEgg"
	egg.position = Vector2(cx - 5.0, cy - 6.0)
	egg.size = Vector2(10.0, 12.0)
	egg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shell := Polygon2D.new()
	shell.polygon = PackedVector2Array([
		Vector2(5.0, 0.5), Vector2(8.5, 3.0), Vector2(9.2, 7.2),
		Vector2(7.0, 11.0), Vector2(3.0, 11.0), Vector2(0.8, 7.2), Vector2(1.5, 3.0),
	])
	shell.color = Color(0.92, 0.88, 0.82, 0.96)
	egg.add_child(shell)
	var outline := Line2D.new()
	outline.points = PackedVector2Array([
		Vector2(5.0, 0.5), Vector2(8.5, 3.0), Vector2(9.2, 7.2),
		Vector2(7.0, 11.0), Vector2(3.0, 11.0), Vector2(0.8, 7.2), Vector2(1.5, 3.0), Vector2(5.0, 0.5),
	])
	outline.width = 1.2
	outline.default_color = Color(0.24, 0.14, 0.28, 0.98)
	egg.add_child(outline)
	var crack := ColorRect.new()
	crack.position = Vector2(3.2, 4.2)
	crack.size = Vector2(3.6, 2.2)
	crack.color = Color(0.58, 0.34, 0.72, 0.88)
	crack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	egg.add_child(crack)
	host.add_child(egg)


static func _add_shield_chevron(host: Control, bar_w: float, track_h: float, ratio: float, col: Color, vertical: bool) -> void:
	var r: float = clampf(ratio, 0.08, 0.92)
	var cx: float = (track_h * 0.5) if vertical else (2.0 + bar_w * r)
	var cy: float = (2.0 + bar_w * (1.0 - r)) if vertical else (track_h * 0.5)
	var chev := Polygon2D.new()
	chev.name = "MilestoneShield"
	chev.polygon = PackedVector2Array([
		Vector2(cx, cy - 4.0), Vector2(cx + 3.5, cy - 1.5),
		Vector2(cx + 2.5, cy + 3.0), Vector2(cx, cy + 5.0),
		Vector2(cx - 2.5, cy + 3.0), Vector2(cx - 3.5, cy - 1.5),
	])
	chev.color = col
	host.add_child(chev)


static func sync_energy_pips(pip_host: Control, boss: ZombieBase, accent: Color) -> void:
	if pip_host == null or not is_instance_valid(pip_host):
		return
	var zid: String = boss.zombie_data.zombie_id if (boss != null and is_instance_valid(boss) and boss.zombie_data != null) else ""
	var total: int = int(PIP_COUNT_MAP.get(zid, 0))
	if total <= 0:
		pip_host.visible = false
		return
	var cur: int = 0
	var is_broken: bool = false
	if zid == "red_eye_tyrant":
		cur = clampi(int(boss.trait_state.get("tyrant_rage", 0)), 0, total)
		is_broken = str(boss.trait_state.get("tyrant_pose", "")) == "stance_break"
	elif zid == "baiguling_lord":
		cur = clampi(int(boss.trait_state.get("lord_stance", 0)), 0, total)
		is_broken = str(boss.trait_state.get("lord_pose", "")) == "stance_break"
	elif zid == "baiguling_banner":
		var bone := BoneMarshalBattle.get_for(boss)
		cur = clampi(bone.stock if bone != null else 0, 0, total)
	pip_host.visible = true
	if pip_host.get_child_count() != total:
		BossHpBarThemes.clear_children(pip_host)
		for i: int in range(total):
			var dot := Panel.new()
			dot.position = Vector2(float(i) * 8.0, 0.0)
			dot.size = Vector2(6.0, 6.0)
			dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pip_host.add_child(dot)
	for i: int in range(total):
		var dot := pip_host.get_child(i) as Panel
		if dot == null:
			continue
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(3)
		sb.set_border_width_all(1)
		if is_broken:
			sb.bg_color = Color(0.55, 0.58, 0.64, 0.72)
			sb.border_color = Color(0.16, 0.16, 0.18, 0.90)
		elif i < cur:
			sb.bg_color = accent.lightened(0.18) if cur < total else Color(1.0, 0.86, 0.36, 0.98)
			sb.border_color = Color(0.12, 0.08, 0.06, 0.95)
		else:
			sb.bg_color = Color(0.16, 0.17, 0.21, 0.82)
			sb.border_color = Color(0.46, 0.44, 0.40, 0.68)
		dot.add_theme_stylebox_override("panel", sb)


static func format_compact_hp(cur: float, max_hp: float, show_exact: bool, ultra_compact: bool = false) -> String:
	var c := maxi(0, int(round(cur)))
	var m := maxi(1, int(round(max_hp)))
	if show_exact:
		return "%d / %d" % [c, m]
	if ultra_compact:
		return "%d%%" % clampi(int(round(cur / maxf(1.0, max_hp) * 100.0)), 0, 100)
	if cur >= 1000.0:
		if cur >= 10000.0:
			return "%dk" % int(round(cur / 1000.0))
		return "%.1fk" % (round(cur / 100.0) / 10.0)
	return str(c)


static func has_row1_overlap(tree: SceneTree, bar_rect: Rect2) -> bool:
	if tree == null or bar_rect.size.x <= 0.0 or bar_rect.size.y <= 0.0:
		return false
	var pad_rect := bar_rect.grow(10.0)
	if pad_rect.position.y > 165.0:
		return false
	for sv: Variant in tree.get_nodes_in_group("suns"):
		var sn := sv as Node2D
		if sn != null and is_instance_valid(sn) and pad_rect.has_point(sn.global_position):
			return true
	var gm := tree.get_first_node_in_group("game_manager")
	if gm != null and is_instance_valid(gm):
		for bv: Variant in tree.get_nodes_in_group("zombies"):
			var zb := bv as ZombieBase
			if zb != null and is_instance_valid(zb) and zb.is_active and zb.is_boss and zb.row == 0:
				var top_pt := zb.global_position + Vector2(0.0, -78.0)
				if pad_rect.has_point(top_pt) or pad_rect.has_point(zb.global_position + Vector2(0.0, -34.0)):
					return true
		var grid: Node = gm.get("grid_manager") as Node
		if grid != null and is_instance_valid(grid) and grid.has_method("get_plant_at"):
			for col: int in range(GridManager.COLS):
				var pv: Variant = grid.call("get_plant_at", 0, col)
				var p: Node2D = pv as Node2D
				if p == null or not is_instance_valid(p) or not bool(p.get("is_active")):
					continue
				var pd: Resource = p.get("plant_data") as Resource
				if pd != null and str(pd.get("plant_id")) in ["tall_nut", "giga_wallnut"]:
					var p_top: Vector2 = p.global_position + Vector2(0.0, -48.0)
					if pad_rect.has_point(p_top):
						return true
	return false
