extends RefCounted
class_name HeavyOrdnanceSuite

## 重装弹道 6 件套回归测试（HO-1 ~ HO-8）


static func _ok(r: Node, cond: bool, msg: String, extra: String = "") -> void:
	r.call("_ok", cond, msg, extra)


static func _spawn_plant(parent: Node, pid: String, row: int, col: int, grid: GridManager = null) -> PlantBase:
	var dr: Node = parent.get_node("/root/DataRegistry")
	var pd: PlantData = dr.call("get_plant", pid) as PlantData
	var sc: PackedScene = load("res://scenes/plants/%s.tscn" % pid) as PackedScene
	var p: PlantBase = sc.instantiate() as PlantBase
	p.grid_pos = Vector2i(col, row)
	p.position = grid.grid_to_world(row, col) if grid != null else Vector2(GridManager.GRID_START_X + col * GridManager.CELL_SIZE.x + 50.0, GridManager.GRID_START_Y + row * GridManager.CELL_SIZE.y + 57.0)
	p.setup(pd, 1, TerrainRule.TerrainType.GRASS, 0)
	parent.add_child(p)
	if grid != null:
		grid.place_plant(p, row, col)
	return p


static func _spawn_zombie(parent: Node, zid: String, row: int, pos_x: float) -> ZombieBase:
	var dr: Node = parent.get_node("/root/DataRegistry")
	var zd: ZombieData = dr.call("get_zombie", zid) as ZombieData
	var sc: PackedScene = load("res://scenes/zombies/%s.tscn" % zid) as PackedScene
	var z: ZombieBase = sc.instantiate() as ZombieBase
	z.row = row
	z.position = Vector2(pos_x, GridManager.GRID_START_Y + row * GridManager.CELL_SIZE.y + 57.0)
	z.setup(zd)
	parent.add_child(z)
	return z


static func _make_sandbox(r: Node) -> Dictionary:
	var holder: Node2D = Node2D.new()
	holder.name = "HeavyOrdnanceSandbox"
	r.add_child(holder)
	var grid: GridManager = GridManager.new()
	holder.add_child(grid)
	await r.get_tree().process_frame
	return {"holder": holder, "grid": grid}


static func _cleanup_sandbox(r: Node, sb: Dictionary) -> void:
	var h: Node = sb.get("holder") as Node
	if h != null and is_instance_valid(h):
		h.queue_free()
	var rd: Node = r.get_node("/root/RunData")
	rd.call("reset_run")
	HeavyOrdnanceService.reset_wave_counters()
	await r.get_tree().process_frame
	await r.get_tree().process_frame


static func run(r: Node) -> void:
	print("\n---------- 重装弹道 6 件套回归 ----------")
	await _test_ho1_data_and_synergy(r)
	await _test_ho2_straight_ballistic_drop(r)
	await _test_ho3_lobbed_counterweight(r)
	await _test_ho4_muzzle_brake_and_exclusions(r)
	await _test_ho5_caps_and_tungsten(r)
	await _test_ho6_sandbag_aura_and_crush(r)
	await _test_ho7_newton_gravity_apple(r)
	await _test_ho8_heavy_lob_scale_and_effort_anim(r)
	await _test_ho9_p0_fixes_and_combos(r)


static func _test_ho1_data_and_synergy(r: Node) -> void:
	var dr: Node = r.get_node("/root/DataRegistry")
	var expected_rar := {
		"lead_pea_clip": "common",
		"cast_iron_counterweight": "rare",
		"heavy_muzzle_brake": "rare",
		"tungsten_rifling": "epic",
		"frontline_anchor_sandbag": "rare",
		"newton_gravity_apple": "legend",
	}
	var all_ok: bool = true
	var bad: Array[String] = []
	for iid: String in expected_rar.keys():
		var it: ItemData = dr.call("get_item", iid) as ItemData
		if it == null:
			all_ok = false; bad.append(iid + ":missing"); continue
		if it.rarity != str(expected_rar[iid]) or it.price <= 0 or it.synergy_tags.is_empty():
			all_ok = false; bad.append(iid + ":meta")
		for st in it.synergy_tags:
			if not StatPipeline.TAG_NAMES.has(st):
				all_ok = false; bad.append(iid + ":tag_" + st)
		var tex: Texture2D = VisualAssets.get_texture(it.icon_path)
		if not ResourceLoader.exists(it.icon_path) or tex == null or tex.get_size() != Vector2(128, 128):
			all_ok = false; bad.append(iid + ":icon")
		if PostBattleLootHelper.can_offer_item(it, [iid]):
			all_ok = false; bad.append(iid + ":not_unique")
	var old_gone: bool = dr.call("get_item", "pressurized_spore_valve") == null
	var syn2: Dictionary = StatPipeline.get_tag_synergy_bonuses([], ["lead_pea_clip", "cast_iron_counterweight"])
	var syn3: Dictionary = StatPipeline.get_tag_synergy_bonuses([], ["lead_pea_clip", "cast_iron_counterweight", "tungsten_rifling"])
	var b2: Dictionary = syn2.get("bonuses", {}) as Dictionary
	var b3: Dictionary = syn3.get("bonuses", {}) as Dictionary
	var syn3_lbls: String = " | ".join(syn3.get("labels", []) as Array)
	var shooter_keep_ok: bool = ("shooter" in (dr.call("get_item", "lead_pea_clip") as ItemData).synergy_tags) \
		and ("shooter" in (dr.call("get_item", "cast_iron_counterweight") as ItemData).synergy_tags) \
		and ("shooter" in (dr.call("get_item", "tungsten_rifling") as ItemData).synergy_tags)
	var shooter_drop_ok: bool = (not ("shooter" in (dr.call("get_item", "heavy_muzzle_brake") as ItemData).synergy_tags)) \
		and (not ("shooter" in (dr.call("get_item", "newton_gravity_apple") as ItemData).synergy_tags))
	var syn_ok: bool = is_equal_approx(float(b2.get("damage_pct", 0.0)), 0.08) and is_equal_approx(float(b3.get("damage_pct", 0.0)), 0.15) and is_equal_approx(float(b3.get("crit_chance", 0.0)), 0.08) and not ("重弹伤×1.1" in syn3_lbls) and shooter_keep_ok and shooter_drop_ok
	_ok(r, all_ok and old_gone and syn_ok, "HO-1: 6件重装饰品资源/128x128图标/唯一性/旧气阀已移除/射手标签拆分/重装羁绊(2/3件)正常", "bad=%s old_gone=%s b2=%s b3=%s lbl=%s sk=%s sd=%s" % [str(bad), str(old_gone), str(b2), str(b3), syn3_lbls, str(shooter_keep_ok), str(shooter_drop_ok)])
	await r.get_tree().process_frame


