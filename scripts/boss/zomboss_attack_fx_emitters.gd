extends RefCounted
class_name ZombossAttackFXEmitters

## 僵王博士砸车 / 火球 / 冰球原版粒子特效配方发射器（零 Autoload 静态引用）
## 按原版 PvZ1 particles/*.xml 构建弹坑、尘浪、三层爆炸、残骸、吐息、拖尾与元素反制蒸汽


static func set_rv_shadow(parent: Node, center: Vector2, progress: float) -> void:
	var fx := ZombossAttackFX.ensure(parent)
	if fx != null: fx.set_rv_shadow(center, progress)


static func clear_rv_shadow(parent: Node) -> void:
	if parent == null or not is_instance_valid(parent): return
	var fx := parent.get_node_or_null("ZombossAttackFX") as ZombossAttackFX
	if fx != null: fx.clear_rv_shadow()


static func _pt(fx: ZombossAttackFX, tex: Texture2D, pos: Vector2, vel: Vector2, s0: float, s1: float, dur: float, alpha: float = 0.9, frames: int = 1, fi: int = 0, grav: float = 0.0, drag: float = 0.0, rot: float = 0.0, vrot: float = 0.0, tint: Color = Color.WHITE, add: bool = false, floor_y: float = 99999.0, bnc: float = 0.0) -> void:
	fx.add_particle({"tex": tex, "pos": pos, "vel": vel, "scale0": s0, "scale1": s1, "dur": dur, "alpha": alpha, "frames": frames, "frame_idx": fi, "gravity": grav, "drag": drag, "rot": rot, "vrot": vrot, "tint": tint, "additive": add, "floor_y": floor_y, "bounce": bnc})


static func spawn_rv_impact(parent: Node, center: Vector2, _cells: Array[Vector2i], _grid: GridManager, all_blocked: bool = false) -> void:
	var fx := ZombossAttackFX.ensure(parent)
	if fx == null: return
	fx.clear_rv_shadow(); fx.record_event("rv_impact")
	fx.add_decal({"tex": ZombossAttackFX.load_fx_tex("blast_mark"), "pos": center + Vector2(0.0, 12.0), "scale": 0.75 if all_blocked else 1.65, "alpha": 0.55 if all_blocked else 0.86, "dur": 3.2, "fade_in": 0.04, "key": "blast_mark"})
	var dust := ZombossAttackFX.load_fx_tex("dust_puffs")
	for side: float in [-1.0, 1.0]:
		for _i: int in range(11):
			_pt(fx, dust, center + Vector2(side * randf_range(26.0, 118.0), randf_range(-16.0, 32.0)), Vector2(side * randf_range(85.0, 240.0), randf_range(-52.0, 12.0)), randf_range(0.85, 1.25), randf_range(1.65, 2.35), randf_range(0.45, 0.72), randf_range(0.60, 0.90), 3, randi() % 3, 0.0, 2.4, randf_range(0.0, TAU), randf_range(-3.6, 3.6), Color(0.95, 0.88, 0.74))
	_pt(fx, ZombossAttackFX.load_fx_tex("boss_explosion_1"), center + Vector2(0.0, -8.0), Vector2.ZERO, 1.15, 2.55, 0.42, 0.92, 1, 0, 0.0, 0.0, 0.0, 0.0, Color.WHITE, true)
	_pt(fx, ZombossAttackFX.load_fx_tex("boss_explosion_2"), center + Vector2(0.0, -14.0), Vector2.ZERO, 0.95, 2.15, 0.48, 0.95)
	_pt(fx, ZombossAttackFX.load_fx_tex("boss_explosion_3"), center + Vector2(0.0, -12.0), Vector2.ZERO, 0.80, 2.25, 0.56, 0.88, 1, 0, 0.0, 0.0, 0.0, randf_range(-0.6, 0.6))
	var cloud := ZombossAttackFX.load_fx_tex("explosion_cloud")
	for _i: int in range(12):
		var ang := randf_range(0.0, TAU); var spd := randf_range(95.0, 260.0)
		_pt(fx, cloud, center + Vector2(randf_range(-42.0, 42.0), randf_range(-20.0, 18.0)), Vector2(cos(ang) * spd, sin(ang) * spd * 0.55 - 40.0), randf_range(0.65, 1.05), randf_range(1.25, 1.85), randf_range(0.55, 0.85), randf_range(0.65, 0.90), 1, 0, 0.0, 2.8, randf_range(0.0, TAU), randf_range(-2.8, 2.8), Color(0.95, 0.78, 0.58))
	var smoke := ZombossAttackFX.load_fx_tex("zamboni_smoke")
	for _i: int in range(8):
		_pt(fx, smoke, center + Vector2(randf_range(-65.0, 65.0), randf_range(-10.0, 20.0)), Vector2(randf_range(-26.0, 32.0), randf_range(-78.0, -34.0)), randf_range(1.1, 1.6), randf_range(2.2, 3.0), randf_range(0.75, 1.25), 0.72, 3, randi() % 3, -18.0, 0.0, randf_range(0.0, TAU), randf_range(-2.2, 2.2))
	var debris := ZombossAttackFX.load_fx_tex("zomboss_debris")
	for i: int in range(10):
		_pt(fx, debris, center + Vector2(randf_range(-56.0, 56.0), randf_range(-16.0, 12.0)), Vector2(randf_range(-260.0, 260.0), randf_range(-380.0, -180.0)), randf_range(0.62, 0.88), randf_range(0.58, 0.82), randf_range(0.85, 1.30), 1.0, 5, i % 5, 780.0, 0.0, randf_range(0.0, TAU), randf_range(-11.0, 11.0), Color.WHITE, false, center.y + randf_range(18.0, 48.0), 0.42)
	_pt(fx, ZombossAttackFX.load_part_tex("zombie_boss_rvwheel"), center + Vector2(randf_range(-36.0, 24.0), -8.0), Vector2(randf_range(-220.0, -90.0), randf_range(-390.0, -280.0)), 1.0, 0.96, 1.35, 1.0, 1, 0, 820.0, 0.0, 0.0, -13.0, Color.WHITE, false, center.y + 38.0, 0.52)


