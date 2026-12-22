extends RefCounted
class_name ZombiePansidongRappler

## 盘丝空降盗贼（Bungee 小偷变体）：标点预警 -> 顺丝索降 -> 悬吊突袭 -> 断丝落地；
## 不受高坚果拦停；三叶草/保护伞直接秒杀退场，火焰烧断坠地眩晕（零 Autoload 静态引用）

const RAPPLER_ROPE_LOCAL: Vector2 = Vector2(15.4, -58.0)
const TELEGRAPH_SEC: float = 1.6
const DESCEND_SEC: float = 0.65
const AMBUSH_SEC: float = 2.0
const DROP_HEIGHT: float = 260.0
const AMBUSH_HOVER_Y: float = 16.0
const AMBUSH_DMG: float = 180.0
const AMBUSH_DELAY_SEC: float = 3.5

static func is_rappler(zb: Node) -> bool:
	if zb == null: return false
	var zd: ZombieData = zb.get("zombie_data") as ZombieData
	return zd != null and zd.trait_id == "rappler_swing"

static func is_airborne(zb: Node) -> bool:
	if not is_rappler(zb): return false
	var st: Variant = zb.get("trait_state")
	if not (st is Dictionary): return false
	return str((st as Dictionary).get("rappler_phase", "init")) in ["init", "telegraph", "descend", "ambush"]

static func is_high_telegraph(zb: Node) -> bool:
	if not is_rappler(zb): return false
	var st: Variant = zb.get("trait_state")
	if not (st is Dictionary): return false
	return str((st as Dictionary).get("rappler_phase", "init")) in ["init", "telegraph"]

static func on_spawn(zb: ZombieBase) -> void:
	zb.trait_state["rappler_phase"] = "init"
	zb.trait_state["rappler_t"] = 0.0
	attach_rope(zb)

static func attach_rope(zb: ZombieBase) -> void:
	if zb.anim_sprite == null or zb.anim_sprite.get_node_or_null("SilkRope") != null: return
	var top_pt: Vector2 = Vector2(RAPPLER_ROPE_LOCAL.x, -900.0)
	for spec: Array in [["SilkRopeOutline", 4.2, Color(0.24, 0.2, 0.28, 0.92)], ["SilkRope", 2.6, Color(0.9, 0.88, 0.82, 0.92)]]:
		var line: Line2D = Line2D.new()
		line.name = str(spec[0]); line.width = float(spec[1]); line.default_color = spec[2] as Color
		line.show_behind_parent = true; line.points = PackedVector2Array([RAPPLER_ROPE_LOCAL, top_pt])
		zb.anim_sprite.add_child(line)

static func remove_rope(zb: ZombieBase) -> void:
	if zb == null or zb.anim_sprite == null: return
	for nm: String in ["SilkRope", "SilkRopeOutline"]:
		var n: Node = zb.anim_sprite.get_node_or_null(nm)
		if n != null: n.queue_free()

static func clear_reticle(zb: ZombieBase) -> void:
	if zb == null: return
	var rt: Node = zb.trait_state.get("rappler_reticle", null) as Node
	if rt != null and is_instance_valid(rt): rt.queue_free()
	zb.trait_state["rappler_reticle"] = null

static func _pick_target(zb: ZombieBase, grid: GridManager) -> Dictionary:
	var best_p: Node2D = null
	var fallback_p: Node2D = null
	for c in range(1, 7):
		var cell: Cell = grid.get_cell(zb.row, c)
		if cell == null or not cell.is_occupied or not is_instance_valid(cell.current_plant): continue
		var p: Node2D = cell.current_plant as Node2D
		if not bool(p.get("is_active")): continue
		var pd: PlantData = p.get("plant_data") as PlantData
		if pd != null and pd.plant_type == "trap": continue
		if pd != null and (pd.plant_id in ["wallnut", "tall_nut", "giant_wallnut"]):
			if fallback_p == null: fallback_p = p
		elif best_p == null:
			best_p = p
	var chosen: Node2D = best_p if best_p != null else fallback_p
	if chosen != null:
		var gp: Vector2i = chosen.get("grid_pos") as Vector2i
		return {"gp": gp, "pos": grid.grid_to_world(gp.y, gp.x)}
	var dc: int = randi_range(3, 5)
	return {"gp": Vector2i(dc, zb.row), "pos": grid.grid_to_world(zb.row, dc)}

