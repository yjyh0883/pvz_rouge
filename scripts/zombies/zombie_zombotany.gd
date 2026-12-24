extends RefCounted
class_name ZombieZombotany

## 植物僵尸（Zombotany）核心行为助手（零 Autoload / 零 ZombieBase 静态引用，兼容 validate_data.gd）：
## - peashooter_zombie (zbot_peashooter): 周期性向左发射单颗敌方豌豆（坚果/南瓜头可阻挡）
## - gatling_zombie    (zbot_gatling):    周期性四连发敌方豌豆压制无防列
## - wallnut_zombie    (zbot_wallnut):    高护甲坚果头盾，配合 cracked1/cracked2 渐进裂纹
## - jalapeno_zombie   (zbot_jalapeno):   进场至中路或低血触发 1.2s 引信，引爆整行烈焰（击杀/眩晕可拆弹/缓引）

const TRAITS: Array[String] = ["zbot_peashooter", "zbot_gatling", "zbot_wallnut", "zbot_jalapeno"]
const PEA_SPEED := 285.0
# Baked walk sheets face left. Offsets measured relative to ZombieBase's origin.
const PEA_MUZZLE := Vector2(-40.0, -37.0)
const GATLING_MUZZLE := Vector2(-42.0, -38.0)
const PEA_DMG := 20.0
const PEA_CD := 1.65
const GATLING_DMG := 16.0
const GATLING_CD := 2.55
const GATLING_BURST := 4
const GATLING_GAP := 0.14
const JALAPENO_TRIGGER_X := 660.0
const JALAPENO_HP_RATIO := 0.45
const JALAPENO_FUSE_SEC := 1.2
const JALAPENO_ROW_DMG := 380.0
const JALAPENO_SFX_ID := "jalapeno_flame"


class _EnemyPeaNode extends Node2D:
	var row: int = 0
	var damage: float = PEA_DMG
	var caster_ref: WeakRef
	var board_ref: WeakRef
	var age: float = 0.0

	func _ready() -> void:
		z_index = 7
		add_to_group("zombotany_enemy_pea")
		var sprite := Sprite2D.new()
		sprite.texture = VisualAssets.get_texture("res://assets/effects/pea.png")
		sprite.scale = Vector2(0.86, 0.86)
		sprite.modulate = Color(1.0, 0.76, 0.58, 1.0)
		add_child(sprite)

	func _process(delta: float) -> void:
		var grid := board_ref.get_ref() as GridManager if board_ref != null else null
		if grid == null:
			queue_free()
			return
		var from_x := grid.to_local(global_position).x
		age += delta
		position.x -= PEA_SPEED * delta
		var to_x := grid.to_local(global_position).x
		var right_col := mini(GridManager.COLS - 1, floori((from_x - GridManager.GRID_START_X) / GridManager.CELL_SIZE.x))
		var left_col := maxi(0, floori((to_x - GridManager.GRID_START_X) / GridManager.CELL_SIZE.x))
		# Test every crossed cell, from the front line toward the house.
		for col in range(right_col, left_col - 1, -1):
			var center := grid.grid_to_world(row, col).x
			if from_x < center - 30.0 or to_x > center + 30.0:
				continue
			var target := grid.get_bite_target_at(row, col) as PlantBase
			if not _can_shoot(target):
				continue
			var attacker := caster_ref.get_ref() as Node if caster_ref != null else null
			target.take_damage(damage, attacker)
			if get_parent() != null and DisplayServer.get_name() != "headless":
				Sfx.play("splat", 0.10, -5.0)
				FeedbackFX.spawn_hit_spark(get_parent(), position, Color(0.45, 0.96, 0.32))
			queue_free()
			return
		if to_x <= 40.0 or age >= 5.5:
			queue_free()

	static func _can_shoot(target: PlantBase) -> bool:
		return is_instance_valid(target) and target.is_active and (target.plant_data == null or target.plant_data.plant_type != "trap")


class _RowFlameFx extends Node2D:
	var row_y: float = 0.0
	var elapsed: float = 0.0
	const DUR := 0.65

	func _process(delta: float) -> void:
		elapsed += delta
		if elapsed >= DUR: queue_free(); return
		queue_redraw()

	func _draw() -> void:
		var t := clampf(elapsed / DUR, 0.0, 1.0); var a := 1.0 - t * t
		var x0 := GridManager.GRID_START_X - 24.0; var w := GridManager.COLS * GridManager.CELL_SIZE.x + 48.0; var h := lerpf(72.0, 32.0, t)
		draw_rect(Rect2(x0, row_y - h * 0.5, w, h), Color(1.0, 0.30, 0.06, 0.72 * a))
		draw_rect(Rect2(x0, row_y - h * 0.28, w, h * 0.56), Color(1.0, 0.76, 0.16, 0.88 * a))
		for i in range(GridManager.COLS):
			var cx := GridManager.GRID_START_X + (float(i) + 0.5) * GridManager.CELL_SIZE.x
			var r := lerpf(36.0, 16.0, t) * (0.9 + 0.2 * sin(elapsed * 22.0 + float(i)))
			draw_circle(Vector2(cx, row_y - r * 0.35), r, Color(1.0, 0.48, 0.08, 0.65 * a))