static func spawn_orb_breath(parent: Node, mouth_pos: Vector2, orb_type: String) -> void:
	var fx := ZombossAttackFX.ensure(parent)
	if fx == null: return
	var is_fire := orb_type == "fire"
	fx.record_event("fire_breath" if is_fire else "ice_breath")
	var main_tex := ZombossAttackFX.load_fx_tex("fireball_particles" if is_fire else "iceball_particles")
	for _i: int in range(22):
		_pt(fx, main_tex, mouth_pos + Vector2(randf_range(-26.0, 18.0), randf_range(-28.0, 28.0)), Vector2(randf_range(-270.0, -95.0), randf_range(-78.0, 78.0)), randf_range(0.50, 0.78), randf_range(1.05, 1.48), randf_range(0.32, 0.58), randf_range(0.76, 0.98), 4, randi() % 2, 0.0, 1.8, randf_range(-0.35, 0.35), randf_range(-1.6, 1.6))
	if is_fire:
		var ember := ZombossAttackFX.load_fx_tex("fireball_ember")
		for _i: int in range(16):
			_pt(fx, ember, mouth_pos + Vector2(randf_range(-24.0, 16.0), randf_range(-30.0, 30.0)), Vector2(randf_range(-240.0, -70.0), randf_range(-120.0, 120.0)), randf_range(1.8, 3.4), 0.4, randf_range(0.35, 0.65), 0.95, 1, 0, 0.0, 0.0, 0.0, 0.0, Color(1.0, 0.78, 0.34), true)
	else:
		var snow := ZombossAttackFX.load_fx_tex("snowflakes"); var sp := ZombossAttackFX.load_fx_tex("snow_particles")
		for _i: int in range(14):
			_pt(fx, snow, mouth_pos + Vector2(randf_range(-24.0, 16.0), randf_range(-28.0, 28.0)), Vector2(randf_range(-250.0, -85.0), randf_range(-90.0, 90.0)), randf_range(0.75, 1.35), randf_range(0.45, 0.85), randf_range(0.42, 0.70), 0.92, 3, randi() % 3, 95.0, 0.0, randf_range(0.0, TAU), randf_range(-8.0, 8.0), Color.WHITE, true)
		for _i: int in range(10):
			_pt(fx, sp, mouth_pos + Vector2(randf_range(-18.0, 14.0), randf_range(-24.0, 24.0)), Vector2(randf_range(-220.0, -60.0), randf_range(-110.0, 110.0)), randf_range(1.1, 1.7), 0.5, randf_range(0.35, 0.62), 0.95, 3, randi() % 3, 180.0, 0.0, randf_range(0.0, TAU), randf_range(-9.0, 9.0), Color.WHITE, true)