static func _test_ho2_straight_ballistic_drop(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("reset_run")
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 9001)
	var sb: Dictionary = await _make_sandbox(r)
	var holder: Node2D = sb["holder"] as Node2D
	var grid: GridManager = sb["grid"] as GridManager
	var pea_p: Peashooter = _spawn_plant(holder, "peashooter", 2, 1, grid) as Peashooter
	await r.get_tree().process_frame
	var base_dmg: float = pea_p.get_effective_stat("attack_damage")
	rd.call("add_item", "lead_pea_clip")
	var heavy_dmg: float = pea_p.get_effective_stat("attack_damage")
	var eff_rng: float = pea_p._get_effective_range()
	var dmg_ok: bool = absf(heavy_dmg / maxf(1.0, base_dmg) - 1.24) < 0.03
	var rng_ok: bool = absf(eff_rng - 702.0) < 5.0
	var z_far: ZombieBase = _spawn_zombie(holder, "basic", 2, pea_p.position.x + 560.0)
	pea_p._shoot()
	await r.get_tree().process_frame
	var proj: ProjectileBase = null
	for p_v in r.get_tree().get_nodes_in_group("projectiles"):
		if is_instance_valid(p_v) and p_v is ProjectileBase:
			proj = p_v as ProjectileBase
			break
	var init_ok: bool = proj != null and not proj.is_lobbed and proj.custom_dir == Vector2.ZERO and proj.has_meta("_heavy_ballistic") and is_equal_approx(proj.armor_damage_mult, 1.15)
	var y0: float = proj.position.y if proj != null else 0.0
	for _i in range(30):
		await r.get_tree().process_frame
	var drop_ok: bool = proj != null and is_instance_valid(proj) and proj.position.y > y0 + 1.0 and proj.rotation > 0.0
	if proj != null and is_instance_valid(proj):
		proj.queue_free()
	z_far.queue_free()
	# 火炬树桩兼容性验证
	var torch: PlantBase = _spawn_plant(holder, "torchwood", 2, 2, grid)
	pea_p._shoot()
	await r.get_tree().process_frame
	var p2: ProjectileBase = null
	for p_v in r.get_tree().get_nodes_in_group("projectiles"):
		if is_instance_valid(p_v) and p_v is ProjectileBase:
			p2 = p_v as ProjectileBase
			break
	if p2 != null:
		p2.position = torch.position
		torch.call("_attack_process", 0.016)
	var torch_ok: bool = p2 != null and p2.damage_type_override == "burn"
	if p2 != null and is_instance_valid(p2):
		p2.queue_free()
	_ok(r, dmg_ok and rng_ok and init_ok and drop_ok and torch_ok,
		"HO-2: 铅芯豌豆夹平射重力下坠(非抛射)/+24%伤/射程702/+15%破甲/火炬点燃兼容",
		"dmg=%s rng=%.1f init=%s drop=%s torch=%s" % [str(dmg_ok), eff_rng, str(init_ok), str(drop_ok), str(torch_ok)])
	await _cleanup_sandbox(r, sb)