static func _trait_id(zb: Node) -> String:
	if zb == null or not is_instance_valid(zb):
		return ""
	var zd := zb.get("zombie_data") as ZombieData
	return zd.trait_id if zd != null else ""


static func _state(zb: Node) -> Dictionary:
	return zb.get("trait_state") as Dictionary


static func on_spawn(zb: Node) -> void:
	var tr := _trait_id(zb)
	if not (tr in TRAITS):
		return
	var st := _state(zb)
	if tr == "zbot_peashooter":
		st["zbot_cd"] = 1.8
	elif tr == "zbot_gatling":
		st["zbot_cd"] = 2.2
		st["zbot_burst"] = 0
		st["zbot_gap"] = 0.0
	elif tr == "zbot_jalapeno":
		st["zbot_fuse_on"] = false
		st["zbot_fuse_t"] = JALAPENO_FUSE_SEC


static func blocks_bite(zb: Node) -> bool:
	return _trait_id(zb) in TRAITS


static func process_state(zb: Node, delta: float) -> Variant:
	var tr := _trait_id(zb)
	if not (tr in TRAITS) or not bool(zb.get("is_active")):
		return null
	var actor := zb as Node2D
	var grid := actor.get_tree().get_first_node_in_group("grid_manager") as GridManager
	if grid == null:
		return false
	var row := int(zb.get("row"))
	var board_x := grid.to_local(actor.global_position).x
	var target_col := _find_front_col(grid, row, board_x)
	var target_x := grid.grid_to_world(row, target_col).x if target_col >= 0 else -INF
	var blocked := board_x - target_x <= 50.0
	var hold := blocked
	if tr == "zbot_jalapeno":
		hold = _tick_jalapeno(actor, delta, blocked)
	elif tr != "zbot_wallnut":
		_tick_shooter(actor, grid, target_x, delta, tr == "zbot_gatling")
	_sync_braced_animation(actor, hold)
	return hold


static func _find_front_col(grid: GridManager, row: int, x: float) -> int:
	for col in range(GridManager.COLS - 1, -1, -1):
		if grid.grid_to_world(row, col).x <= x + 6.0 and _EnemyPeaNode._can_shoot(grid.get_bite_target_at(row, col) as PlantBase):
			return col
	return -1


static func _sync_braced_animation(zb: Node2D, hold: bool) -> void:
	var state := _state(zb)
	var sp := zb.get("anim_sprite") as AnimatedSprite2D
	if sp != null:
		if hold:
			sp.pause()
		elif bool(state.get("zbot_braced", false)):
			sp.play()
	state["zbot_braced"] = hold


static func _spawn_pea(zb: Node2D, grid: GridManager, dmg: float, target_x: float) -> void:
	var parent := zb.get_parent()
	if parent == null:
		return
	var pea := _EnemyPeaNode.new()
	pea.row = int(zb.get("row"))
	pea.damage = dmg * float(zb.get("custom_dmg_mult"))
	pea.caster_ref = weakref(zb)
	pea.board_ref = weakref(grid)
	pea.position = zb.position + (GATLING_MUZZLE if _trait_id(zb) == "zbot_gatling" else PEA_MUZZLE)
	var host := parent as Node2D
	var origin := grid.to_local(host.to_global(pea.position)) if host != null else pea.position
	if target_x > origin.x:
		# A close blocker can overlap the muzzle; don't create a shot behind it.
		origin.x = target_x
		pea.position = host.to_local(grid.to_global(origin)) if host != null else origin
	parent.add_child(pea)
	if zb.has_method("_play_sprite_nudge"):
		zb.call("_play_sprite_nudge", 4.0, 0.0)
	if DisplayServer.get_name() != "headless" and not (zb.has_method("is_hidden_in_fog") and bool(zb.call("is_hidden_in_fog"))):
		Sfx.play("throw", 0.08, -5.0)


static func _tick_shooter(zb: Node2D, grid: GridManager, target_x: float, delta: float, is_gatling: bool) -> void:
	if bool(zb.get("is_stunned")):
		return
	if zb.position.x > 1130.0 or zb.position.x < 90.0:
		return
	var st := _state(zb)
	if is_gatling:
		var burst := int(st.get("zbot_burst", 0))
		if burst > 0 and target_x == -INF:
			st["zbot_burst"] = 0
			burst = 0
		if burst > 0:
			var gap := float(st.get("zbot_gap", 0.0)) - delta
			st["zbot_gap"] = gap
			if gap <= 0.0:
				_spawn_pea(zb, grid, GATLING_DMG, target_x)
				st["zbot_burst"] = burst - 1
				st["zbot_gap"] = GATLING_GAP
			return
	var cd := float(st.get("zbot_cd", PEA_CD)) - delta
	st["zbot_cd"] = cd
	if cd > 0.0:
		return
	if target_x == -INF:
		st["zbot_cd"] = 0.5
		return
	if is_gatling:
		_spawn_pea(zb, grid, GATLING_DMG, target_x)
		st["zbot_burst"] = GATLING_BURST - 1
		st["zbot_gap"] = GATLING_GAP
		st["zbot_cd"] = GATLING_CD
	else:
		_spawn_pea(zb, grid, PEA_DMG, target_x)
		st["zbot_cd"] = PEA_CD
	return