static func spawn_orb_form_tick(parent: Node, pos: Vector2, orb_type: String) -> void:
	var fx := ZombossAttackFX.ensure(parent)
	if fx == null: return
	var is_fire := orb_type == "fire"
	var off := Vector2(randf_range(-62.0, 62.0), randf_range(-56.0, 56.0))
	_pt(fx, ZombossAttackFX.load_fx_tex("fireball_particles" if is_fire else "iceball_particles"), pos + off, -off * 1.9, 0.34, 0.62, 0.30, 0.78, 4, randi() % 2, 0.0, 0.0, randf_range(0.0, TAU), randf_range(-3.0, 3.0))
	var mote := ZombossAttackFX.load_fx_tex("fireball_ember" if is_fire else "snowflakes")
	for _i: int in range(2):
		var mo := Vector2(randf_range(-78.0, 78.0), randf_range(-66.0, 66.0))
		_pt(fx, mote, pos + mo, -mo * 2.3, 2.4 if is_fire else 1.05, 0.45, 0.32, 0.92, 1 if is_fire else 3, 0 if is_fire else randi() % 3, 0.0, 0.0, randf_range(0.0, TAU), randf_range(-6.0, 6.0), Color(1.0, 0.80, 0.32) if is_fire else Color.WHITE, true)


static func spawn_orb_roll_trail(parent: Node, pos: Vector2, orb_type: String, stamp_ground: bool) -> void:
	var fx := ZombossAttackFX.ensure(parent)
	if fx == null: return
	var is_fire := orb_type == "fire"
	if stamp_ground:
		fx.record_event("fire_trail" if is_fire else "ice_trail")
		fx.add_decal({"tex": ZombossAttackFX.load_fx_tex("fireball_ground" if is_fire else "iceball_ground"), "frames": 4, "frame_idx": randi() % 4, "pos": pos + Vector2(10.0, 36.0), "scale": randf_range(1.15, 1.55), "alpha": 0.94, "dur": 4.5, "fade_in": 0.06, "key": "fireball_ground" if is_fire else "iceball_ground"})
	_pt(fx, ZombossAttackFX.load_fx_tex("fireball_particles" if is_fire else "iceball_particles"), pos + Vector2(randf_range(16.0, 44.0), randf_range(-18.0, 26.0)), Vector2(randf_range(35.0, 88.0), randf_range(-38.0, -8.0) if is_fire else randf_range(-12.0, 28.0)), 0.48, 0.92, 0.42, 0.78, 4, randi() % 2, 0.0, 0.0, randf_range(-0.3, 0.3), randf_range(-2.2, 2.2))
	if is_fire:
		var ember := ZombossAttackFX.load_fx_tex("fireball_ember")
		for _i: int in range(3):
			_pt(fx, ember, pos + Vector2(randf_range(-10.0, 44.0), randf_range(-26.0, 30.0)), Vector2(randf_range(28.0, 110.0), randf_range(-95.0, -24.0)), randf_range(1.7, 3.0), 0.35, randf_range(0.32, 0.56), 0.95, 1, 0, 0.0, 0.0, 0.0, 0.0, Color(1.0, 0.74, 0.28), true)
		if randf() < 0.35:
			_pt(fx, ZombossAttackFX.load_fx_tex("zamboni_smoke"), pos + Vector2(28.0, -14.0), Vector2(36.0, -56.0), 0.85, 1.65, 0.62, 0.52, 3, randi() % 3, 0.0, 0.0, 0.0, randf_range(-2.5, 2.5))
	else:
		var snow := ZombossAttackFX.load_fx_tex("snowflakes")
		for _i: int in range(3):
			_pt(fx, snow, pos + Vector2(randf_range(8.0, 52.0), randf_range(-28.0, 26.0)), Vector2(randf_range(18.0, 72.0), randf_range(-18.0, 48.0)), randf_range(0.70, 1.25), randf_range(0.35, 0.68), randf_range(0.42, 0.72), 0.88, 3, randi() % 3, 90.0, 0.0, randf_range(0.0, TAU), randf_range(-8.0, 8.0), Color.WHITE, true)
		_pt(fx, ZombossAttackFX.load_fx_tex("snow_particles"), pos + Vector2(randf_range(12.0, 46.0), randf_range(-14.0, 24.0)), Vector2(randf_range(24.0, 68.0), randf_range(-48.0, -12.0)), 1.2, 0.4, 0.45, 0.90, 3, randi() % 3, 180.0, 0.0, randf_range(0.0, TAU), randf_range(-7.0, 7.0), Color.WHITE, true)