static func _knock_away_kill(zb: ZombieBase, dir_x: float) -> void:
	clear_reticle(zb); remove_rope(zb)
	zb.trait_state["rappler_phase"] = "blown"
	zb.is_active = false
	if not zb.is_inside_tree() or DisplayServer.get_name() == "headless":
		ZombieSiegeTraits.emit_zombie_died(zb)
		zb.queue_free(); return
	var tw: Tween = zb.create_tween().set_parallel(true)
	tw.tween_property(zb, "position", zb.position + Vector2(dir_x * 240.0, -140.0), 0.42)
	tw.tween_property(zb, "modulate:a", 0.0, 0.42)
	tw.chain().tween_callback(func() -> void:
		if is_instance_valid(zb):
			ZombieSiegeTraits.emit_zombie_died(zb)
			zb.queue_free()
	)

static func process_state(zb: ZombieBase, delta: float) -> bool:
	var phase: String = str(zb.trait_state.get("rappler_phase", "init"))
	if phase == "blown": return false
	var ft: float = float(zb.trait_state.get("rappler_fall_t", 0.0))
	if ft > 0.0:
		ft -= delta
		zb.trait_state["rappler_fall_t"] = maxf(0.0, ft)
		if zb.anim_sprite != null: zb.anim_sprite.speed_scale = 1.0
		if ft <= 0.0 and zb.anim_sprite != null:
			if zb.anim_sprite.sprite_frames != null and zb.anim_sprite.sprite_frames.has_animation("walk_alt"):
				zb.anim_sprite.play("walk_alt")
			zb._sync_anim_speed()
		return true
	if phase == "grounded": return false
	var grid: GridManager = zb._get_grid_manager()
	if phase == "init":
		if grid == null: return true
		var pick: Dictionary = _pick_target(zb, grid)
		var tpos: Vector2 = pick["pos"] as Vector2
		zb.trait_state["rappler_target_gp"] = pick["gp"]
		zb.trait_state["rappler_target_pos"] = tpos
		zb.trait_state["rappler_phase"] = "telegraph"
		zb.trait_state["rappler_t"] = TELEGRAPH_SEC
		zb.position = Vector2(tpos.x, tpos.y - DROP_HEIGHT)
		if zb.get_parent() != null:
			zb.trait_state["rappler_reticle"] = ZombiePansidongFx.spawn_reticle(zb.get_parent(), tpos)
		Sfx.play("yeti_alert", 0.14, -5.0)
		return true
	var tpos2: Vector2 = zb.trait_state.get("rappler_target_pos", zb.position) as Vector2
	var tgp: Vector2i = zb.trait_state.get("rappler_target_gp", Vector2i(3, zb.row)) as Vector2i
	var rem: float = float(zb.trait_state.get("rappler_t", 0.0)) - delta
	zb.trait_state["rappler_t"] = rem
	if phase == "telegraph":
		zb.position = Vector2(tpos2.x, tpos2.y - DROP_HEIGHT)
		if rem <= 0.0:
			zb.trait_state["rappler_phase"] = "descend"
			zb.trait_state["rappler_t"] = DESCEND_SEC
		return true
	if phase == "descend":
		var u: float = clampf(1.0 - rem / DESCEND_SEC, 0.0, 1.0)
		zb.position = Vector2(tpos2.x, lerpf(tpos2.y - DROP_HEIGHT, tpos2.y - AMBUSH_HOVER_Y, u))
		if u >= 0.45 and zb.get_tree() != null:
			var umb: UmbrellaLeaf = UmbrellaLeaf.find_protector_for_cell(zb.get_tree(), tgp)
			if umb != null:
				umb.on_projectile_deflected(tpos2)
				_knock_away_kill(zb, 1.0); return true
		if rem <= 0.0:
			zb.trait_state["rappler_phase"] = "ambush"
			zb.trait_state["rappler_t"] = AMBUSH_SEC
			zb.position = Vector2(tpos2.x, tpos2.y - AMBUSH_HOVER_Y)
		return true
	if phase == "ambush":
		zb.position = Vector2(tpos2.x, tpos2.y - AMBUSH_HOVER_Y)
		if rem <= 0.0:
			_execute_ambush_and_land(zb, grid, tgp, tpos2)
		return true
	return false