static func _tick_jalapeno(zb: Node2D, delta: float, blocked: bool) -> bool:
	var st := _state(zb)
	var zd := zb.get("zombie_data") as ZombieData
	var max_hp := (zd.max_health if zd != null else 290.0) * float(zb.get("custom_hp_mult"))
	var hp := float(zb.get("current_health"))
	var fuse_on := bool(st.get("zbot_fuse_on", false))
	if not fuse_on:
		if blocked or zb.position.x <= JALAPENO_TRIGGER_X or hp <= max_hp * JALAPENO_HP_RATIO:
			fuse_on = true
			st["zbot_fuse_on"] = true
			st["zbot_fuse_t"] = JALAPENO_FUSE_SEC
			if DisplayServer.get_name() != "headless" and zb.get_parent() != null and not (zb.has_method("is_hidden_in_fog") and bool(zb.call("is_hidden_in_fog"))):
				FeedbackFX.spawn_floating_text(zb.get_parent(), zb.position + Vector2(0.0, -64.0), "引爆!", Color(1.0, 0.36, 0.14), 17)
			return true
		return false
	var t := float(st.get("zbot_fuse_t", JALAPENO_FUSE_SEC)) - delta
	st["zbot_fuse_t"] = t
	var sp := zb.get("anim_sprite") as AnimatedSprite2D
	var tc: Variant = zb.get("tint_comp")
	var k := 1.0 - clampf(t / JALAPENO_FUSE_SEC, 0.0, 1.0)
	var flash := 0.5 + 0.5 * sin(k * 28.0)
	if tc != null and sp != null:
		(tc as Object).call("set_factor", "zbot_fuse", Color(1.0 + 0.8 * flash, 0.65 - 0.3 * flash, 0.45 - 0.25 * flash, 1.0), sp)
	if t <= 0.0:
		_detonate_jalapeno(zb)
	return true


static func _detonate_jalapeno(zb: Node2D) -> void:
	if not bool(zb.get("is_active")):
		return
	zb.set("is_active", false)
	ZombieSpatialCache.invalidate()
	var row := int(zb.get("row"))
	var dmg := JALAPENO_ROW_DMG * float(zb.get("custom_dmg_mult"))
	var tree := zb.get_tree()
	var grid := tree.get_first_node_in_group("grid_manager") as GridManager if tree != null else null
	if grid != null:
		for pv in grid.get_plants_in_row(row):
			var p := pv as Node2D
			if p == null or not is_instance_valid(p) or not bool(p.get("is_active")):
				continue
			var pd := p.get("plant_data") as PlantData
			if pd != null and pd.plant_type == "trap":
				continue
			if p.has_method("take_damage"):
				var hp0 := float(p.get("current_health"))
				p.call("take_damage", dmg, zb)
				if is_instance_valid(p) and bool(p.get("is_active")) and p is PlantBase:
					PlantBadgePresenter.trigger_tier_reveal(p as PlantBase, 3.0)
					if DisplayServer.get_name() != "headless" and p.get_parent() != null:
						var dealt := maxf(0.0, hp0 - float(p.get("current_health")))
						if dealt > 0.0: FeedbackFX.spawn_floating_text(p.get_parent(), p.position + Vector2(0.0, -36.0), "-%.0f" % dealt, Color(1.0, 0.42, 0.16), 15)
	var parent := zb.get_parent()
	if parent != null:
		var fx := _RowFlameFx.new(); fx.row_y = zb.position.y + 8.0; fx.z_index = 14; parent.add_child(fx)
		if DisplayServer.get_name() != "headless":
			Sfx.play(JALAPENO_SFX_ID, 0.05, -1.0); FeedbackFX.shake_node(parent, 6.5, 0.26)
	var bus := tree.root.get_node_or_null("EventBus") if tree != null else null
	if bus != null: bus.emit_signal("zombie_died", zb)
	zb.queue_free()


static func on_death(zb: Node) -> void:
	if _trait_id(zb) == "zbot_jalapeno" and bool(_state(zb).get("zbot_fuse_on", false)):
		var z2d := zb as Node2D
		if z2d != null and z2d.get_parent() != null and DisplayServer.get_name() != "headless":
			FeedbackFX.spawn_floating_text(z2d.get_parent(), z2d.position + Vector2(0.0, -56.0), "拆弹!", Color(0.55, 0.96, 1.0), 15)