static func spawn_orb_crush(parent: Node, pos: Vector2, orb_type: String) -> void:
	var fx := ZombossAttackFX.ensure(parent)
	if fx == null: return
	var is_fire := orb_type == "fire"
	fx.record_event("fire_crush" if is_fire else "ice_crush")
	if is_fire:
		_pt(fx, ZombossAttackFX.load_fx_tex("boss_explosion_2"), pos, Vector2.ZERO, 0.55, 1.35, 0.30, 0.90, 1, 0, 0.0, 0.0, 0.0, 0.0, Color.WHITE, true)
		var fp := ZombossAttackFX.load_fx_tex("fireball_particles"); var em := ZombossAttackFX.load_fx_tex("fireball_ember")
		for _i: int in range(8):
			var ang := randf_range(0.0, TAU)
			_pt(fx, fp, pos, Vector2(cos(ang), sin(ang)) * randf_range(95.0, 210.0), 0.52, 0.95, 0.38, 0.90, 4, randi() % 2, 0.0, 2.4, ang, randf_range(-3.0, 3.0))
		for _i: int in range(12):
			var ang := randf_range(0.0, TAU)
			_pt(fx, em, pos, Vector2(cos(ang), sin(ang)) * randf_range(120.0, 280.0), 2.6, 0.4, 0.36, 0.95, 1, 0, 0.0, 0.0, 0.0, 0.0, Color(1.0, 0.78, 0.28), true)
	else:
		var splat := ZombossAttackFX.load_fx_tex("snow_splats"); var snow := ZombossAttackFX.load_fx_tex("snowflakes"); var ip := ZombossAttackFX.load_fx_tex("iceball_particles")
		for _i: int in range(4):
			_pt(fx, splat, pos + Vector2(randf_range(-20.0, 20.0), randf_range(-16.0, 16.0)), Vector2.ZERO, 1.1, 1.9, 0.36, 0.90, 4, randi() % 4, 0.0, 0.0, randf_range(0.0, TAU))
		for _i: int in range(12):
			var ang := randf_range(0.0, TAU)
			_pt(fx, snow, pos, Vector2(cos(ang), sin(ang)) * randf_range(95.0, 240.0), 1.0, 0.5, 0.46, 0.92, 3, randi() % 3, 160.0, 0.0, randf_range(0.0, TAU), randf_range(-9.0, 9.0), Color.WHITE, true)
		for _i: int in range(8):
			var ang := randf_range(0.0, TAU)
			_pt(fx, ip, pos, Vector2(cos(ang), sin(ang)) * randf_range(75.0, 175.0), 0.50, 0.90, 0.36, 0.85, 4, randi() % 2, 0.0, 2.4)
		for k: int in range(4):
			var ang := randf_range(-PI * 0.9, -PI * 0.1)
			_pt(fx, ZombossAttackFX.load_part_tex("zombie_boss_iceball_crystal%d" % ((k % 3) + 1)), pos, Vector2(cos(ang) * 190.0, sin(ang) * 230.0), 0.78, 0.65, 0.62, 1.0, 1, 0, 620.0, 0.0, randf_range(0.0, TAU), randf_range(-10.0, 10.0))