static func _execute_ambush_and_land(zb: ZombieBase, grid: GridManager, tgp: Vector2i, tpos: Vector2) -> void:
	clear_reticle(zb); remove_rope(zb)
	if grid != null:
		var cell: Cell = grid.get_cell(tgp.y, tgp.x)
		var target: Node2D = (cell.current_plant as Node2D) if (cell != null and cell.is_occupied and is_instance_valid(cell.current_plant)) else null
		if target != null and bool(target.get("is_active")):
			if target.has_method("take_damage"):
				target.call("take_damage", AMBUSH_DMG * zb.custom_dmg_mult, zb)
			if is_instance_valid(target) and bool(target.get("is_active")):
				target.set("attack_timer", float(target.get("attack_timer")) + AMBUSH_DELAY_SEC)
			ZombieAttackFX.spawn_silk_shot(zb, target, false)
	zb.position = Vector2(minf(1140.0, tpos.x + 34.0), tpos.y)
	zb.speed = 22.0 * zb.custom_speed_mult
	zb.trait_state["rappler_phase"] = "grounded"
	zb.trait_state["vaulted"] = true
	if zb.anim_sprite != null and zb.anim_sprite.sprite_frames != null:
		if zb.anim_sprite.sprite_frames.has_animation("fall"):
			zb.anim_sprite.play("fall"); zb.anim_sprite.speed_scale = 1.0
			zb.trait_state["rappler_fall_t"] = 0.56
		elif zb.anim_sprite.sprite_frames.has_animation("walk_alt"):
			zb.anim_sprite.play("walk_alt")

static func on_blover_gust(zb: ZombieBase) -> bool:
	if not is_airborne(zb): return false
	Sfx.play("balloon_pop", 0.08, -2.0)
	_knock_away_kill(zb, 1.0)
	return true

static func on_burn_hit(zb: ZombieBase) -> void:
	if not is_airborne(zb): return
	var tpos: Vector2 = zb.trait_state.get("rappler_target_pos", zb.position) as Vector2
	clear_reticle(zb); remove_rope(zb)
	zb.position = Vector2(minf(1140.0, tpos.x + 24.0), tpos.y)
	zb.speed = 22.0 * zb.custom_speed_mult
	zb.trait_state["rappler_phase"] = "grounded"
	zb.trait_state["vaulted"] = true
	if zb.get_parent() != null:
		FeedbackFX.spawn_hit_spark(zb.get_parent(), zb.position + Vector2(0.0, -24.0), Color(1.0, 0.56, 0.16))
	zb.apply_stun(1.2, "burn")
	if zb.anim_sprite != null and zb.anim_sprite.sprite_frames != null:
		if zb.anim_sprite.sprite_frames.has_animation("fall"):
			zb.anim_sprite.play("fall"); zb.anim_sprite.speed_scale = 1.0
			zb.trait_state["rappler_fall_t"] = 0.56
		elif zb.anim_sprite.sprite_frames.has_animation("walk_alt"):
			zb.anim_sprite.play("walk_alt")

static func on_death(zb: ZombieBase) -> void:
	clear_reticle(zb); remove_rope(zb)