static func _test_ho3_lobbed_counterweight(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("reset_run")
	rd.call("start_brain_run", "ocd", ["kernel_pult", "melon_pult", "sunflower"], "day_frontyard", "normal", 9002)
	rd.call("add_item", "cast_iron_counterweight")
	var sb: Dictionary = await _make_sandbox(r)
	var holder: Node2D = sb["holder"] as Node2D
	var grid: GridManager = sb["grid"] as GridManager
	var kp: LobPult = _spawn_plant(holder, "kernel_pult", 1, 1, grid) as LobPult
	var mp: LobPult = _spawn_plant(holder, "melon_pult", 3, 1, grid) as LobPult
	var z1: ZombieBase = _spawn_zombie(holder, "basic", 1, kp.position.x + 360.0)
	var z2: ZombieBase = _spawn_zombie(holder, "basic", 3, mp.position.x + 360.0)
	await r.get_tree().process_frame
	var rng_ok: bool = absf(kp._get_effective_range() - 648.0) < 5.0
	var base_k_dmg: float = kp.plant_data.attack_damage
	var dmg_ok: bool = absf(kp.get_effective_stat("attack_damage") / maxf(1.0, base_k_dmg) - 1.28) < 0.05
	kp.call("_spawn_single_lob", true)
	mp.call("_spawn_single_lob", false)
	await r.get_tree().process_frame
	var k_ok: bool = false
	var m_ok: bool = false
	for p_v in r.get_tree().get_nodes_in_group("projectiles"):
		var pr: ProjectileBase = p_v as ProjectileBase
		if pr == null or not is_instance_valid(pr):
			continue
		var lob: Object = pr.get("_lob") as Object
		var dmult: float = float(lob.get("descent_speed_mult")) if lob != null else 1.0
		if pr.row == 1 and is_equal_approx(dmult, 1.20) and is_equal_approx(pr.splash_radius, 45.0) and is_equal_approx(pr.splash_damage_ratio, 0.40):
			k_ok = true
		if pr.row == 3 and is_equal_approx(dmult, 1.20) and pr.splash_radius >= 136.0:
			m_ok = true
		pr.queue_free()
	z1.queue_free(); z2.queue_free()
	_ok(r, rng_ok and dmg_ok and k_ok and m_ok,
		"HO-3: 铸铁抛投配重缩程648/+28%伤/下坠加速1.2x/玉米溅射45px/西瓜溅射×1.20",
		"rng=%s dmg=%s k=%s m=%s" % [str(rng_ok), str(dmg_ok), str(k_ok), str(m_ok)])
	await _cleanup_sandbox(r, sb)


static func _test_ho4_muzzle_brake_and_exclusions(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("reset_run")
	rd.call("start_brain_run", "ocd", ["fume_shroom", "puff_shroom", "sea_shroom", "gloom_shroom", "starfruit", "cattail"], "day_frontyard", "normal", 9003)
	for iid: String in HeavyOrdnanceService.ITEM_IDS:
		rd.call("add_item", iid)
	var sb: Dictionary = await _make_sandbox(r)
	var holder: Node2D = sb["holder"] as Node2D
	var grid: GridManager = sb["grid"] as GridManager
	var excl_ids: Array[String] = ["fume_shroom", "puff_shroom", "sea_shroom", "gloom_shroom", "starfruit", "cattail"]
	var excl_ok: bool = true
	var excl_bad: Array[String] = []
	var fume_rng: float = 0.0
	var gloom_rng: float = 0.0
	for i in range(excl_ids.size()):
		var pid: String = excl_ids[i]
		var p: PlantBase = _spawn_plant(holder, pid, i % 5, 1 + int(i / 5), grid)
		var prof: Dictionary = HeavyOrdnanceService.get_profile_for_data(p.plant_data, rd)
		var eff_i: float = HeavyEffortAnimHelper.get_effort_intensity(p, rd)
		if str(prof["category"]) != "" or not is_zero_approx(float(prof["weight_pct"])) or not is_equal_approx(float(prof["damage_mult"]), 1.0) or not is_equal_approx(float(prof["range_mult"]), 1.0) or not is_zero_approx(eff_i):
			excl_ok = false
			excl_bad.append(pid)
		if pid == "fume_shroom" and p.has_method("_get_effective_range"):
			fume_rng = float(p.call("_get_effective_range"))
		elif pid == "gloom_shroom" and p.has_method("_get_effective_range"):
			gloom_rng = float(p.call("_get_effective_range"))
	var rng_keep_ok: bool = absf(fume_rng - 400.0) < 2.0 and absf(gloom_rng - 160.0) < 2.0
	await _cleanup_sandbox(r, sb)

	# 仅装备重炮制退器，验证射手与投手数值、近距减速击退+1.2s ICD、远距不触发
	rd.call("start_brain_run", "ocd", ["peashooter", "melon_pult", "sunflower"], "day_frontyard", "normal", 90031)
	var sb2: Dictionary = await _make_sandbox(r)
	var h2: Node2D = sb2["holder"] as Node2D
	var g2: GridManager = sb2["grid"] as GridManager
	var pea_p: Peashooter = _spawn_plant(h2, "peashooter", 1, 1, g2) as Peashooter
	var mp: LobPult = _spawn_plant(h2, "melon_pult", 3, 1, g2) as LobPult
	await r.get_tree().process_frame
	var base_pea_dmg: float = pea_p.get_effective_stat("attack_damage")
	var base_mp_dmg: float = mp.get_effective_stat("attack_damage")
	rd.call("add_item", "heavy_muzzle_brake")
	var p_prof: Dictionary = HeavyOrdnanceService.get_profile_for_data(pea_p.plant_data, rd)
	var m_prof: Dictionary = HeavyOrdnanceService.get_profile_for_data(mp.plant_data, rd)
	var stat_ok: bool = is_equal_approx(float(p_prof["weight_pct"]), 0.35) and is_equal_approx(float(m_prof["weight_pct"]), 0.35) \
		and absf(pea_p.get_effective_stat("attack_damage") / maxf(1.0, base_pea_dmg) - 1.22) < 0.03 \
		and absf(mp.get_effective_stat("attack_damage") / maxf(1.0, base_mp_dmg) - 1.22) < 0.03 \
		and absf(pea_p._get_effective_range() - 720.0) < 5.0 \
		and absf(mp._get_effective_range() - 720.0) < 5.0

	var z_close: ZombieBase = _spawn_zombie(h2, "bucket", 1, pea_p.position.x + 220.0)
	var z_far: ZombieBase = _spawn_zombie(h2, "bucket", 1, pea_p.position.x + 500.0)
	pea_p._shoot()
	pea_p._shoot()
	await r.get_tree().process_frame
	var x0: float = z_close.position.x
	var fx0: float = z_far.position.x
	var projs: Array[ProjectileBase] = []
	for p_v in r.get_tree().get_nodes_in_group("projectiles"):
		if is_instance_valid(p_v) and p_v is ProjectileBase:
			projs.append(p_v as ProjectileBase)
	var close_slow_ok: bool = false
	var close_kb_ok: bool = false
	var icd_ok: bool = false
	var far_no_fx_ok: bool = false
	if projs.size() >= 2:
		projs[0].call("_hit_zombie", z_close)
		close_slow_ok = z_close.is_slowed and z_close.slow_amount >= 0.17
		close_kb_ok = z_close.position.x >= x0 + 9.5
		var x1: float = z_close.position.x
		HeavyOrdnanceService.on_projectile_hit(projs[0], z_close, 20.0, false)
		icd_ok = is_equal_approx(z_close.position.x, x1)
		projs[1].call("_hit_zombie", z_far)
		far_no_fx_ok = (not z_far.is_slowed) and is_equal_approx(z_far.position.x, fx0)
	for pr: ProjectileBase in projs:
		if is_instance_valid(pr):
			pr.queue_free()
	z_close.queue_free()
	z_far.queue_free()
	_ok(r, excl_ok and rng_keep_ok and stat_ok and close_slow_ok and close_kb_ok and icd_ok and far_no_fx_ok,
		"HO-4: 蘑菇/杨桃/猫尾全排除 + 重炮制退器(弹重+35%/伤+22%/射程720/近距减速18%+击退10px+ICD/远距不触发)",
		"excl=%s(%s) rng=%.0f/%.0f stat=%s sl=%s kb=%s icd=%s far=%s" % [str(excl_ok), str(excl_bad), fume_rng, gloom_rng, str(stat_ok), str(close_slow_ok), str(close_kb_ok), str(icd_ok), str(far_no_fx_ok)])
	await _cleanup_sandbox(r, sb2)


static func _test_ho5_caps_and_tungsten(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("reset_run")
	rd.call("start_brain_run", "ocd", ["peashooter", "melon_pult", "sunflower"], "day_frontyard", "normal", 9004)
	rd.call("add_item", "lead_pea_clip")
	rd.call("add_item", "tungsten_rifling")
	rd.call("add_item", "newton_gravity_apple")
	var sb: Dictionary = await _make_sandbox(r)
	var holder: Node2D = sb["holder"] as Node2D
	var grid: GridManager = sb["grid"] as GridManager
	var pea_p: Peashooter = _spawn_plant(holder, "peashooter", 2, 1, grid) as Peashooter
	await r.get_tree().process_frame
	var prof: Dictionary = HeavyOrdnanceService.get_profile_for_data(pea_p.plant_data, rd)
	var cap_ok: bool = float(prof["weight_pct"]) <= 1.8001 and pea_p._get_effective_range() >= 250.0
	var z_main: ZombieBase = _spawn_zombie(holder, "bucket", 2, 520.0)
	var z_adj: ZombieBase = _spawn_zombie(holder, "basic", 2, 558.0)
	var adj_hp0: float = z_adj.current_health
	pea_p._shoot()
	await r.get_tree().process_frame
	var pr: ProjectileBase = null
	for p_v in r.get_tree().get_nodes_in_group("projectiles"):
		if is_instance_valid(p_v) and p_v is ProjectileBase:
			pr = p_v as ProjectileBase
			break
	if pr != null:
		pr.position = z_main.position
		pr.call("_hit_zombie", z_main)
	var shrapnel_ok: bool = z_adj.current_health < adj_hp0
	# 钨钢投手眩晕
	var mp: LobPult = _spawn_plant(holder, "melon_pult", 4, 1, grid) as LobPult
	var z_lob: ZombieBase = _spawn_zombie(holder, "bucket", 4, 480.0)
	mp.call("_spawn_single_lob", false)
	await r.get_tree().process_frame
	var mp_proj: ProjectileBase = null
	for p_v in r.get_tree().get_nodes_in_group("projectiles"):
		if is_instance_valid(p_v) and p_v is ProjectileBase and (p_v as ProjectileBase).row == 4:
			mp_proj = p_v as ProjectileBase
			break
	if mp_proj != null:
		mp_proj.call("_hit_zombie", z_lob)
	var stun_ok: bool = z_lob.is_stunned
	for n in [z_main, z_adj, z_lob]:
		if is_instance_valid(n):
			n.queue_free()
	_ok(r, cap_ok and shrapnel_ok and stun_ok,
		"HO-5: 满叠弹重上限<=180%/射程下限250px/钨钢55px破片溅射/投手0.45s眩晕",
		"cap=%s(w=%.2f,r=%.1f) shrapnel=%s stun=%s" % [str(cap_ok), float(prof["weight_pct"]), pea_p._get_effective_range(), str(shrapnel_ok), str(stun_ok)])
	await _cleanup_sandbox(r, sb)


static func _test_ho6_sandbag_aura_and_crush(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("reset_run")
	rd.call("start_brain_run", "ocd", ["wallnut", "peashooter", "squash", "potato_mine"], "day_frontyard", "normal", 9005)
	var sb: Dictionary = await _make_sandbox(r)
	var holder: Node2D = sb["holder"] as Node2D
	var grid: GridManager = sb["grid"] as GridManager
	var nut: PlantBase = _spawn_plant(holder, "wallnut", 2, 2, grid)
	var pea_p: Peashooter = _spawn_plant(holder, "peashooter", 2, 1, grid) as Peashooter
	var sq: PlantBase = _spawn_plant(holder, "squash", 0, 1, grid)
	var pm: PlantBase = _spawn_plant(holder, "potato_mine", 4, 1, grid)
	await r.get_tree().process_frame
	var base_nut_hp: float = nut.get_effective_stat("max_health")
	var base_pea_dmg: float = pea_p.get_effective_stat("attack_damage")
	var base_pea_cd: float = pea_p.get_effective_stat("attack_cooldown")
	var base_sq_dmg: float = sq.get_effective_stat("explosion_damage")
	var base_pm_dmg: float = pm.get_effective_stat("explosion_damage")

	rd.call("add_item", "frontline_anchor_sandbag")
	var no_aura_ok: bool = is_equal_approx(pea_p.get_effective_stat("attack_damage"), base_pea_dmg)
	# 含防御(2)羁绊(+25%生命) × 沙袋自身(×1.30生命) = 1.625x
	var sandbag_hp_mult: float = HeavyOrdnanceService.get_plant_stat_mult(nut, "max_health", rd)
	var nut_hp_ratio: float = nut.get_effective_stat("max_health") / maxf(1.0, base_nut_hp)
	var nut_hp_ok: bool = is_equal_approx(sandbag_hp_mult, 1.30) and absf(nut_hp_ratio - 1.25 * 1.30) < 0.03
	var crush_ok: bool = is_equal_approx(sq.get_effective_stat("explosion_damage") / maxf(1.0, base_sq_dmg), 1.30) and is_equal_approx(pm.get_effective_stat("explosion_damage") / maxf(1.0, base_pm_dmg), 1.30)
	# 抗重击碾压
	nut.max_effective_health = nut.get_effective_stat("max_health")
	nut.current_health = nut.max_effective_health
	var capped: float = HeavyOrdnanceService.cap_defender_crush_damage(nut, 9999.0, rd)
	var anti_crush_ok: bool = capped < nut.max_effective_health * 0.55

	# 加铅芯豌豆夹后（weight=0.35>=0.30），重装(2)伤+8% × 铅芯(1.24) × 沙袋后排(1.12)
	rd.call("add_item", "lead_pea_clip")
	var w_prof: Dictionary = HeavyOrdnanceService.get_profile_for_data(pea_p.plant_data, rd)
	var expected_mult: float = 1.08 * float(w_prof["damage_mult"]) * 1.12
	var actual_ratio: float = pea_p.get_effective_stat("attack_damage") / maxf(1.0, base_pea_dmg)
	var aura_dmg_ok: bool = absf(actual_ratio - expected_mult) < 0.04 and absf(actual_ratio - 1.08 * 1.24 * 1.12) < 0.04
	var aura_cd_ok: bool = pea_p.get_effective_stat("attack_cooldown") < base_pea_cd * 0.94
	_ok(r, no_aura_ok and nut_hp_ok and crush_ok and anti_crush_ok and aura_dmg_ok and aura_cd_ok,
		"HO-6: 前线锚定沙袋坚果+30%血/抗碾压/窝瓜&土豆雷+30%伤/后排重弹+12%伤+8%速",
		"no_aura=%s hp=%s(%.2f) crush=%s antic=%s admg=%s(%.3f vs %.3f) acd=%s" % [str(no_aura_ok), str(nut_hp_ok), nut_hp_ratio, str(crush_ok), str(anti_crush_ok), str(aura_dmg_ok), actual_ratio, expected_mult, str(aura_cd_ok)])
	await _cleanup_sandbox(r, sb)


static func _test_ho7_newton_gravity_apple(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("reset_run")
	rd.call("start_brain_run", "ocd", ["peashooter", "sunflower", "wallnut"], "day_frontyard", "normal", 9006)
	rd.call("add_item", "newton_gravity_apple")
	var sb: Dictionary = await _make_sandbox(r)
	var holder: Node2D = sb["holder"] as Node2D
	var grid: GridManager = sb["grid"] as GridManager
	var pea_p: Peashooter = _spawn_plant(holder, "peashooter", 2, 1, grid) as Peashooter
	await r.get_tree().process_frame
	# 验证重量独立增伤 (weight=0.50 -> 1 + 5*0.04 = 1.20)
	var prof: Dictionary = HeavyOrdnanceService.get_profile_for_data(pea_p.plant_data, rd)
	var scale_ok: bool = absf(float(prof["damage_mult"]) - 1.20) < 0.02
	# 验证第5发必暴
	var fifth_crit_ok: bool = false
	for i in range(5):
		pea_p._shoot()
	await r.get_tree().process_frame
	for p_v in r.get_tree().get_nodes_in_group("projectiles"):
		if bool(p_v.get_meta("heavy_guaranteed_crit", false)):
			fifth_crit_ok = true
		p_v.queue_free()
	# 验证微重力区减速20%、禁跳、击落气球
	var z_pole: ZombieBase = _spawn_zombie(holder, "polevault", 2, 520.0)
	var z_bal: ZombieBase = _spawn_zombie(holder, "balloon", 2, 535.0)
	var zone: HeavyGravityZone = HeavyGravityZone.spawn(holder, Vector2(525.0, z_pole.position.y), 2)
	await r.get_tree().process_frame
	await r.get_tree().process_frame
	var slow_ok: bool = is_equal_approx(z_pole.speed_factors.get_product(), 0.80) or z_pole.speed_factors.get_product() <= 0.81
	var no_vault_ok: bool = not ZombieTraits.on_before_bite(z_pole, pea_p)
	var pop_ok: bool = not ZombieExtendedTraits.is_flying(z_bal)
	var zone_ok: bool = zone != null and is_instance_valid(zone)
	z_pole.queue_free(); z_bal.queue_free()
	_ok(r, scale_ok and fifth_crit_ok and zone_ok and slow_ok and no_vault_ok and pop_ok,
		"HO-7: 牛顿引力苹果重量增伤(+4%/10%,封顶60%)/第5发必暴/微重力区减速20%+禁跳+击落气球",
		"sc=%s c5=%s z=%s sl=%s nv=%s pop=%s" % [str(scale_ok), str(fifth_crit_ok), str(zone_ok), str(slow_ok), str(no_vault_ok), str(pop_ok)])
	await _cleanup_sandbox(r, sb)


static func _test_ho8_heavy_lob_scale_and_effort_anim(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	rd.call("reset_run")
	rd.call("start_brain_run", "ocd", ["peashooter", "melon_pult", "kernel_pult"], "day_frontyard", "normal", 9008)
	var sb: Dictionary = await _make_sandbox(r)
	var holder: Node2D = sb["holder"] as Node2D
	var grid: GridManager = sb["grid"] as GridManager
	var pea_p: Peashooter = _spawn_plant(holder, "peashooter", 0, 1, grid) as Peashooter
	var mp: LobPult = _spawn_plant(holder, "melon_pult", 2, 1, grid) as LobPult
	var kp: LobPult = _spawn_plant(holder, "kernel_pult", 4, 1, grid) as LobPult
	var z: ZombieBase = _spawn_zombie(holder, "bucket", 2, mp.position.x + 300.0)
	var zk: ZombieBase = _spawn_zombie(holder, "bucket", 4, kp.position.x + 280.0)
	await r.get_tree().process_frame
	var base_int_ok: bool = is_zero_approx(HeavyEffortAnimHelper.get_effort_intensity(pea_p, rd)) and is_zero_approx(HeavyEffortAnimHelper.get_effort_intensity(mp, rd))
	rd.call("add_item", "lead_pea_clip")
	rd.call("add_item", "cast_iron_counterweight")
	var mid_int_ok: bool = HeavyEffortAnimHelper.get_effort_intensity(pea_p, rd) > 0.0 and HeavyEffortAnimHelper.get_effort_intensity(mp, rd) > 0.0
	mp.call("_spawn_single_lob", false)
	kp.call("_spawn_single_lob", true)
	await r.get_tree().process_frame
	var m_sc_ok: bool = false
	var k_sc_ok: bool = false
	for p_v in r.get_tree().get_nodes_in_group("projectiles"):
		var pr: ProjectileBase = p_v as ProjectileBase
		if pr == null or not is_instance_valid(pr):
			continue
		var lob: Object = pr.get("_lob") as Object
		var sh_sc: float = float(lob.get("shadow_scale")) if lob != null else 1.0
		if pr.row == 2 and pr.scale.x >= 1.38 and sh_sc >= 1.25:
			m_sc_ok = true
		if pr.row == 4 and pr.scale.x >= 1.38 and sh_sc >= 1.25:
			k_sc_ok = true
		pr.queue_free()
	rd.call("add_item", "tungsten_rifling")
	rd.call("add_item", "newton_gravity_apple")
	mp.call("_spawn_single_lob", false)
	await r.get_tree().process_frame
	var full_sc_ok: bool = false
	for p_v in r.get_tree().get_nodes_in_group("projectiles"):
		var pr: ProjectileBase = p_v as ProjectileBase
		if pr != null and is_instance_valid(pr) and pr.row == 2 and pr.scale.x >= 1.60:
			full_sc_ok = true
		if pr != null and is_instance_valid(pr):
			pr.queue_free()
	var fired := {"ok": false}
	var shader_ok: bool = HeavyEffortAnimHelper.get_strain_shader() != null
	var strain_ok: bool = HeavyEffortAnimHelper.play_shooter_strain_and_shoot(pea_p, func() -> void: fired["ok"] = true)
	for _j in range(4):
		await r.get_tree().process_frame
	var pea_mat: ShaderMaterial = pea_p.anim_sprite.material as ShaderMaterial
	var mat_ok: bool = pea_mat != null and pea_mat.shader == HeavyEffortAnimHelper.get_strain_shader() and float(pea_mat.get_shader_parameter("flush_amount")) > 0.0
	var sp_p: Peashooter = _spawn_plant(holder, "snow_pea", 3, 1, grid) as Peashooter
	HeavyEffortAnimHelper.play_shooter_strain_and_shoot(sp_p, func() -> void: pass)
	var sp_mat: ShaderMaterial = sp_p.anim_sprite.material as ShaderMaterial
	var pea_mid: Color = pea_mat.get_shader_parameter("flush_mid") as Color if (pea_mat != null and pea_mat.get_shader_parameter("flush_mid") is Color) else Color(0.95, 0.19, 0.11)
	var sp_mid: Color = sp_mat.get_shader_parameter("flush_mid") as Color if (sp_mat != null and sp_mat.get_shader_parameter("flush_mid") is Color) else Color.BLACK
	var flush_col_ok: bool = (pea_mid.r > pea_mid.g) and (sp_mid.g > sp_mid.r and sp_mid.g > sp_mid.b)
	var recoil_ok: bool = HeavyEffortAnimHelper.play_shooter_heavy_recoil(pea_p, false)
	var lob_w_ok: bool = HeavyEffortAnimHelper.play_lob_windup_strain(mp) > 0.0
	HeavyEffortAnimHelper.play_lob_release_heave(mp)
	# 验证模仿者植物不被覆盖 shader
	var im_p: Peashooter = _spawn_plant(holder, "peashooter", 1, 1, grid) as Peashooter
	im_p.is_imitater_copy = true
	BodyShaderHelper.apply_imitater_shader(im_p.anim_sprite)
	var im_mat_before: Material = im_p.anim_sprite.material
	HeavyEffortAnimHelper.play_shooter_strain_and_shoot(im_p, func() -> void: pass)
	var im_keep_ok: bool = im_p.anim_sprite.material == im_mat_before
	for _i in range(4):
		await r.get_tree().process_frame
	z.queue_free(); zk.queue_free(); sp_p.queue_free(); im_p.queue_free()
	_ok(r, base_int_ok and mid_int_ok and m_sc_ok and k_sc_ok and full_sc_ok and shader_ok and strain_ok and mat_ok and flush_col_ok and recoil_ok and lob_w_ok and im_keep_ok,
		"HO-8: 投手重弹放大(配重>=1.38x/满叠>=1.60x/阴影同步)与PvZ2红温Shader(寒冰变绿)正常",
		"bi=%s mi=%s ms=%s ks=%s fs=%s sh=%s st=%s mat=%s fc=%s rc=%s lw=%s im=%s" % [str(base_int_ok), str(mid_int_ok), str(m_sc_ok), str(k_sc_ok), str(full_sc_ok), str(shader_ok), str(strain_ok), str(mat_ok), str(flush_col_ok), str(recoil_ok), str(lob_w_ok), str(im_keep_ok)])
	await _cleanup_sandbox(r, sb)


static func _test_ho9_p0_fixes_and_combos(r: Node) -> void:
	var rd: Node = r.get_node("/root/RunData")
	var dr: Node = r.get_node("/root/DataRegistry")
	rd.call("reset_run")
	rd.call("start_brain_run", "ocd", ["peashooter", "repeater", "winter_melon", "wallnut"], "day_frontyard", "normal", 9009)
	# 1) 破片不双吃暴击/火炬/主目标破甲，且穿透不复炸
	rd.call("add_item", "tungsten_rifling")
	rd.call("add_item", "newton_gravity_apple")
	var sb: Dictionary = await _make_sandbox(r)
	var holder: Node2D = sb["holder"] as Node2D
	var grid: GridManager = sb["grid"] as GridManager
	var pea3: Peashooter = _spawn_plant(holder, "peashooter", 2, 1, grid) as Peashooter
	pea3.star_level = 3
	var z_front: ZombieBase = _spawn_zombie(holder, "bucket", 2, 520.0)
	var z_adj: ZombieBase = _spawn_zombie(holder, "basic", 2, 550.0)
	var z_back: ZombieBase = _spawn_zombie(holder, "basic", 2, 620.0)
	var z_back_adj: ZombieBase = _spawn_zombie(holder, "basic", 2, 650.0)
	await r.get_tree().process_frame
	pea3._shoot()
	await r.get_tree().process_frame
	var pr: ProjectileBase = null
	for p_v in r.get_tree().get_nodes_in_group("projectiles"):
		if is_instance_valid(p_v) and p_v is ProjectileBase:
			pr = p_v as ProjectileBase
			break
	var shrapnel_clean_ok: bool = false
	var no_repierce_boom_ok: bool = false
	if pr != null:
		pr.set_meta("torch_handled", true)
		pr.set_meta("heavy_guaranteed_crit", true)
		pr.armor_damage_mult = 1.60
		pr.damage_type_override = "burn"
		pr.position = z_front.position
		var expected_shrap: float = pr.damage * 0.30 * 0.60
		var adj_hp0: float = z_adj.current_health
		var back_adj_hp0: float = z_back_adj.current_health
		pr.call("_hit_zombie", z_front)
		var adj_loss: float = adj_hp0 - z_adj.current_health
		shrapnel_clean_ok = absf(adj_loss - expected_shrap) < maxf(3.0, expected_shrap * 0.12) and bool(pr.get_meta("_heavy_shrapnel_done", false))
		pr.position = z_back.position
		pr.call("_hit_zombie", z_back)
		no_repierce_boom_ok = is_equal_approx(z_back_adj.current_health, back_adj_hp0)
		pr.queue_free()
	z_front.queue_free(); z_adj.queue_free(); z_back.queue_free(); z_back_adj.queue_free()

	# 2) 投手眩晕统一走 apply_trinket_stun（Boss 免疫池生效）
	var wm: LobPult = _spawn_plant(holder, "winter_melon", 0, 1, grid) as LobPult
	var z_bkt: ZombieBase = _spawn_zombie(holder, "bucket", 0, 480.0)
	var z_boss: ZombieBase = _spawn_zombie(holder, "gargantuar", 0, 560.0)
	z_boss.is_boss = true
	await r.get_tree().process_frame
	var cc_before: int = BuildCombatEngine.wave_cc_procs
	var fx_stun: Dictionary = {"lob_stun": 0.45}
	HeavyOrdnanceEffects.apply_hit_controls(wm, z_bkt, fx_stun)
	var bkt_imm_ok: bool = z_bkt.is_stunned and z_bkt.has_meta("trinket_stun_immune_until_ms") and z_bkt.has_meta("trinket_icd_heavy_stun") and (BuildCombatEngine.wave_cc_procs == cc_before)
	z_bkt.is_stunned = false; z_bkt.stun_timer = 0.0
	HeavyOrdnanceEffects.apply_hit_controls(wm, z_bkt, fx_stun)
	var bkt_no_reapply_ok: bool = not z_bkt.is_stunned
	HeavyOrdnanceEffects.apply_hit_controls(wm, z_boss, fx_stun)
	var boss_imm_ms: int = int(z_boss.get_meta("trinket_stun_immune_until_ms", 0)) - BattleClock.now_ms()
	var boss_imm_ok: bool = z_boss.is_stunned and boss_imm_ms >= 9000
	z_bkt.queue_free(); z_boss.queue_free()

	# 3) 微重力区纯圆形判定（row=2 半径 76px 不再波及 row=3）
	var cy2: float = GridManager.GRID_START_Y + 2.0 * GridManager.CELL_SIZE.y + 57.0
	var z_in: ZombieBase = _spawn_zombie(holder, "basic", 2, 560.0)
	var z_r3: ZombieBase = _spawn_zombie(holder, "basic", 3, 520.0)
	var gz: HeavyGravityZone = HeavyGravityZone.spawn(holder, Vector2(520.0, cy2), 2)
	await r.get_tree().process_frame
	await r.get_tree().process_frame
	var circle_ok: bool = z_in.has_meta("heavy_grav_until_ms") and (not z_r3.has_meta("heavy_grav_until_ms"))
	if gz != null and is_instance_valid(gz):
		gz.queue_free()
	z_in.queue_free(); z_r3.queue_free()

	# 4) 商店权重与羁绊预览接入 heavy_ordnance
	rd.call("reset_run")
	rd.call("start_brain_run", "ocd", ["peashooter"], "day_frontyard", "normal", 90091)
	rd.call("add_item", "lead_pea_clip")
	var near_tags: Array[String] = ShopWeightHelper.collect_near_synergy_tags(rd.get("deck") as Array, rd.get("owned_items") as Array)
	var brake_it: ItemData = dr.call("get_item", "heavy_muzzle_brake") as ItemData
	var brake_w: float = ShopWeightHelper.get_item_weight(brake_it, false, false, 1.0, [], near_tags)
	var prev: Dictionary = ShopOfferPreviewHelper.compute_offer_synergy_preview({"kind": "item", "item_id": "heavy_muzzle_brake"}, rd)
	var prev_nd: Dictionary = prev.get("net_deltas", {}) as Dictionary
	var shop_hook_ok: bool = ("heavy_ordnance" in near_tags) and is_equal_approx(brake_w, ShopWeightHelper.SYNERGY_NEXT_TIER_MULT) \
		and ("重装(2)" in (prev.get("activated", []) as Array)) and is_equal_approx(float(prev_nd.get("damage_pct", 0.0)), 0.08)

	# 5) 投手 5 件满叠上限校验（无 1.10× 隐藏乘区）+ 3 阶双发+火炬+沙袋+重装组合无错开火
	for iid: String in ["cast_iron_counterweight", "heavy_muzzle_brake", "tungsten_rifling", "newton_gravity_apple", "frontline_anchor_sandbag"]:
		rd.call("add_item", iid)
	var lob_full: Dictionary = HeavyOrdnanceService.get_profile_for_data(wm.plant_data, rd)
	var cap_mult_ok: bool = is_equal_approx(float(lob_full["weight_pct"]), 1.80) and is_equal_approx(float(lob_full["damage_mult"]), 1.90 * 1.60)
	var rep3: Peashooter = _spawn_plant(holder, "repeater", 4, 1, grid) as Peashooter
	rep3.star_level = 3
	var _torch_c: PlantBase = _spawn_plant(holder, "torchwood", 4, 2, grid)
	var _nut_c: PlantBase = _spawn_plant(holder, "wallnut", 4, 2, grid)
	var z_combo: ZombieBase = _spawn_zombie(holder, "bucket", 4, 420.0)
	rep3._shoot()
	await r.get_tree().process_frame
	for p_v in r.get_tree().get_nodes_in_group("projectiles"):
		if is_instance_valid(p_v):
			p_v.queue_free()
	z_combo.queue_free()

	_ok(r, shrapnel_clean_ok and no_repierce_boom_ok and bkt_imm_ok and bkt_no_reapply_ok and boss_imm_ok and circle_ok and shop_hook_ok and cap_mult_ok,
		"HO-9: 破片不双吃&穿透不复炸/投手眩晕走饰品免疫池/微重力纯圆/商店重装权重与预览/满叠3.04x无隐藏1.1x",
		"sh=%s nr=%s bi=%s bnr=%s boss=%s(%dms) cir=%s shop=%s(%.2f,%s) cap=%s(w=%.2f,m=%.3f)" % [
			str(shrapnel_clean_ok), str(no_repierce_boom_ok), str(bkt_imm_ok), str(bkt_no_reapply_ok),
			str(boss_imm_ok), boss_imm_ms, str(circle_ok), str(shop_hook_ok), brake_w, str(prev.get("activated", [])),
			str(cap_mult_ok), float(lob_full["weight_pct"]), float(lob_full["damage_mult"])
		])
	await _cleanup_sandbox(r, sb)