static func spawn_orb_death(parent: Node, pos: Vector2, orb_type: String, countered: bool) -> void:
	var fx := ZombossAttackFX.ensure(parent)
	if fx == null: return
	var is_fire := orb_type == "fire"
	fx.record_event(("fire_counter" if countered else "fire_death") if is_fire else ("ice_counter" if countered else "ice_death"))
	if is_fire:
		var fp := ZombossAttackFX.load_fx_tex("fireball_particles"); var em := ZombossAttackFX.load_fx_tex("fireball_ember")
		for i: int in range(20):
			var ang := float(i) * (TAU / 20.0) + randf_range(-0.18, 0.18)
			_pt(fx, fp, pos + Vector2(cos(ang), sin(ang)) * 18.0, Vector2(cos(ang), sin(ang)) * randf_range(160.0, 310.0), randf_range(0.60, 0.92), randf_range(1.1, 1.7), randf_range(0.45, 0.72), 0.92, 4, i % 2, 0.0, 2.1, ang, -4.8)
		for k: int in range(5):
			var a := float(k) * (TAU / 5.0)
			_pt(fx, ZombossAttackFX.load_jalapeno_frame(k % 4), pos + Vector2(cos(a), sin(a)) * 48.0, Vector2.ZERO, 0.85, 1.25, 0.42, 0.92, 1, 0, 0.0, 0.0, 0.0, 0.0, Color.WHITE, true)
		_pt(fx, ZombossAttackFX.load_fx_tex("boss_explosion_1"), pos, Vector2.ZERO, 0.8, 1.9, 0.34, 0.88, 1, 0, 0.0, 0.0, 0.0, 0.0, Color.WHITE, true)
		_pt(fx, ZombossAttackFX.load_fx_tex("boss_explosion_2"), pos, Vector2.ZERO, 0.65, 1.5, 0.38, 0.90)
		for _i: int in range(18):
			var ang := randf_range(0.0, TAU)
			_pt(fx, em, pos, Vector2(cos(ang), sin(ang)) * randf_range(120.0, 340.0), randf_range(2.0, 3.6), 0.4, 0.50, 0.96, 1, 0, 0.0, 0.0, 0.0, 0.0, Color(1.0, 0.78, 0.30), true)
	else:
		var snow := ZombossAttackFX.load_fx_tex("snowflakes"); var sp := ZombossAttackFX.load_fx_tex("snow_particles"); var splat := ZombossAttackFX.load_fx_tex("snow_splats")
		for i: int in range(42):
			var ang := randf_range(0.0, TAU); var spd := randf_range(90.0, 310.0)
			_pt(fx, snow, pos + Vector2(randf_range(-28.0, 28.0), randf_range(-28.0, 28.0)), Vector2(cos(ang) * spd, sin(ang) * spd), randf_range(0.8, 1.55), randf_range(0.25, 0.55), randf_range(0.55, 0.92), 0.94, 3, i % 3, 170.0, 1.2, randf_range(0.0, TAU), randf_range(-10.0, 10.0), Color.WHITE, true)
		for i: int in range(12):
			var ang := randf_range(0.0, TAU)
			_pt(fx, ZombossAttackFX.load_part_tex("zombie_boss_iceball_crystal%d" % ((i % 3) + 1)) if i < 6 else sp, pos, Vector2(cos(ang), sin(ang)) * randf_range(130.0, 280.0), 0.92 if i < 6 else 1.5, 0.55, 0.68, 1.0, 1 if i < 6 else 3, 0 if i < 6 else i % 3, 520.0, 0.0, randf_range(0.0, TAU), randf_range(-11.0, 11.0))
		for _i: int in range(6):
			_pt(fx, splat, pos + Vector2(randf_range(-34.0, 34.0), randf_range(-26.0, 26.0)), Vector2.ZERO, 1.3, 2.3, 0.44, 0.88, 4, randi() % 4, 0.0, 0.0, randf_range(0.0, TAU))
	if countered: _spawn_steam_burst(fx, pos, is_fire)


static func _spawn_steam_burst(fx: ZombossAttackFX, pos: Vector2, with_frost: bool) -> void:
	var cloud := ZombossAttackFX.load_fx_tex("explosion_cloud"); var dust := ZombossAttackFX.load_fx_tex("dust_puffs")
	for i: int in range(14):
		var ang := randf_range(0.0, TAU)
		_pt(fx, cloud if i % 2 == 0 else dust, pos + Vector2(randf_range(-24.0, 24.0), randf_range(-20.0, 20.0)), Vector2(cos(ang) * randf_range(75.0, 195.0), sin(ang) * randf_range(50.0, 130.0) - 55.0), 0.85, 1.95, randf_range(0.62, 0.95), 0.86, 1 if i % 2 == 0 else 3, 0 if i % 2 == 0 else i % 3, 0.0, 2.0, 0.0, randf_range(-2.6, 2.6), Color(0.95, 0.98, 1.0))
	var ex_tex := ZombossAttackFX.load_fx_tex("snowflakes" if with_frost else "fireball_particles")
	for _i: int in range(18 if with_frost else 8):
		var ang := randf_range(0.0, TAU)
		_pt(fx, ex_tex, pos, Vector2(cos(ang), sin(ang)) * randf_range(115.0, 290.0), 1.25 if with_frost else 0.65, 0.45 if with_frost else 1.15, 0.65 if with_frost else 0.46, 0.94, 3 if with_frost else 4, randi() % 2, 140.0 if with_frost else 0.0, 0.0 if with_frost else 2.2, randf_range(0.0, TAU) if with_frost else ang, randf_range(-10.0, 10.0) if with_frost else 0.0, Color.WHITE, with_frost)
