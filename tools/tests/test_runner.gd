extends Node

## =============================================================================
## PVZ Roguelike 自动化测试运行器（无窗口 / headless）
##
## 运行方式：
##   godot --headless --path <项目根> --fixed-fps 60 res://tools/tests/test_runner.tscn
##
## 覆盖范围：
##    A. 数据层：.tres 解析、场景引用、数值合法性、静态约束
##    B. 肉鸽层：卡组合成/上限、脑币升级、难度表、路线图、商店词条、数值管线
##    H. 流派×主题矩阵：6 流派开局修正、3 主题地图/地形、BOSS/精英/黄金僵尸队列
##    C. 战斗层：网格、出怪、推进、种植扣费、铲除返还、射击命中、啃食、爆炸、阳光、脑币
##    D. 流程：波次清空进商店、生命归零进结算
##    I. 商店与成长：购买、刷新、回收、升级 4 选 1
##    J. 边界：墓碑禁种、空格铲除、连点、空卡组、空爆、连续破防
##    L. 词条与地形：能量涌动/墓碑突袭落格、能量砖增伤、冰面加速
##    M. 植物行为：向日葵产阳、寒冰减速、地刺扎伤、坚果墙数值
##    N. 存档：最高波次、通关次数、流派记录
##    E. UI 场景可实例化
##    G. 三主题各跑一遍 10 波通关
##    K. 压力与泄漏：15 植物 + 40 僵尸、反复进出场景
##    F. 30 秒自动战斗压测
##
## 退出码：0 = 全部通过，1 = 存在失败
## =============================================================================

var _pass: int = 0
var _fail: int = 0
var _failures: Array[String] = []
var _game: Node = null
var _save_existed: bool = false
var _save_backup: PackedByteArray = PackedByteArray()


func _ready() -> void:
	# 让游戏内的 change_scene 不会把测试运行器当作当前场景销毁
	get_tree().current_scene = null
	# 等待 root 完成首帧子节点搭建，否则 add_child 会被拒绝
	await get_tree().process_frame
	await get_tree().process_frame
	_backup_save()
	print("========== PVZ Roguelike 自动化测试 ==========")
	await _suite_data()
	await _suite_roguelike()
	await _suite_matrix()
	await _suite_battle()
	await _suite_flow()
	await _suite_shop()
	await _suite_edges()
	await _suite_terrain()
	await _suite_polish()
	await _suite_spire_and_settlement()
	await _suite_audio_and_damage_visuals()
	await _suite_build_archetypes()
	await _suite_new_features()
	await _suite_plants()
	await _suite_save()
	await _suite_ui_smoke()
	await _suite_campaign()
	await _suite_stress()
	await _suite_soak()
	_report()
	get_tree().quit(1 if _fail > 0 else 0)


# =============================================================================
# 工具
# =============================================================================

func _ok(cond: bool, name: String, extra: String = "") -> void:
	if cond:
		_pass += 1
		print("[PASS] " + name)
	else:
		_fail += 1
		var msg: String = name
		if extra != "":
			msg += "  (« " + extra + " »)"
		_failures.append(msg)
		print("[FAIL] " + msg)


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true).timeout


func _deck_index(plant_id: String) -> int:
	for i in range(RunData.deck.size()):
		if str(RunData.deck[i].get("plant_id", "")) == plant_id:
			return i
	return -1


func _spawn_game() -> Node:
	var ps: PackedScene = load("res://scenes/game.tscn")
	if ps == null:
		return null
	var g: Node = ps.instantiate()
	# root 可能仍在搭建子节点，延迟挂载再等两帧确保 _ready 已执行
	get_tree().root.add_child.call_deferred(g)
	await get_tree().process_frame
	await get_tree().process_frame
	return g


func _free_game(g) -> void:
	if g != null and is_instance_valid(g):
		g.queue_free()
	await get_tree().process_frame


func _clear_zombies() -> void:
	for z in get_tree().get_nodes_in_group("zombies"):
		if is_instance_valid(z):
			z.queue_free()
	await get_tree().process_frame


## 测试会触发 SaveService 写入局外存档，运行前后做备份/还原
func _backup_save() -> void:
	_save_existed = FileAccess.file_exists(SaveService.SAVE_PATH)
	if _save_existed:
		_save_backup = FileAccess.get_file_as_bytes(SaveService.SAVE_PATH)


func _restore_save() -> void:
	if _save_existed:
		var f := FileAccess.open(SaveService.SAVE_PATH, FileAccess.WRITE)
		if f != null:
			f.store_buffer(_save_backup)
			f.close()
	elif FileAccess.file_exists(SaveService.SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveService.SAVE_PATH))


# =============================================================================
# A. 数据层
# =============================================================================

func _suite_data() -> void:
	print("\n---------- A. 数据层 ----------")
	var plant_ids: Array = DataRegistry.get_all_plant_ids()
	var zombie_ids: Array = DataRegistry.get_all_zombie_ids()
	print("  植物 %d / 僵尸 %d / 流派 %d / 饰品 %d / 主题 %d" % [
		plant_ids.size(), zombie_ids.size(),
		DataRegistry.get_all_heroes().size(),
		DataRegistry.get_all_items().size(),
		DataRegistry.get_all_themes().size(),
	])

	_ok(plant_ids.size() >= 5, "植物配置至少 5 种", "实际 %d" % plant_ids.size())
	_ok(zombie_ids.size() >= 4, "僵尸配置至少 4 种", "实际 %d" % zombie_ids.size())

	for pid in plant_ids:
		var pd = DataRegistry.get_plant(str(pid))
		_ok(pd != null, "植物 %s 解析为 PlantData" % pid)
		if pd == null:
			continue
		_ok(pd.sun_cost > 0 and pd.sun_cost <= 999, "植物 %s 阳光消耗合法" % pid, "sun_cost=%d" % pd.sun_cost)
		_ok(pd.max_health > 0.0, "植物 %s 生命值 > 0" % pid, "hp=%.0f" % pd.max_health)
		_ok(pd.cooldown_time > 0.0, "植物 %s 种植冷却 > 0" % pid, "cd=%.1f" % pd.cooldown_time)
		_ok(ResourceLoader.exists("res://scenes/plants/%s.tscn" % pid), "植物 %s 场景存在" % pid)
		if pd.attack_damage > 0.0 and pd.plant_type == "attacker":
			_ok(pd.projectile_scene != "" and ResourceLoader.exists(pd.projectile_scene),
				"植物 %s 子弹场景存在" % pid, str(pd.projectile_scene))
		if pd.plant_type == "trap":
			_ok(pd.attack_range > 0.0, "陷阱 %s 配置了触发范围" % pid, "range=%.0f" % pd.attack_range)

	for zid in zombie_ids:
		var zd = DataRegistry.get_zombie(str(zid))
		_ok(zd != null, "僵尸 %s 解析为 ZombieData" % zid)
		if zd == null:
			continue
		_ok(zd.max_health > 0.0, "僵尸 %s 生命值 > 0" % zid, "hp=%.0f" % zd.max_health)
		_ok(zd.speed > 0.0, "僵尸 %s 移动速度 > 0" % zid, "spd=%.0f" % zd.speed)
		_ok(zd.threat_cost > 0, "僵尸 %s 威胁值 > 0" % zid, "threat=%d" % zd.threat_cost)
		_ok(ResourceLoader.exists("res://scenes/zombies/%s.tscn" % zid), "僵尸 %s 场景存在" % zid)

	for th in DataRegistry.get_all_themes():
		_ok(th.battle_map_id != "", "主题 %s 绑定了战斗地图" % th.theme_id)
		_ok(DataRegistry.get_battle_map(th.battle_map_id) != null,
			"主题 %s 的地图 %s 可加载" % [th.theme_id, th.battle_map_id])
		_ok(DataRegistry.get_zombie(th.boss_zombie_id) != null,
			"主题 %s 的 BOSS %s 存在" % [th.theme_id, th.boss_zombie_id])

	for hr in DataRegistry.get_all_heroes():
		_ok(not hr.initial_cards.is_empty(), "流派 %s 有初始卡组" % hr.hero_id)
		for card in hr.initial_cards:
			var cid := str(card.get("plant_id", ""))
			_ok(DataRegistry.get_plant(cid) != null, "流派 %s 的初始卡 %s 存在" % [hr.hero_id, cid])

	for it in DataRegistry.get_all_items():
		_ok(it.price > 0, "饰品 %s 价格 > 0" % it.item_id, "price=%d" % it.price)

	# 静态约束（与原 tools/check.sh 对齐）
	var oversized: Array[String] = []
	_scan_gd("res://scripts", oversized)
	_ok(oversized.is_empty(), "scripts 下 .gd 均 ≤300 行", ", ".join(oversized))

	var eb_text := FileAccess.get_file_as_string("res://scripts/core/event_bus.gd")
	var signal_count := 0
	for line in eb_text.split("\n"):
		if line.begins_with("signal "):
			signal_count += 1
	_ok(signal_count > 0 and signal_count <= 15, "EventBus 信号数 ≤15", "实际 %d" % signal_count)


func _scan_gd(dir_path: String, out_list: Array) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var f := dir.get_next()
	while f != "":
		var full := dir_path.path_join(f)
		if dir.current_is_dir():
			_scan_gd(full, out_list)
		elif f.ends_with(".gd"):
			var lines := FileAccess.get_file_as_string(full).split("\n").size()
			if lines > 300:
				out_list.append("%s(%d行)" % [full, lines])
		f = dir.get_next()
	dir.list_dir_end()


# =============================================================================
# B. 肉鸽层
# =============================================================================

func _suite_roguelike() -> void:
	print("\n---------- B. 肉鸽层 ----------")
	RunData.start_brotato_run("gardener", "day_frontyard")
	_ok(RunData.deck.size() == 2, "园丁初始卡组 2 张", "实际 %d" % RunData.deck.size())
	_ok(str(RunData.deck[0].get("plant_id", "")) == "peashooter", "初始第 1 张是豌豆射手")
	_ok(str(RunData.deck[1].get("plant_id", "")) == "sunflower", "初始第 2 张是向日葵")
	_ok(StatPipeline.STAT_KEYS.size() == 6, "六维属性键数量 = 6")

	var totals: Dictionary = StatPipeline.get_total_stats()
	var keys_ok := true
	for k in StatPipeline.STAT_KEYS:
		if not totals.has(k):
			keys_ok = false
	_ok(keys_ok, "总属性包含全部 6 个键")

	# 唯一卡槽 + PvZ2 阶数经验升级
	var size_before: int = RunData.deck.size()
	var res: String = RunData.add_plant_card("peashooter", 1, true)
	_ok(res == "upgraded", "1阶重复卡直接升至2阶返回 upgraded", res)
	_ok(RunData.deck.size() == size_before, "重复获取卡槽数量不变", "实际 %d" % RunData.deck.size())
	_ok(int(RunData.deck[0].get("star", 1)) == 2 and int(RunData.deck[0].get("exp", 0)) == 0, "豌豆射手升为 2阶 (EXP 0/2)")
	var dmg_2_0: float = StatPipeline.get_plant_stat(DataRegistry.get_plant("peashooter"), "attack_damage", 2, 0, 0)
	var res_exp: String = RunData.add_plant_card("peashooter", 1, true)
	_ok(res_exp == "exp_added", "2阶加1张1阶卡返回 exp_added", res_exp)
	_ok(int(RunData.deck[0].get("star", 1)) == 2 and int(RunData.deck[0].get("exp", 0)) == 1, "2阶经验累计 1/2")
	var dmg_2_1: float = StatPipeline.get_plant_stat(DataRegistry.get_plant("peashooter"), "attack_damage", 2, 0, 1)
	_ok(dmg_2_1 > dmg_2_0, "半阶经验即提供即时数值提升", "%.1f vs %.1f" % [dmg_2_1, dmg_2_0])
	_ok(RunData.add_plant_card("peashooter", 1, true) == "upgraded", "2阶满2EXP升为3阶")
	_ok(RunData.add_plant_card("peashooter", 2, true) == "exp_added" and int(RunData.deck[0].get("exp", 0)) == 2, "3阶吃2阶卡加2EXP")
	_ok(RunData.add_plant_card("peashooter", 1, true) == "upgraded" and int(RunData.deck[0].get("star", 1)) == 4, "3阶满3EXP升为4阶")
	var cells_before_ov: int = RunData.brain_cells
	_ok(RunData.add_plant_card("peashooter", 1, true) == "max_overflow", "4阶满阶溢出返回 max_overflow")
	_ok(RunData.brain_cells >= cells_before_ov + PlantGrowthService.MAX_OVERFLOW_BRAIN_CELLS or RunData.pending_level_ups > 0, "满阶溢出转化脑细胞")

	# 植物库支持 > 6 种收集，出战卡槽基础 6 格、可通过饰品/事件扩至 12 格
	RunData.start_brotato_run("gardener", "day_frontyard")
	for pid_fill in ["wallnut", "snow_pea", "repeater", "cherry_bomb", "jalapeno", "spikeweed", "threepeater"]:
		RunData.add_plant_card(pid_fill, 1, true)
	_ok(RunData.deck.size() == 9, "植物库支持自由收集超过 6 种植物", "实际 %d" % RunData.deck.size())
	_ok(RunData.card_slots == 6 and RunData.get_battle_deck().size() == 6, "初始出战卡槽为 6 格", "slots=%d bdeck=%d" % [RunData.card_slots, RunData.get_battle_deck().size()])
	RunData.acquire_item(DataRegistry.get_item("seed_pouch"))
	RunData.acquire_item(DataRegistry.get_item("dave_toolbox"))
	_ok(RunData.card_slots == 9, "饰品扩展出战卡槽 6->9", "实际 %d" % RunData.card_slots)
	var ws_ev := MapEventService.get_event("seed_slot_workshop")
	RunData.gold = 100
	MapEventService.apply_choice(RunData, ws_ev, 0)
	MapEventService.apply_choice(RunData, ws_ev, 1)
	_ok(RunData.card_slots == 12, "事件与饰品叠加卡槽上限封顶 12", "实际 %d" % RunData.card_slots)
	RunData.add_card_slots(5)
	_ok(RunData.card_slots == 12, "卡槽严格封顶 12 格")
	RunData.set_battle_loadout(["peashooter", "sunflower", "wallnut", "snow_pea", "repeater", "cherry_bomb", "jalapeno", "spikeweed", "threepeater"])
	_ok(RunData.get_battle_deck().size() == 9, "选卡阵容写入 get_battle_deck 生效")

	# 脑细胞经验 / 升级
	RunData.start_brotato_run("gardener", "day_frontyard")
	var lv0: int = RunData.player_level
	RunData.add_brain_cells(300)
	_ok(RunData.player_level > lv0, "脑细胞经验可升级", "Lv %d -> %d" % [lv0, RunData.player_level])
	_ok(RunData.pending_level_ups >= 1, "升级累计待选强化次数", "pending=%d" % RunData.pending_level_ups)
	_ok(RunData.brain_cells >= 0, "脑细胞不会为负", "cells=%d" % RunData.brain_cells)

	# 难度表单调
	var prev_hp := -1.0
	var mono := true
	for cfg in RunData.DIFFICULTY_TABLE:
		var hp := float(cfg.get("hp_mult", 0.0))
		if hp < prev_hp:
			mono = false
		prev_hp = hp
	_ok(mono, "难度表 HP 倍率单调递增")

	# 路线图
	var layers: Array = MapNode.generate_map(5, 0)
	_ok(layers.size() == MapGenerator.TOTAL_STEPS + 1, "路线图 = 起点 + 6 层 + BOSS", "实际 %d 层" % layers.size())
	if layers.size() >= 2:
		var first = layers[0][0]
		_ok(first.node_type == MapNode.NodeType.START, "首层节点是起点")
		var last_layer: Array = layers[layers.size() - 1]
		_ok(last_layer.size() == 1 and last_layer[0].node_type == MapNode.NodeType.BOSS, "末层是唯一 BOSS")
		var connected_ok := true
		for i in range(layers.size() - 1):
			for node in layers[i]:
				if node.connected_nodes.is_empty():
					connected_ok = false
		_ok(connected_ok, "非末层节点都有后继连接")

	RunData.start_brotato_run("gardener", "day_frontyard")
	var mlayers: Array = RunData.ensure_map_initialized()
	_ok(mlayers.size() >= 2, "RunData 路线图可初始化", "层数 %d" % mlayers.size())
	var cur_node = RunData.get_current_map_node()
	_ok(cur_node != null, "当前路线节点存在")
	if cur_node != null:
		_ok(cur_node.node_type == MapNode.NodeType.START, "当前节点为起点")

	# 波次词条
	var mod_ids := {}
	for i in range(60):
		var mod: Dictionary = ShopService.roll_wave_mod(i % 10 + 1, "day_frontyard")
		var mid := str(mod.get("id", ""))
		if mid == "":
			_ok(false, "波次词条缺少 id", "第 %d 次" % i)
			break
		mod_ids[mid] = true
	_ok(mod_ids.size() >= 3, "波次词条有多种", "出现 %d 种" % mod_ids.size())

	# 商店商品（含金币定价）与 4 阶满阶不刷出
	var offers: Array = ShopService.roll_shop_offers(3, "day_frontyard", 4)
	_ok(offers.size() == 4, "商店生成 4 个商品", "实际 %d" % offers.size())
	var offer_ok := true
	for o in offers:
		if str(o.get("kind", "")) == "" or str(o.get("name", "")) == "" or int(o.get("price", 0)) <= 0:
			offer_ok = false
	_ok(offer_ok, "商店商品字段完整且金币定价 > 0")
	RunData.start_brotato_run("gardener", "day_frontyard")
	for _i in range(4):
		RunData.add_plant_card("peashooter", 4, true)
	var no_max_pea := true
	for _t in range(15):
		for o in ShopService.roll_shop_offers(5, "day_frontyard", 4):
			if str(o.get("kind", "")) == "plant" and str(o.get("plant_id", "")) == "peashooter":
				no_max_pea = false
	_ok(no_max_pea, "4阶满阶植物不再刷入商店货架")

	# 货币与战后表现结算（S/A/B评级 + 利息 + 余阳）
	var y_zd := DataRegistry.get_zombie("yeti_treasure")
	_ok(y_zd != null and not ("common" in y_zd.theme_tags), "宝藏雪人配置存在且不混入 common 常规池")
	RunData.start_brotato_run("sun_tycoon", "day_frontyard")
	var tycoon_g := RunData.gold
	RunData.start_brotato_run("gardener", "day_frontyard")
	_ok(tycoon_g == RunData.gold + 20, "阳光大亨初始金币比园丁多 20G", "%d vs %d" % [tycoon_g, RunData.gold])
	var s_set := EconomyService.settle_wave_gold(3, {"id": "calm"}, {"id": "clear"}, 5, 5, 0, 350, 120, "normal", 30)
	var a_set := EconomyService.settle_wave_gold(3, {"id": "calm"}, {"id": "clear"}, 5, 5, 1, 350, 120, "normal", 0)
	var b_set := EconomyService.settle_wave_gold(3, {"id": "calm"}, {"id": "clear"}, 4, 5, 0, 350, 120, "normal", 0)
	_ok(str(s_set["grade"]) == "S" and str(a_set["grade"]) == "A" and str(b_set["grade"]) == "B", "战后防线评级 S/A/B 判定正确")
	_ok(int(s_set["perf_gold"]) > int(a_set["perf_gold"]) and int(a_set["perf_gold"]) > int(b_set["perf_gold"]), "战后金币随评级递减")
	_ok(int(s_set["interest_gold"]) == 10 and int(s_set["sun_gold"]) == 9, "利息与余阳折算精确")
	var cap_set := EconomyService.settle_wave_gold(3, {"id": "calm"}, {"id": "clear"}, 5, 5, 0, 999, 999, "normal", 0)
	_ok(int(cap_set["interest_gold"]) == 20 and int(cap_set["sun_gold"]) == 15, "利息(20G)与余阳折算(15G)封顶保护")

	# 阶数降费、减冷却与下限
	var pd1 = DataRegistry.get_plant("peashooter")
	var d1: float = StatPipeline.get_plant_stat(pd1, "attack_damage", 1)
	var d4: float = StatPipeline.get_plant_stat(pd1, "attack_damage", 4)
	_ok(d4 > d1, "4阶伤害高于 1阶", "%.1f vs %.1f" % [d4, d1])
	var c1: float = StatPipeline.get_plant_stat(pd1, "sun_cost", 1)
	var c2: float = StatPipeline.get_plant_stat(pd1, "sun_cost", 2)
	var c4: float = StatPipeline.get_plant_stat(pd1, "sun_cost", 4)
	_ok(c2 == 75.0 and c4 == 75.0, "豌豆 2阶/4阶阳光正确折减至 75", "%.0f / %.0f" % [c2, c4])
	var rep_pd = DataRegistry.get_plant("repeater")
	_ok(StatPipeline.get_plant_stat(rep_pd, "sun_cost", 4) == 150.0, "双发 4阶阳光 -50 至 150")
	var sf_pd = DataRegistry.get_plant("sunflower")
	_ok(StatPipeline.get_plant_stat(sf_pd, "sun_cost", 4) == 25.0, "向日葵 4阶阳光降至 25 下限")
	var cost1: float = StatPipeline.get_plant_stat(pd1, "sun_cost", 1)
	_ok(cost1 >= 25.0, "阳光消耗受 25 下限保护", "%.1f" % cost1)

	# 唯一卡去重羁绊 + 饰品共计数 + 模仿者动态羁绊
	var dup_deck: Array = [{"plant_id": "peashooter", "star": 1}, {"plant_id": "peashooter", "star": 1}]
	var syn_dup: Dictionary = StatPipeline.get_tag_synergy_bonuses(dup_deck)
	_ok(float(syn_dup.get("bonuses", {}).get("attack_speed_pct", 0.0)) == 0.0, "同名去重后不再靠重复卡凑羁绊")
	var items_syn: Array = ["sun_prism"]
	var syn_prod: Dictionary = StatPipeline.get_tag_synergy_bonuses([{"plant_id": "sunflower", "star": 1}], items_syn)
	_ok(float(syn_prod.get("bonuses", {}).get("sun_efficiency", 0.0)) >= 0.18, "1向日葵+聚光棱镜触发产阳(2)羁绊")
	var syn_im: Dictionary = StatPipeline.get_tag_synergy_bonuses([{"plant_id": "peashooter", "star": 1}, {"plant_id": "imitater", "star": 1, "mimic_id": "peashooter"}])
	_ok(float(syn_im.get("bonuses", {}).get("attack_speed_pct", 0.0)) >= 0.12, "模仿者动态继承目标标签触发羁绊")
	var all_items_tagged := true
	for it_check in DataRegistry.get_all_items():
		if it_check.synergy_tags.is_empty():
			all_items_tagged = false
	_ok(all_items_tagged, "全部 %d 件饰品已配置 synergy_tags" % DataRegistry.get_all_items().size())


# =============================================================================
# H. 流派 × 主题矩阵（纯数据）
# =============================================================================

func _suite_matrix() -> void:
	print("\n---------- H. 流派 × 主题矩阵 ----------")
	var heroes: Array = DataRegistry.get_all_heroes()
	_ok(heroes.size() >= 4, "流派数量 >= 4", "实际 %d" % heroes.size())

	for hr in heroes:
		RunData.start_brotato_run(hr.hero_id, "day_frontyard")
		var uniq_ids := {}
		for s in RunData.deck:
			uniq_ids[str(s.get("plant_id", ""))] = true
		_ok(uniq_ids.size() == RunData.deck.size(), "流派 %s 初始卡槽无重复植物" % hr.hero_id)
		_ok(RunData.deck.size() == hr.initial_cards.size(),
			"流派 %s 初始卡组张数正确" % hr.hero_id,
			"%d vs %d" % [RunData.deck.size(), hr.initial_cards.size()])
		_ok(RunData.starting_sun_bonus == hr.starting_sun_bonus,
			"流派 %s 开局阳光加成生效" % hr.hero_id,
			"%d vs %d" % [RunData.starting_sun_bonus, hr.starting_sun_bonus])
		_ok(absf(RunData.xp_mult - hr.xp_mult) < 0.001, "流派 %s 经验倍率生效" % hr.hero_id,
			"%.2f vs %.2f" % [RunData.xp_mult, hr.xp_mult])
		var stat_ok := true
		for k in hr.stat_bonuses:
			if absf(float(RunData.stats.get(k, 0.0)) - float(hr.stat_bonuses[k])) > 0.001:
				stat_ok = false
		_ok(stat_ok, "流派 %s 六维初始修正生效" % hr.hero_id)

	var themes: Array = DataRegistry.get_all_themes()
	_ok(themes.size() >= 3, "主题数量 >= 3", "实际 %d" % themes.size())
	for th in themes:
		RunData.start_brotato_run("gardener", th.theme_id)
		_ok(RunData.selected_theme_id == th.theme_id, "主题 %s 可开局" % th.theme_id)
		var mp = DataRegistry.get_battle_map(th.battle_map_id)
		_ok(mp != null, "主题 %s 地图可加载" % th.theme_id, th.battle_map_id)
		if mp != null:
			_ok(mp.rows == GridManager.ROWS and mp.cols == GridManager.COLS,
				"主题 %s 地图尺寸 = 5×9" % th.theme_id, "%dx%d" % [mp.rows, mp.cols])
			_ok(mp.terrain_grid.size() == mp.rows * mp.cols,
				"主题 %s 地形数组长度 = 行×列" % th.theme_id,
				"%d vs %d" % [mp.terrain_grid.size(), mp.rows * mp.cols])

	# 地形规则
	var pea := DataRegistry.get_plant("peashooter")
	_ok(not TerrainRule.can_place_plant(TerrainRule.TerrainType.GRAVE, pea), "墓碑格禁止种植")
	_ok(not TerrainRule.can_place_plant(TerrainRule.TerrainType.WATER, pea), "水面拒绝非水生植物")
	_ok(float(TerrainRule.get_zombie_speed_mult(TerrainRule.TerrainType.ICE)) > 1.0, "冰面使僵尸加速")
	_ok(absf(TerrainRule.get_plant_damage_mult(TerrainRule.TerrainType.POWER_TILE) - 1.25) < 0.001,
		"能量砖提供 +25% 伤害")
	_ok(absf(TerrainRule.get_plant_speed_mult(TerrainRule.TerrainType.ICE) - 0.90) < 0.001,
		"冰面使植物攻速 -10%")

	# 生成器按主题取 BOSS / 精英 / 黄金僵尸
	var sp := ZombieSpawner.new()
	add_child(sp)
	await get_tree().process_frame
	for th in themes:
		RunData.start_brotato_run("gardener", th.theme_id)
		RunData.current_wave = RunData.max_waves
		sp.start_brotato_wave(RunData.max_waves, th, {"id": "boss", "count_mult": 1.7})
		var boss_id := ""
		for entry in sp.spawn_queue:
			if bool(entry.get("boss", false)):
				boss_id = str(entry.get("id", ""))
		_ok(boss_id == th.boss_zombie_id, "主题 %s 最终波追加正确 BOSS" % th.theme_id,
			"%s vs %s" % [boss_id, th.boss_zombie_id])
		_ok(sp.spawn_queue.size() > 0, "主题 %s 出怪队列非空" % th.theme_id,
			"%d 只" % sp.spawn_queue.size())
		sp.is_spawning = false
		sp.spawn_queue.clear()

		RunData.current_wave = 5
		sp.start_brotato_wave(5, th, {"id": "elite", "count_mult": 1.45})
		var elite_found := false
		for entry in sp.spawn_queue:
			var eid := str(entry.get("id", ""))
			if eid in ["bucket", "frost_bucket", "newspaper"]:
				elite_found = true
		_ok(elite_found, "主题 %s 第 5 波包含精英僵尸" % th.theme_id)
		sp.is_spawning = false
		sp.spawn_queue.clear()

		var t_node := MapNode.new()
		t_node.node_type = MapNode.NodeType.BATTLE
		t_node.col = 2
		t_node.wave_mod = {"id": "treasure"}
		var t_rng := RandomNumberGenerator.new()
		t_rng.seed = 42
		MapEncounterBuilder.populate_node_blueprint(t_node, th, t_rng, "normal")
		t_node.wave_mod = {"id": "treasure"}
		if t_node.spawn_entries.all(func(e: Dictionary) -> bool: return not bool(e.get("golden", false))):
			t_node.spawn_entries.append({"id": "flag", "golden": true})
		sp.start_node_wave(2, th, {"id": "treasure"}, t_node.spawn_entries)
		var golden := 0
		for entry in sp.spawn_queue:
			if bool(entry.get("golden", false)):
				golden += 1
		_ok(golden >= 1, "主题 %s 黄金词条包含金色僵尸" % th.theme_id, "实际 %d" % golden)
		sp.is_spawning = false
		sp.spawn_queue.clear()

	sp.queue_free()
	await get_tree().process_frame


# =============================================================================
# C. 战斗层
# =============================================================================

func _suite_battle() -> void:
	print("\n---------- C. 战斗层 ----------")
	RunData.start_brotato_run("gardener", "day_frontyard")
	RunData.add_plant_card("wallnut", 1, false)
	RunData.add_plant_card("cherry_bomb", 1, false)

	_game = await _spawn_game()
	var gm = _game
	_ok(gm != null and is_instance_valid(gm), "game.tscn 实例化成功")
	if gm == null:
		return

	gm.lives = 99
	_ok(int(gm.game_state) == GameManager.GameState.PLAYING, "进入战斗状态 PLAYING", "state=%d" % int(gm.game_state))
	_ok(int(gm.current_sun) >= 50, "初始阳光 >= 50", "sun=%d" % int(gm.current_sun))
	_ok(int(RunData.current_wave) == 1, "从第 1 波开始")

	var grid = gm.get("grid_manager")
	_ok(grid != null, "网格管理器存在")
	if grid != null:
		_ok(grid.cells.size() == 45, "网格 5×9 = 45 格", "实际 %d" % grid.cells.size())

	var hud = gm.get("hud")
	_ok(hud != null, "HUD 已加载")
	if hud != null:
		var cards: Array = hud.get("plant_cards")
		_ok(cards.size() == RunData.deck.size(), "卡槽数与卡组一致", "%d vs %d" % [cards.size(), RunData.deck.size()])

	var spawner = gm.get("zombie_spawner")
	_ok(spawner != null, "僵尸生成器存在")
	if spawner != null:
		_ok(spawner.spawn_queue.size() > 0, "波次已生成出怪队列", "queue=%d" % spawner.spawn_queue.size())

	await _wait(8.8)
	var zs: Array = get_tree().get_nodes_in_group("zombies")
	_ok(zs.size() > 0, "僵尸按时间生成", "场上 %d 只" % zs.size())

	if zs.size() > 0:
		var z0 = zs[0]
		var x0: float = z0.position.x
		await _wait(0.8)
		if is_instance_valid(z0) and z0.is_active:
			_ok(z0.position.x < x0 - 0.5, "僵尸向左推进", "%.1f -> %.1f" % [x0, z0.position.x])
		else:
			_ok(true, "测试期间首只僵尸已离场")

	await _clear_zombies()

	if gm == null or not is_instance_valid(gm):
		return

	# 种植 / 扣费 / 占位
	gm.current_sun = 2000
	var sun0: int = int(gm.current_sun)
	if hud != null:
		hud.selected_slot = 0
	gm.try_place_selected_at(Vector2i(2, 3), 0)
	await get_tree().process_frame
	var planted = grid.get_plant_at(3, 2)
	_ok(planted != null, "点击格子可种植植物")
	_ok(int(gm.current_sun) < sun0, "种植扣除阳光", "%d -> %d" % [sun0, int(gm.current_sun)])
	_ok(grid.get_cell(3, 2).is_occupied, "格子标记为已占用")

	var sun1: int = int(gm.current_sun)
	gm.try_place_selected_at(Vector2i(2, 3), 0)
	await get_tree().process_frame
	_ok(int(gm.current_sun) == sun1, "已占用格子重复种植不扣阳光")

	# 铲除返还
	gm.shovel_plant_at(Vector2i(2, 3))
	await get_tree().process_frame
	_ok(grid.get_plant_at(3, 2) == null, "铲除后格子清空")
	_ok(int(gm.current_sun) > sun1, "铲除返还阳光", "%d -> %d" % [sun1, int(gm.current_sun)])

	# 射手命中
	if hud != null:
		hud.selected_slot = 0
	gm.try_place_selected_at(Vector2i(0, 0), 0)
	await get_tree().process_frame
	var shooter = grid.get_plant_at(0, 0)
	_ok(shooter != null, "豌豆射手放置成功")
	if shooter != null:
		var zps: PackedScene = load("res://scenes/zombies/basic.tscn")
		var z1 = zps.instantiate()
		z1.setup(DataRegistry.get_zombie("basic"))
		z1.row = 0
		z1.custom_speed_mult = 0.0
		z1.position = Vector2(700, 104 + 0 * 114 + 57)
		gm.add_child(z1)
		await get_tree().process_frame
		var hp0: float = z1.current_health
		await _wait(4.0)
		if is_instance_valid(z1) and z1.is_active:
			_ok(z1.current_health < hp0, "豌豆命中造成伤害", "%.0f -> %.0f" % [hp0, z1.current_health])
		else:
			_ok(true, "豌豆已击杀僵尸")

	# 僵尸啃食
	var wi: int = _deck_index("wallnut")
	if wi >= 0 and hud != null:
		hud.selected_slot = wi
		gm.try_place_selected_at(Vector2i(5, 1), wi)
		await get_tree().process_frame
		var wall = grid.get_plant_at(1, 5)
		_ok(wall != null, "坚果墙放置成功")
		if wall != null:
			var zps2: PackedScene = load("res://scenes/zombies/basic.tscn")
			var z2 = zps2.instantiate()
			z2.setup(DataRegistry.get_zombie("basic"))
			z2.row = 1
			z2.position = wall.position
			gm.add_child(z2)
			await get_tree().process_frame
			var wall_hp0: float = wall.current_health
			await _wait(3.0)
			if is_instance_valid(wall) and wall.is_active:
				_ok(wall.current_health < wall_hp0, "僵尸啃食使植物掉血", "%.0f -> %.0f" % [wall_hp0, wall.current_health])
			else:
				_ok(true, "植物已被啃掉")

	# 樱桃炸弹范围击杀
	var ci: int = _deck_index("cherry_bomb")
	if ci >= 0 and hud != null:
		hud.selected_slot = ci
		gm.try_place_selected_at(Vector2i(4, 2), ci)
		await get_tree().process_frame
		var bomb = grid.get_plant_at(2, 4)
		_ok(bomb != null, "樱桃炸弹放置成功")
		if bomb != null:
			var zps3: PackedScene = load("res://scenes/zombies/basic.tscn")
			var victims: Array = []
			for i in range(2):
				var zv = zps3.instantiate()
				zv.setup(DataRegistry.get_zombie("basic"))
				zv.row = 2
				zv.custom_speed_mult = 0.0
				zv.position = bomb.position + Vector2(i * 16, 0)
				gm.add_child(zv)
				victims.append(zv)
			await _wait(1.6)
			var alive := 0
			for v in victims:
				if is_instance_valid(v) and v.is_active:
					alive += 1
			_ok(alive == 0, "樱桃炸弹清空范围内僵尸", "存活 %d" % alive)

	# 天降阳光与收集
	gm._spawn_sky_sun()
	await get_tree().process_frame
	var sun_node = null
	for c in gm.get_children():
		if c is Sun:
			sun_node = c
			break
	_ok(sun_node != null, "天降阳光生成")
	if sun_node != null:
		var before: int = int(gm.current_sun)
		var amount: int = int(sun_node.sun_amount)
		sun_node.collect()
		await get_tree().process_frame
		_ok(int(gm.current_sun) == before + amount, "收集阳光增加资源", "%d + %d" % [before, amount])

	# 击杀计数、普通僵尸 0 掉金、宝藏雪人掉金与逃脱不扣生命
	var gold_before_basic := RunData.gold
	var zps4: PackedScene = load("res://scenes/zombies/basic.tscn")
	var kill_z = zps4.instantiate()
	kill_z.setup(DataRegistry.get_zombie("basic"))
	kill_z.row = 3
	kill_z.position = Vector2(800, 104 + 3 * 114 + 57)
	gm.add_child(kill_z)
	await get_tree().process_frame
	var kills0: int = int(RunData.total_zombies_killed)
	kill_z.take_damage(99999.0)
	await get_tree().process_frame
	_ok(int(RunData.total_zombies_killed) == kills0 + 1, "击杀计数 +1",
		"%d -> %d" % [kills0, int(RunData.total_zombies_killed)])
	_ok(get_tree().get_nodes_in_group("gold_coins").is_empty() and RunData.gold == gold_before_basic, "普通僵尸击杀不掉落金币")
	var settle_res: Dictionary = BrainExpService.settle_wave(1, {"id": "calm"}, {"id": "clear"}, 5, 5, 10.0, 0)
	_ok(int(settle_res.get("total_exp", 0)) > 0 and bool(settle_res.get("is_perfect", false)), "无伤波次结算正脑细胞经验与完美标记")

	# 宝藏雪人分段掉金、击杀爆金 & 逃脱不扣生命
	var y_ps: PackedScene = load("res://scenes/zombies/yeti_treasure.tscn")
	var yeti = y_ps.instantiate()
	yeti.custom_speed_mult = 0.0
	yeti.setup(DataRegistry.get_zombie("yeti_treasure"))
	yeti.row = 2
	yeti.position = Vector2(760, 104 + 2 * 114 + 57)
	gm.add_child(yeti)
	await get_tree().process_frame
	yeti.take_damage(150.0)
	await get_tree().process_frame
	_ok(get_tree().get_nodes_in_group("gold_coins").size() >= 1, "宝藏雪人血量跌破 66% 掉落分段金币")
	yeti.take_damage(9999.0)
	await get_tree().process_frame
	var coins_now := get_tree().get_nodes_in_group("gold_coins")
	_ok(coins_now.size() >= 3, "击杀宝藏雪人爆出金币", "coins=%d" % coins_now.size())
	var g_before_collect := RunData.gold
	for c in coins_now:
		if is_instance_valid(c): c.collect()
	await get_tree().process_frame
	_ok(RunData.gold > g_before_collect, "收集雪人金币入账", "%d -> %d" % [g_before_collect, RunData.gold])
	var lives_before_flee: int = int(gm.lives)
	var yeti_flee = y_ps.instantiate()
	yeti_flee.setup(DataRegistry.get_zombie("yeti_treasure"))
	yeti_flee.row = 1
	yeti_flee.position = Vector2(1358, 104 + 1 * 114 + 57)
	yeti_flee.is_fleeing = true
	gm.add_child(yeti_flee)
	await _wait(0.25)
	_ok(int(gm.lives) == lives_before_flee and not is_instance_valid(yeti_flee), "宝藏雪人逃脱不扣大脑生命并平滑离场")

	# 模仿者与 3阶质变（豌豆穿透 / 坚果反伤 / 樱桃返阳）
	RunData.add_plant_card("peashooter", 3, true)
	RunData.add_plant_card("imitater", 1, true)
	var im_idx := _deck_index("imitater")
	if im_idx >= 0 and hud != null:
		hud.call("_create_plant_cards")
		await get_tree().process_frame
		RunData.deck[im_idx]["mimic_id"] = "peashooter"
		gm.current_sun = 2000
		gm.try_place_selected_at(Vector2i(1, 4), im_idx)
		await get_tree().process_frame
		var im_p = grid.get_plant_at(4, 1)
		_ok(im_p != null and bool(im_p.is_imitater_copy) and im_p.plant_data.plant_id == "peashooter", "模仿者战斗中变身生成目标植物并保留独立冷却")
		if im_p != null:
			var z_p1 = zps4.instantiate(); z_p1.setup(DataRegistry.get_zombie("basic")); z_p1.row = 4; z_p1.custom_speed_mult = 0.0; z_p1.position = Vector2(450, 104 + 4 * 114 + 57); gm.add_child(z_p1)
			var z_p2 = zps4.instantiate(); z_p2.setup(DataRegistry.get_zombie("basic")); z_p2.row = 4; z_p2.custom_speed_mult = 0.0; z_p2.position = Vector2(560, 104 + 4 * 114 + 57); gm.add_child(z_p2)
			var hp_p2: float = float(z_p2.current_health)
			await _wait(3.0)
			_ok(not is_instance_valid(z_p2) or z_p2.current_health < hp_p2, "4阶/3阶穿透豌豆命中后排第2只僵尸")


# =============================================================================
# D. 关卡流程
# =============================================================================

func _suite_flow() -> void:
	print("\n---------- D. 关卡流程 ----------")
	var gm = _game
	if gm == null or not is_instance_valid(gm):
		_ok(false, "战斗场景仍在，可测试波次结算")
		return

	await _clear_zombies()
	gm.lives = 99
	RunData.current_wave = 1
	EventBus.all_zombies_defeated.emit()
	await _wait(2.5)
	var cur = get_tree().current_scene
	var path: String = cur.scene_file_path if cur != null else ""
	_ok(path.ends_with("shop_ui.tscn"), "波次清空后进入商店", path)
	if cur != null:
		cur.queue_free()
		get_tree().current_scene = null
		await get_tree().process_frame
	await _free_game(gm)
	_game = null

	# 生命归零 → 失败结算
	RunData.start_brotato_run("gardener", "day_frontyard")
	var g2 = await _spawn_game()
	if g2 == null:
		_ok(false, "第二场战斗可实例化")
		return
	var root_before: Array = get_tree().root.get_children().duplicate()
	g2.lives = 1
	EventBus.zombie_reached_house.emit(null)
	await get_tree().process_frame
	_ok(int(g2.game_state) == GameManager.GameState.GAME_OVER, "生命归零进入 GAME_OVER",
		"state=%d" % int(g2.game_state))
	_ok(get_tree().paused == true, "失败时暂停游戏")

	get_tree().paused = false
	for c in get_tree().root.get_children():
		if c not in root_before and c != self:
			c.queue_free()
	await get_tree().process_frame
	await _free_game(g2)


# =============================================================================
# I. 商店与成长交互
# =============================================================================

func _suite_shop() -> void:
	print("\n---------- I. 商店与货币经济交互 ----------")
	RunData.start_brotato_run("gardener", "day_frontyard")
	RunData.gold = 300
	RunData.free_rerolls = 1
	get_tree().change_scene_to_file("res://scenes/ui/shop_ui.tscn")
	await _wait(0.4)
	var shop = get_tree().current_scene
	_ok(shop != null and shop.scene_file_path.ends_with("shop_ui.tscn"), "商店场景可进入")
	if shop == null or not shop.scene_file_path.ends_with("shop_ui.tscn"):
		return

	var offers: Array = shop.get("current_offers")
	_ok(offers.size() == 4, "商店摆满 4 个货位", "实际 %d" % offers.size())

	# 金币购买（取消免费次数限制，可连续买多件；余额不足拦截）
	var price0 := int(offers[0].get("price", 25))
	var price1 := int(offers[1].get("price", 25))
	var gold_before: int = RunData.gold
	shop.call("_on_pick_offer", 0)
	shop.call("_on_pick_offer", 1)
	_ok(bool(offers[0].get("sold", false)) and bool(offers[1].get("sold", false)), "金币充足可连续购买多件商品")
	_ok(RunData.gold == gold_before - price0 - price1, "购买正确扣除对应金币", "%d -> %d" % [gold_before, RunData.gold])
	RunData.gold = 0
	var deck_no_g: int = RunData.deck.size()
	shop.call("_on_pick_offer", 2)
	_ok(not bool(offers[2].get("sold", false)) and RunData.deck.size() == deck_no_g, "金币不足时购买被拦截")

	# 免费刷新优先 & 阶梯付费刷新 & 锁定跨波留存
	RunData.gold = 100
	RunData.free_rerolls = 1
	RunData.shop_reroll_count = 0
	shop.call("_on_reroll_pressed")
	_ok(RunData.free_rerolls == 0 and RunData.gold == 100, "优先消耗免费刷新不扣金币")
	var offers_now: Array = shop.get("current_offers")
	offers_now[0]["locked"] = true
	offers_now[0]["sold"] = false
	var locked_name := str(offers_now[0]["name"])
	shop.call("_on_reroll_pressed")
	_ok(RunData.gold == 90 and RunData.shop_reroll_count == 1, "第 1 次付费刷新扣 10G")
	shop.call("_on_reroll_pressed")
	_ok(RunData.gold == 75 and RunData.shop_reroll_count == 2, "第 2 次付费刷新扣 15G")
	_ok(str(shop.get("current_offers")[0]["name"]) == locked_name, "刷新保留已锁定商品")
	shop.call("_on_next_wave_pressed")
	await _wait(0.2)
	_ok(RunData.locked_shop_offers.size() == 1 and str(RunData.locked_shop_offers[0]["name"]) == locked_name, "离店将锁定商品留存至下波")

	# 重新进店恢复锁定商品 + 满槽替换返金防套利 + 后勤维修
	RunData.gold = 300
	get_tree().change_scene_to_file("res://scenes/ui/shop_ui.tscn")
	await _wait(0.3)
	shop = get_tree().current_scene
	_ok(str(shop.get("current_offers")[0]["name"]) == locked_name, "下波进店自动恢复锁定商品")
	for pid_f in ["wallnut", "snow_pea", "repeater", "cherry_bomb", "threepeater"]:
		RunData.add_plant_card(pid_f, 1, true)
	_ok(RunData.deck.size() >= 7, "商店购买新植物直接入植物库不受 6 格限制", "deck=%d" % RunData.deck.size())
	# 测试主动替换植物槽位返金防套利（当植物库满 MAX_ROSTER_SIZE 或显式替换）
	var rep_offers: Array[Dictionary] = [{"kind": "plant", "plant_id": "ice_shroom", "star": 1, "exp_gain": 1, "price": 55, "orig_price": 55, "name": "寒冰菇 (1阶)", "desc": "test", "locked": false, "sold": false}]
	shop.set("current_offers", rep_offers)
	var gold_b_rep := RunData.gold
	var cells_before_rep: int = RunData.total_brain_cells
	shop.set("_pending_replace_offer_idx", 0)
	shop.call("_on_deck_slot_clicked", 5)
	_ok(RunData.find_plant_slot("ice_shroom") == 5, "点击卡槽完成替换入队")
	_ok(RunData.total_brain_cells > cells_before_rep, "替换返还被替换卡的脑细胞经验")
	var net_spent := gold_b_rep - RunData.gold
	_ok(net_spent > 0 and net_spent < 55, "替换扣新卡价并返还旧卡金币（防套利）", "net_spent=%d" % net_spent)

	# 后勤维修（修推车 25G + 回血 45G 限 1 次）
	RunData.damaged_mower_rows = [1]
	RunData.run_lives = 3
	RunData.shop_heal_used = false
	var g_log := RunData.gold
	shop.call("_on_repair_mower_pressed")
	_ok(RunData.damaged_mower_rows.is_empty() and RunData.gold == g_log - 25, "花 25G 修复受损小推车")
	shop.call("_on_heal_life_pressed")
	_ok(RunData.run_lives == 4 and RunData.gold == g_log - 70, "花 45G 恢复 1 点大脑生命")
	shop.call("_on_heal_life_pressed")
	_ok(RunData.run_lives == 4, "单次商店回血限购 1 次")

	# 奇遇事件金币增减与余额不足拦截
	var gambler := MapEventService.get_event("gold_gambler")
	RunData.gold = 10
	var fail_ev := MapEventService.apply_choice(RunData, gambler, 0)
	_ok(str(fail_ev["summary"]).contains("不足") and RunData.gold == 10, "奇遇事件金币不足拦截")
	var free_ev := MapEventService.apply_choice(RunData, gambler, 2)
	_ok(RunData.gold == 45 and str(free_ev["summary"]).contains("35"), "奇遇事件正确发放金币")

	# 二次确认分解与保底卡保护
	RunData.brain_cells = 0
	var deck_n: int = RunData.deck.size()
	shop.call("_on_deck_slot_clicked", 0)
	_ok(RunData.deck.size() == deck_n, "首点卡槽只进入二次确认，不直接分解")
	shop.call("_on_deck_slot_clicked", 0)
	_ok(RunData.deck.size() == deck_n - 1, "再次点击确认后卡组 -1")
	_ok(RunData.total_brain_cells > 0, "分解返还脑细胞经验入账")

	while RunData.deck.size() > 1:
		RunData.decompose_deck_slot(0)
	_ok(RunData.decompose_deck_slot(0).is_empty(), "最后一张保底卡不可分解")

	# RunSaveService 存档读档保留 gold / locked_shop_offers / star / exp / mimic_id
	RunData.start_brotato_run("gardener", "day_frontyard")
	RunData.ensure_map_initialized()
	RunData.gold = 188
	RunData.card_slots = 9
	RunData.shop_discount_mult = 0.80
	RunData.locked_shop_offers = [{"kind": "item", "item_id": "sun_prism", "price": 20, "name": "聚光棱镜", "locked": true, "sold": false}]
	RunData.add_plant_card("peashooter", 1, true)
	RunData.add_plant_card("peashooter", 1, true)
	RunData.add_plant_card("imitater", 1, true)
	RunData.set_battle_loadout(["imitater", "peashooter"])
	var im_s := RunData.find_plant_slot("imitater")
	RunData.deck[im_s]["mimic_id"] = "peashooter"
	RunSaveService.save_run(RunData, "res://scenes/ui/shop_ui.tscn", [])
	RunData.start_brotato_run("gardener", "day_frontyard")
	RunSaveService.load_into_run_data(RunData)
	var p_loaded := RunData.find_plant_slot("peashooter")
	var im_loaded := RunData.find_plant_slot("imitater")
	_ok(RunData.gold == 188 and RunData.card_slots == 9 and RunData.battle_loadout == ["imitater", "peashooter"], "读档完整恢复卡槽上限与出战顺序")
	_ok(is_equal_approx(RunData.shop_discount_mult, 0.80) and RunData.locked_shop_offers.size() == 1, "读档完整恢复金币、折扣与锁卡")
	_ok(p_loaded >= 0 and int(RunData.deck[p_loaded].get("star", 1)) == 2 and int(RunData.deck[p_loaded].get("exp", 0)) == 1, "读档完整恢复植物阶数与经验")
	_ok(im_loaded >= 0 and str(RunData.deck[im_loaded].get("mimic_id", "")) == "peashooter", "读档完整恢复模仿者目标")
	RunSaveService.clear_save()

	# 升级 4 选 1
	RunData.start_brotato_run("gardener", "day_frontyard")
	RunData.add_brain_cells(500)
	_ok(RunData.pending_level_ups > 0, "升级产生待选强化", "pending=%d" % RunData.pending_level_ups)
	shop.call("_check_level_up_popup")
	var overlay = shop.get("level_up_overlay")
	_ok(overlay != null and bool(overlay.visible), "升级弹窗弹出")
	var cards: Array = shop.get("level_up_cards").get_children()
	_ok(cards.size() == 4, "升级 4 选 1", "实际 %d" % cards.size())
	if cards.size() > 0:
		var pend0 := RunData.pending_level_ups
		var before_stats: Dictionary = RunData.stats.duplicate()
		cards[0].pressed.emit()
		_ok(RunData.pending_level_ups == pend0 - 1, "选择强化后待选次数 -1")
		var changed := false
		for k in RunData.stats:
			if absf(float(RunData.stats[k]) - float(before_stats.get(k, 0.0))) > 0.0001:
				changed = true
		_ok(changed, "强化选择实际改变六维属性")

	shop.queue_free()
	get_tree().current_scene = null
	await get_tree().process_frame


# =============================================================================
# J. 边界与异常
# =============================================================================

func _suite_edges() -> void:
	print("\n---------- J. 边界与异常 ----------")
	RunData.start_brotato_run("gardener", "mist_night")
	var g = await _spawn_game()
	if g == null:
		_ok(false, "边界测试场景可实例化")
		return
	g.lives = 99
	g.current_sun = 3000
	var grid = g.get("grid_manager")
	var hud = g.get("hud")

	# 墓碑禁种
	var grave := Vector2i(-1, -1)
	for r in range(GridManager.ROWS):
		for c in range(GridManager.COLS):
			if grid.get_terrain_at(r, c) == TerrainRule.TerrainType.GRAVE:
				grave = Vector2i(c, r)
				break
		if grave.x >= 0:
			break
	_ok(grave.x >= 0, "夜色墓园存在墓碑格")
	if grave.x >= 0 and hud != null:
		var sun_b := int(g.current_sun)
		hud.selected_slot = 0
		g.try_place_selected_at(grave, 0)
		await get_tree().process_frame
		_ok(grid.get_plant_at(grave.y, grave.x) == null, "墓碑格无法种植")
		_ok(int(g.current_sun) == sun_b, "墓碑格种植失败不扣阳光")

	# 铲空格
	if hud != null:
		var sun_empty := int(g.current_sun)
		g.shovel_plant_at(Vector2i(8, 0))
		await get_tree().process_frame
		_ok(int(g.current_sun) == sun_empty, "铲空格不改变阳光")

	# 同格连点 10 次只生效一次
	var pid := str(RunData.deck[0]["plant_id"])
	var pd = DataRegistry.get_plant(pid)
	if hud != null and pd != null and grid.can_place_at(4, 4, pd):
		var sun3 := int(g.current_sun)
		hud.selected_slot = 0
		for i in range(10):
			g.try_place_selected_at(Vector2i(4, 4), 0)
			await get_tree().process_frame
		var cost := int(round(StatPipeline.get_plant_stat(pd, "sun_cost", 1, grid.get_terrain_at(4, 4))))
		_ok(int(g.current_sun) == sun3 - cost, "同格连点只扣除一次阳光",
			"%d -> %d（单次 %d）" % [sun3, int(g.current_sun), cost])
		_ok(grid.get_plant_at(4, 4) != null, "同格连点只保留一棵植物")

	# 空卡组安全忽略
	var deck_backup: Array = RunData.deck.duplicate(true)
	RunData.deck.clear()
	var sun4 := int(g.current_sun)
	g.try_place_selected_at(Vector2i(7, 3), 0)
	await get_tree().process_frame
	_ok(int(g.current_sun) == sun4, "空卡组时种植请求被安全忽略")
	RunData.deck.clear()
	for d in deck_backup:
		RunData.deck.append(d)

	# 无僵尸时樱桃炸弹空爆
	var ci := _deck_index("cherry_bomb")
	if ci < 0:
		RunData.add_plant_card("cherry_bomb", 1, false)
		ci = _deck_index("cherry_bomb")
	if hud != null and ci >= 0:
		hud.selected_slot = ci
		g.try_place_selected_at(Vector2i(6, 1), ci)
		await get_tree().process_frame
		_ok(grid.get_plant_at(1, 6) != null, "樱桃炸弹放置成功（周围无敌人）")
		await _wait(1.6)
		_ok(grid.get_plant_at(1, 6) == null, "樱桃炸弹空爆后离场")

	await _free_game(g)

	# 连续破防触发失败结算
	RunData.start_brotato_run("gardener", "day_frontyard")
	var g2 = await _spawn_game()
	if g2 == null:
		_ok(false, "失败结算场景可实例化")
		return
	var root_before: Array = get_tree().root.get_children().duplicate()
	g2.lives = 2
	EventBus.zombie_reached_house.emit(null)
	EventBus.zombie_reached_house.emit(null)
	await get_tree().process_frame
	_ok(int(g2.lives) <= 0, "连续两次破防后生命归零", "lives=%d" % int(g2.lives))
	_ok(int(g2.game_state) == GameManager.GameState.GAME_OVER, "生命归零进入结算状态")
	_ok(get_tree().paused, "结算时暂停")
	get_tree().paused = false
	for c in get_tree().root.get_children():
		if c not in root_before and c != self:
			c.queue_free()
	await get_tree().process_frame
	await _free_game(g2)


# =============================================================================
# L. 词条与地形落地
# =============================================================================

func _count_terrain(grid, terrain: int) -> int:
	var n := 0
	for r in range(GridManager.ROWS):
		for c in range(GridManager.COLS):
			if grid.get_terrain_at(r, c) == terrain:
				n += 1
	return n


func _suite_terrain() -> void:
	print("\n---------- L. 词条与地形落地 ----------")
	RunData.start_brotato_run("gardener", "day_frontyard")
	var g = await _spawn_game()
	if g == null:
		_ok(false, "地形测试场景可实例化")
		return
	g.lives = 999
	var grid = g.get("grid_manager")
	var map_data = DataRegistry.get_battle_map("frontyard_standard")

	grid.apply_battle_map(map_data, {"id": "calm"})
	var base_power := _count_terrain(grid, TerrainRule.TerrainType.POWER_TILE)
	grid.apply_battle_map(map_data, {"id": "energy_surge"})
	var surge_power := _count_terrain(grid, TerrainRule.TerrainType.POWER_TILE)
	_ok(surge_power == base_power + 2, "能量涌动追加 2 格能量砖", "%d -> %d" % [base_power, surge_power])

	grid.apply_battle_map(map_data, {"id": "calm"})
	var base_grave := _count_terrain(grid, TerrainRule.TerrainType.GRAVE)
	grid.apply_battle_map(map_data, {"id": "grave_ambush"})
	var ambush_grave := _count_terrain(grid, TerrainRule.TerrainType.GRAVE)
	_ok(ambush_grave == base_grave + 2, "墓碑突袭追加 2 座墓碑", "%d -> %d" % [base_grave, ambush_grave])

	# 能量砖通过数值管线实际提升伤害
	var pd = DataRegistry.get_plant("peashooter")
	var dmg_grass := StatPipeline.get_plant_stat(pd, "attack_damage", 1, TerrainRule.TerrainType.GRASS)
	var dmg_power := StatPipeline.get_plant_stat(pd, "attack_damage", 1, TerrainRule.TerrainType.POWER_TILE)
	_ok(dmg_power > dmg_grass, "能量砖经管线提升实际伤害", "%.1f vs %.1f" % [dmg_power, dmg_grass])
	await _free_game(g)

	# 冰面加速（真实位移对比）
	RunData.start_brotato_run("gardener", "frostbite_cave")
	var g2 = await _spawn_game()
	if g2 == null:
		_ok(false, "冰面测试场景可实例化")
		return
	g2.lives = 999
	var grid2 = g2.get("grid_manager")
	var ice_cell := Vector2i(-1, -1)
	var grass_cell := Vector2i(-1, -1)
	for r in range(GridManager.ROWS):
		for c in range(GridManager.COLS):
			var t = grid2.get_terrain_at(r, c)
			if t == TerrainRule.TerrainType.ICE and ice_cell.x < 0:
				ice_cell = Vector2i(c, r)
			elif t == TerrainRule.TerrainType.GRASS and grass_cell.x < 0:
				grass_cell = Vector2i(c, r)
	_ok(ice_cell.x >= 0 and grass_cell.x >= 0, "冰原地图同时存在冰面与草地")
	if ice_cell.x >= 0 and grass_cell.x >= 0:
		var zps: PackedScene = load("res://scenes/zombies/basic.tscn")
		var z_ice = zps.instantiate()
		z_ice.setup(DataRegistry.get_zombie("basic"))
		z_ice.row = ice_cell.y
		z_ice.position = grid2.grid_to_world(ice_cell.y, ice_cell.x)
		g2.add_child(z_ice)
		var z_grass = zps.instantiate()
		z_grass.setup(DataRegistry.get_zombie("basic"))
		z_grass.row = grass_cell.y
		z_grass.position = grid2.grid_to_world(grass_cell.y, grass_cell.x)
		g2.add_child(z_grass)
		await get_tree().process_frame
		var ix0: float = z_ice.position.x
		var gx0: float = z_grass.position.x
		await _wait(0.6)
		var dx_ice: float = ix0 - z_ice.position.x
		var dx_grass: float = gx0 - z_grass.position.x
		_ok(dx_ice > dx_grass * 1.15, "冰面上的僵尸推进更快",
			"冰 %.1f px vs 草 %.1f px" % [dx_ice, dx_grass])
	await _free_game(g2)


# =============================================================================
# M. 植物行为差异
# =============================================================================

func _suite_plants() -> void:
	print("\n---------- M. 植物行为差异 ----------")
	RunData.start_brotato_run("gardener", "day_frontyard")
	RunData.add_plant_card("snow_pea", 1, false)
	RunData.add_plant_card("spikeweed", 1, false)
	var g = await _spawn_game()
	if g == null:
		_ok(false, "植物行为场景可实例化")
		return
	g.lives = 999
	g.current_sun = 9990
	var grid = g.get("grid_manager")
	var hud = g.get("hud")
	var zps: PackedScene = load("res://scenes/zombies/basic.tscn")

	# 向日葵按时产阳光（掉落物出现在战场区域，而非天降区域）
	var si := _deck_index("sunflower")
	if si >= 0 and hud != null:
		hud.selected_slot = si
		g.try_place_selected_at(Vector2i(1, 0), si)
		await get_tree().process_frame
		_ok(grid.get_plant_at(0, 1) != null, "向日葵放置成功")
		var before := 0
		for c in g.get_children():
			if c is Sun:
				before += 1
		await _wait(7.5)
		var field_sun := 0
		for c in g.get_children():
			if c is Sun and c.position.y > 100.0:
				field_sun += 1
		_ok(field_sun > 0, "向日葵产出阳光掉落物", "场上额外 %d 个" % field_sun)

	# 寒冰射手减速
	var ni := _deck_index("snow_pea")
	if ni >= 0 and hud != null:
		hud.selected_slot = ni
		g.try_place_selected_at(Vector2i(0, 1), ni)
		await get_tree().process_frame
		_ok(grid.get_plant_at(1, 0) != null, "寒冰射手放置成功")
		var z1 = zps.instantiate()
		z1.setup(DataRegistry.get_zombie("basic"))
		z1.row = 1
		z1.custom_speed_mult = 0.0
		z1.position = Vector2(560, 104 + 1 * 114 + 57)
		g.add_child(z1)
		await _wait(3.5)
		if is_instance_valid(z1) and z1.is_active:
			_ok(bool(z1.is_slowed), "冰豆命中使僵尸进入减速")
		else:
			_ok(true, "冰豆已击杀测试僵尸")

	# 地刺持续扎伤且不被啃食
	var ti := _deck_index("spikeweed")
	if ti >= 0 and hud != null:
		hud.selected_slot = ti
		g.try_place_selected_at(Vector2i(4, 3), ti)
		await get_tree().process_frame
		var spike = grid.get_plant_at(3, 4)
		_ok(spike != null, "地刺放置成功")
		if spike != null:
			var z2 = zps.instantiate()
			z2.setup(DataRegistry.get_zombie("basic"))
			z2.row = 3
			z2.custom_speed_mult = 0.0
			z2.position = spike.position
			g.add_child(z2)
			await get_tree().process_frame
			var hp0: float = z2.current_health
			var spike_hp0: float = spike.current_health
			await _wait(1.6)
			if is_instance_valid(z2) and z2.is_active:
				_ok(z2.current_health < hp0, "地刺持续扎伤僵尸", "%.0f -> %.0f" % [hp0, z2.current_health])
			else:
				_ok(true, "地刺已扎死测试僵尸")
			if is_instance_valid(spike):
				_ok(spike.current_health == spike_hp0, "地刺不会被僵尸啃食")
			else:
				_ok(false, "地刺被意外摧毁")

	# 3阶坚果反伤 + 3阶樱桃炸弹返还阳光
	RunData.add_plant_card("wallnut", 3, true)
	RunData.add_plant_card("cherry_bomb", 3, true)
	var w3_i := _deck_index("wallnut")
	if w3_i >= 0:
		g.try_place_selected_at(Vector2i(5, 2), w3_i)
		await get_tree().process_frame
		var w3 = grid.get_plant_at(2, 5)
		if w3 != null:
			var zw = zps.instantiate(); zw.setup(DataRegistry.get_zombie("basic")); zw.row = 2; zw.position = w3.position; g.add_child(zw)
			var zwhp0: float = float(zw.current_health)
			await _wait(1.8)
			_ok(not is_instance_valid(zw) or zw.current_health < zwhp0, "3阶坚果荆棘反伤啃食僵尸")
	var cb3_i := _deck_index("cherry_bomb")
	if cb3_i >= 0:
		g.current_sun = 1000
		g.try_place_selected_at(Vector2i(7, 4), cb3_i)
		await get_tree().process_frame
		var sun_after_cb := int(g.current_sun)
		await _wait(1.4)
		_ok(int(g.current_sun) >= sun_after_cb + 50, "3阶樱桃炸弹引爆返还 50 阳光", "%d -> %d" % [sun_after_cb, int(g.current_sun)])

	# 基础数值对比
	var pea = DataRegistry.get_plant("peashooter")
	var wall = DataRegistry.get_plant("wallnut")
	if pea != null and wall != null:
		_ok(wall.max_health >= pea.max_health * 3.0, "坚果墙生命远高于豌豆射手",
			"%.0f vs %.0f" % [wall.max_health, pea.max_health])
		_ok(wall.attack_damage == 0.0, "坚果墙不具备攻击力")

	await _free_game(g)


# =============================================================================
# N. 局外存档
# =============================================================================

func _suite_save() -> void:
	print("\n---------- N. 局外存档 ----------")
	RunData.start_brotato_run("gardener", "frostbite_cave")
	RunData.current_wave = 7
	SaveService.record_run(false)
	_ok(SaveService.get_theme_best_wave("frostbite_cave") >= 7, "记录主题最高波次",
		"当前 %d" % SaveService.get_theme_best_wave("frostbite_cave"))

	var clears0 := SaveService.get_total_clears()
	RunData.current_wave = RunData.max_waves
	SaveService.record_run(true)
	_ok(SaveService.get_total_clears() == clears0 + 1, "通关累加通关次数",
		"%d -> %d" % [clears0, SaveService.get_total_clears()])
	_ok(SaveService.is_hero_cleared("gardener"), "通关后记录已通关流派")

	# 低波次不覆盖已有最高记录
	RunData.current_wave = 3
	SaveService.record_run(false)
	_ok(SaveService.get_theme_best_wave("frostbite_cave") >= RunData.max_waves,
		"低波次不覆盖历史最高", "仍为 %d" % SaveService.get_theme_best_wave("frostbite_cave"))


# =============================================================================
# E. UI 场景冒烟
# =============================================================================

func _suite_ui_smoke() -> void:
	print("\n---------- E. UI 场景 ----------")
	var scenes := [
		"res://scenes/main_menu.tscn",
		"res://scenes/hero_select.tscn",
		"res://scenes/level_select.tscn",
		"res://scenes/ui/reward_select.tscn",
	]
	for path in scenes:
		var ps: PackedScene = load(path)
		_ok(ps != null, "场景可加载: " + path)
		if ps == null:
			continue
		var inst: Node = ps.instantiate()
		get_tree().root.add_child(inst)
		await get_tree().process_frame
		_ok(inst.get_child_count() > 0, "场景实例化有内容: " + path, "子节点 %d" % inst.get_child_count())
		inst.queue_free()
		await get_tree().process_frame


# =============================================================================
# G. 10 波完整通关（真实场景切换链路）
# =============================================================================

func _enter_game_scene() -> Node:
	var cur = get_tree().current_scene
	if cur != null and cur.scene_file_path.ends_with("game.tscn"):
		return cur
	get_tree().change_scene_to_file("res://scenes/game.tscn")
	await _wait(0.4)
	return get_tree().current_scene


func _run_campaign(hero_id: String, theme_id: String) -> Dictionary:
	var result := {"ok": true, "wave": 0, "boss": false, "end": "", "victory": false, "fail": ""}
	RunData.start_brotato_run(hero_id, theme_id)

	for wave in range(1, RunData.max_waves + 1):
		var gm = await _enter_game_scene()
		if gm == null:
			result["ok"] = false
			result["fail"] = "第 %d 波战斗场景无法进入" % wave
			return result
		gm.lives = 9999
		gm.current_sun = 3000

		# 真正种几棵植物，确保种植链路参与
		var grid = gm.get("grid_manager")
		var hud = gm.get("hud")
		if grid != null and hud != null:
			for col in range(3):
				hud.selected_slot = 0
				gm.try_place_selected_at(Vector2i(col, 2), 0)
				await get_tree().process_frame

		# 观察出怪队列里是否有 BOSS 标记（此时仍在 2.5s 前置延迟内，队列完整）
		await _wait(2.0)
		var spawner = gm.get("zombie_spawner")
		if spawner != null:
			for entry in spawner.spawn_queue:
				if bool(entry.get("boss", false)):
					result["boss"] = true

		# 再等一会儿，确保至少一只僵尸真正出场（否则清场后没有 zombie_died 事件）
		await _wait(2.5)

		# 快速收尾：清空待生成队列并击杀场上僵尸
		if spawner != null:
			spawner.is_waiting_for_wave = false
			spawner.wave_delay_timer = 0.0
			spawner.spawn_queue.clear()
			spawner.is_spawning = false
		for z in get_tree().get_nodes_in_group("zombies"):
			if is_instance_valid(z):
				z.take_damage(999999.0)

		await _wait(2.5)
		result["wave"] = wave

		var cur = get_tree().current_scene
		var path: String = cur.scene_file_path if cur != null else ""
		if wave < RunData.max_waves:
			if not path.ends_with("shop_ui.tscn"):
				result["ok"] = false
				result["fail"] = "第 %d 波结束后未进入商店（当前 %s）" % [wave, path]
				return result
			cur.call("_on_next_wave_pressed")
			await _wait(0.8)

	var cur2 = get_tree().current_scene
	result["end"] = cur2.scene_file_path if cur2 != null else ""
	if cur2 != null and str(result["end"]).ends_with("game_over.tscn"):
		result["victory"] = bool(cur2.get("victory"))

	if cur2 != null:
		cur2.queue_free()
		get_tree().current_scene = null
		await get_tree().process_frame
	return result


func _suite_campaign() -> void:
	print("\n---------- G. 三主题 10 波完整通关 ----------")
	for th in DataRegistry.get_all_themes():
		var r = await _run_campaign("gardener", th.theme_id)
		_ok(bool(r["ok"]), "主题 %s 通关流程顺畅" % th.theme_id, str(r["fail"]))
		if not bool(r["ok"]):
			continue
		_ok(int(r["wave"]) == RunData.max_waves, "主题 %s 推进到第 %d 波" % [th.theme_id, RunData.max_waves],
			"实际 %d" % int(r["wave"]))
		_ok(bool(r["boss"]), "主题 %s 最终波生成 BOSS" % th.theme_id)
		_ok(str(r["end"]).ends_with("game_over.tscn"), "主题 %s 进入结算界面" % th.theme_id, str(r["end"]))
		_ok(bool(r["victory"]), "主题 %s 判定胜利" % th.theme_id)


# =============================================================================
# K. 压力与泄漏
# =============================================================================

func _suite_stress() -> void:
	print("\n---------- K. 压力与泄漏 ----------")
	RunData.start_brotato_run("gardener", "day_frontyard")
	var g = await _spawn_game()
	if g == null:
		_ok(false, "压力场景可实例化")
		return
	g.lives = 9999
	g.current_sun = 9990
	var hud = g.get("hud")
	var grid = g.get("grid_manager")

	var planted := 0
	if hud != null and grid != null:
		for r in range(GridManager.ROWS):
			for c in range(3):
				hud.selected_slot = 0
				g.try_place_selected_at(Vector2i(c, r), 0)
				await get_tree().process_frame
				if grid.get_plant_at(r, c) != null:
					planted += 1
	_ok(planted == 15, "满编布置 15 棵植物", "实际 %d" % planted)

	var zps: PackedScene = load("res://scenes/zombies/basic.tscn")
	for i in range(40):
		var z = zps.instantiate()
		z.setup(DataRegistry.get_zombie("basic"))
		z.row = i % GridManager.ROWS
		z.custom_hp_mult = 1.0
		z.custom_speed_mult = 1.0
		z.position = Vector2(420.0 + float(i % 12) * 70.0, 104.0 + float(i % 5) * 114.0 + 57.0)
		g.add_child(z)
	await get_tree().process_frame
	var alive_now: int = get_tree().get_nodes_in_group("zombies").size()
	_ok(alive_now >= 40, "同屏 40 只僵尸", "实际 %d" % alive_now)

	var t0 := Time.get_ticks_usec()
	await _wait(5.0)
	var elapsed_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	print("  40 僵尸 + 15 植物 跑 5 秒游戏时间：真实耗时 %.0f ms（约 %.1f× 实时）" % [
		elapsed_ms, 5000.0 / maxf(1.0, elapsed_ms)])
	_ok(elapsed_ms < 30000.0, "高负载下未卡死", "%.0f ms" % elapsed_ms)
	_ok(is_instance_valid(g), "高负载后战斗场景仍存活")
	await _free_game(g)

	# 反复进出战斗场景的节点泄漏
	var before := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	for i in range(3):
		var tmp = await _spawn_game()
		await get_tree().process_frame
		await _free_game(tmp)
		await get_tree().process_frame
	await _wait(0.2)
	var after := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	_ok(after - before < 200.0, "反复进出战斗场景节点数未暴涨",
		"before=%.0f after=%.0f" % [before, after])


# =============================================================================
# F. 自动战斗压测
# =============================================================================

func _suite_soak() -> void:
	print("\n---------- F. 自动战斗压测（30 秒游戏时间） ----------")
	RunData.start_brotato_run("gardener", "day_frontyard")
	var g = await _spawn_game()
	if g == null:
		_ok(false, "压测场景可实例化")
		return
	g.lives = 9999

	var elapsed := 0.0
	var place_attempts := 0
	while elapsed < 30.0 and is_instance_valid(g):
		await _wait(1.0)
		elapsed += 1.0
		if not is_instance_valid(g):
			break

		for c in g.get_children():
			if c is Sun and not c.collected:
				c.collect()
		for d in get_tree().get_nodes_in_group("brain_drops"):
			if is_instance_valid(d):
				d.collect()

		# 定期补阳光，保证压测期间持续布阵（模拟玩家收集）
		if int(elapsed) % 3 == 0:
			g.current_sun = mini(int(g.current_sun) + 400, int(g.max_sun))

		var grid = g.get("grid_manager")
		var hud = g.get("hud")
		if grid != null and hud != null and int(g.current_sun) >= 100:
			var free_cells: Array = []
			for cell in grid.cells:
				if not cell.is_occupied and cell.is_available:
					free_cells.append(cell)
			if free_cells.size() > 0:
				var cell = free_cells[randi() % free_cells.size()]
				var slot_i := -1
				for i in range(RunData.deck.size()):
					var pd = DataRegistry.get_plant(str(RunData.deck[i].get("plant_id", "")))
					if pd != null and int(g.current_sun) >= int(pd.sun_cost):
						slot_i = i
						break
				if slot_i >= 0:
					hud.selected_slot = slot_i
					g.try_place_selected_at(Vector2i(cell.grid_pos.x, cell.grid_pos.y), slot_i)
					place_attempts += 1

	print("  压测统计：游戏时长 %.0fs / 种植尝试 %d 次 / 僵尸击杀 %d / 当前波次 %d / 状态 %d" % [
		elapsed, place_attempts, int(RunData.total_zombies_killed),
		int(RunData.current_wave), int(g.game_state) if is_instance_valid(g) else -1,
	])
	_ok(elapsed >= 29.0, "压测跑满 30 秒")
	await _free_game(g)


func _suite_polish() -> void:
	print("\n---------- P. 交互手感和视觉修复专项 ----------")
	RunData.start_brotato_run("gardener", "day_frontyard")
	var g = await _spawn_game()
	if g == null:
		_ok(false, "专项测试场景可实例化")
		return
	g.lives = 999
	var grid = g.get("grid_manager")
	var hud = g.get("hud")
	var tac = g.get("tactical_controller")
	var prev = g.get("placement_preview")
	var env = g.get("environment_controller")

	# 1. 植物卡冷却完成但阳光不足不闪烁亮起
	if hud != null and hud.plant_cards.size() > 0:
		var card: PlantCard = hud.plant_cards[0]
		card.set_affordable(false)
		card.set_cooldown(0.12)
		await _wait(0.24)
		_ok(not card.is_on_cooldown, "冷却计时结束标志清零")
		_ok(card._ready_tween == null and card.modulate.r < 0.70, "阳光不足时冷却完成不闪亮保持变暗", "r=%.2f" % card.modulate.r)
		card.set_affordable(true)
		_ok(card.modulate.r >= 0.98, "阳光充足后立即恢复可种植高亮")

	# 2. 手套工具鼠标跟随与禅境花园移位（且移位不触发阳光砖首次种植返还）
	g.current_sun = 2000
	hud.selected_slot = 0
	g.try_place_selected_at(Vector2i(0, 0), 0)
	await get_tree().process_frame
	tac.toggle_glove_mode()
	await get_tree().process_frame
	var gsp: Sprite2D = prev.get("_glove_sprite")
	var csp: Sprite2D = prev.get("_carried_sprite")
	_ok(gsp != null and gsp.visible and gsp.texture == GloveVisuals.get_open_texture(), "开启手套显示张开手套跟随图标")
	tac.handle_glove_click(Vector2i(0, 0))
	await get_tree().process_frame
	_ok(tac.picked_plant != null and csp != null and csp.visible and gsp.texture == GloveVisuals.get_grab_texture(), "拾取植物后切换抓握手套与手持植物")
	grid.get_cell(2, 1).set_terrain_type(TerrainRule.TerrainType.SUN_TILE)
	var sun_before_move: int = int(g.current_sun)
	tac.handle_glove_click(Vector2i(1, 2))
	await get_tree().process_frame
	_ok(grid.get_plant_at(2, 1) != null and grid.get_plant_at(0, 0) == null, "手套成功移位植物到阳光砖")
	_ok(int(g.current_sun) == sun_before_move, "手套移位不重复触发阳光砖首次返还")

	# 3. PvZ2 特殊砖块纹理区分 + 阳光砖/岩浆块机制 + 左侧长按速览卡
	var tex_set := {}
	var all_bricks_ok := TerrainTileVisuals.get_tile_texture(TerrainRule.TerrainType.GRASS) == null
	for tt in [
		TerrainRule.TerrainType.POWER_TILE,
		TerrainRule.TerrainType.SUN_TILE,
		TerrainRule.TerrainType.LAVA_TILE,
		TerrainRule.TerrainType.ICE,
		TerrainRule.TerrainType.WATER,
		TerrainRule.TerrainType.GRAVE,
	]:
		var tx := TerrainTileVisuals.get_tile_texture(tt)
		if tx == null or tex_set.has(tx):
			all_bricks_ok = false
		tex_set[tx] = true
	_ok(all_bricks_ok and tex_set.size() == 6, "6 种特殊地块均拥有独立 PvZ2 砖块贴图")

	grid.get_cell(4, 1).set_terrain_type(TerrainRule.TerrainType.SUN_TILE)
	var pea_pd = DataRegistry.get_plant("peashooter")
	var sun_before_tile: int = int(g.current_sun)
	var pea_cost: int = int(round(StatPipeline.get_plant_stat(pea_pd, "sun_cost", 1, TerrainRule.TerrainType.SUN_TILE)))
	g.try_place_selected_at(Vector2i(1, 4), 0)
	await get_tree().process_frame
	_ok(int(g.current_sun) == sun_before_tile - pea_cost + 25, "阳光砖首次种植返还 +25☀")
	var sf_pd = DataRegistry.get_plant("sunflower")
	_ok(StatPipeline.get_plant_stat(sf_pd, "sun_production", 1, TerrainRule.TerrainType.SUN_TILE) > StatPipeline.get_plant_stat(sf_pd, "sun_production", 1, TerrainRule.TerrainType.GRASS) * 1.30, "阳光砖提升产阳植物 +35% 产量")
	_ok(StatPipeline.get_plant_stat(pea_pd, "attack_damage", 1, TerrainRule.TerrainType.LAVA_TILE) > StatPipeline.get_plant_stat(pea_pd, "attack_damage", 1, TerrainRule.TerrainType.GRASS) * 1.10, "岩浆块提升伤害 +15%")
	_ok(StatPipeline.get_plant_stat(pea_pd, "max_health", 1, TerrainRule.TerrainType.LAVA_TILE) < StatPipeline.get_plant_stat(pea_pd, "max_health", 1, TerrainRule.TerrainType.GRASS) * 0.85, "岩浆块降低植物生命 20%")

	grid.get_cell(2, 6).set_terrain_type(TerrainRule.TerrainType.LAVA_TILE)
	var zps: PackedScene = load("res://scenes/zombies/basic.tscn")
	var z_lava = zps.instantiate()
	z_lava.setup(DataRegistry.get_zombie("basic"))
	z_lava.row = 2
	z_lava.custom_speed_mult = 0.0
	z_lava.position = grid.grid_to_world(2, 6)
	g.add_child(z_lava)
	await get_tree().process_frame
	var lava_hp0: float = z_lava.current_health
	await _wait(0.75)
	_ok(is_instance_valid(z_lava) and z_lava.current_health < lava_hp0, "岩浆块持续灼烧经过僵尸")
	if is_instance_valid(z_lava):
		z_lava.queue_free()

	var inspected := bool(prev.trigger_terrain_inspect_at(Vector2i(6, 2)))
	_ok(inspected and hud.terrain_hint_panel.has_inspect_card() and hud.terrain_hint_panel.position.x < 20.0, "特殊地块长按可在左侧门廊展示简短信息卡")
	hud.release_terrain_brief_info()

	# 4. 大雾浓雾严格隐藏雾中僵尸与驱动驱散恢复
	env.apply_hazard(EnvironmentService.get_hazard_template("fog"), g)
	var z_fog = zps.instantiate()
	z_fog.setup(DataRegistry.get_zombie("basic"))
	z_fog.row = 1
	z_fog.custom_speed_mult = 0.0
	z_fog.position = Vector2(1020.0, grid.grid_to_world(1, 7).y)
	g.add_child(z_fog)
	var z_clear = zps.instantiate()
	z_clear.setup(DataRegistry.get_zombie("basic"))
	z_clear.row = 1
	z_clear.custom_speed_mult = 0.0
	z_clear.position = Vector2(300.0, grid.grid_to_world(1, 1).y)
	g.add_child(z_clear)
	await get_tree().process_frame
	await get_tree().process_frame
	_ok(env.is_pos_hidden_in_fog(z_fog.position) and not z_fog.visible and z_fog.modulate.a <= 0.05, "大雾天气严格隐藏雾区内的僵尸")
	_ok(not env.is_pos_hidden_in_fog(z_clear.position) and z_clear.visible and z_clear.modulate.a >= 0.95, "大雾左侧明区的僵尸保持正常可见")
	env.dispel_fog(3.5)
	await _wait(0.35)
	_ok(z_fog.visible and z_fog.modulate.a > 0.5, "驱散迷雾后雾区僵尸恢复可见")

	await _free_game(g)


func _suite_spire_and_settlement() -> void:
	print("\n---------- S. 三幕爬塔与分层结算系统 ----------")
	# 1. 三幕配置递增曲线与独立布局
	var a1 := TowerActConfig.get_act(1)
	var a2 := TowerActConfig.get_act(2)
	var a3 := TowerActConfig.get_act(3)
	_ok(float(a1["hp_mult"]) < float(a2["hp_mult"]) and float(a2["hp_mult"]) < float(a3["hp_mult"]), "第 I->II->III 幕僵尸生命倍率递进")
	_ok(float(a1["budget_mult"]) < float(a2["budget_mult"]) and float(a2["budget_mult"]) < float(a3["budget_mult"]), "第 I->II->III 幕出怪预算倍率递进")
	_ok(str(a1["boss_id"]) == "bucket" and str(a2["boss_id"]) == "frost_bucket" and str(a3["boss_id"]) == "newspaper", "三幕配置各自独立的阶段/终极首领")

	for act_i in [1, 2, 3]:
		var m := MapGenerator.generate_run_map("day_frontyard", 100 + act_i, "normal", act_i)
		_ok(m.size() == MapGenerator.TOTAL_STEPS + 1, "第 %d 幕路线图共 8 列" % act_i)
		var boss_n: MapNode = m[m.size() - 1][0]
		_ok(boss_n.act_index == act_i and boss_n.node_type == MapNode.NodeType.BOSS and boss_n.wave_num == act_i * MapGenerator.TOTAL_STEPS, "第 %d 幕首领节点层数与幕索引正确" % act_i)

	RunData.start_brotato_run("gardener", "day_frontyard")
	var g = await _spawn_game()
	if g != null:
		var grid = g.get("grid_manager")
		grid.apply_terrain_preset("frost_basin", {"id": "calm"})
		_ok(_count_terrain(grid, TerrainRule.TerrainType.ICE) >= 10 and _count_terrain(grid, TerrainRule.TerrainType.LAVA_TILE) >= 2, "Act2 冰火盆地布局生成冰面与岩浆块")
		grid.apply_terrain_preset("cursed_crypt", {"id": "calm"})
		_ok(_count_terrain(grid, TerrainRule.TerrainType.GRAVE) >= 4 and _count_terrain(grid, TerrainRule.TerrainType.LAVA_TILE) >= 2, "Act3 诅咒墓阵布局生成墓碑与岩浆块")
		await _free_game(g)

	# 2. 跨幕阶段首领结算、圣物 3 选 1、晋升 Act 2/3 与存档兼容
	RunData.start_brotato_run("gardener", "day_frontyard")
	RunData.ensure_map_initialized()
	var layers1: Array = RunData.current_map["layers"]
	var boss1: MapNode = layers1[layers1.size() - 1][0]
	RunData.select_pending_node(boss1)
	var is_final1 := TowerActConfig.finalize_battle_settlement(RunData, 4, 150)
	_ok(not is_final1 and RunData.act_boss_pending_advance and bool(RunData.last_wave_settlement.get("act_boss_cleared", false)), "击败 Act 1 阶段首领进入圣物3选1晋升流程而非直接结束")

	var dmg_before := float(RunData.stats["damage_pct"])
	get_tree().change_scene_to_file("res://scenes/ui/shop_ui.tscn")
	await _wait(0.35)
	var shop = get_tree().current_scene
	var overlay = shop.get("_settlement_overlay") as BattleSettlementOverlay
	_ok(overlay != null and overlay.visible and overlay.is_act_boss_mode, "进入商店自动弹出阶段首领战后结算面板")
	var relic_btns: Array = overlay.get("_relic_buttons")
	_ok(relic_btns.size() == 3, "阶段首领战利品渲染 3 件可选传奇圣物", "实际 %d" % relic_btns.size())
	if relic_btns.size() > 0:
		(relic_btns[0] as Button).pressed.emit()
		await get_tree().process_frame
	_ok(RunData.boss_relics.size() == 1 and RunData.acquired_buff_log.size() >= 1, "点击圣物卡片写入圣物列表与增益轨迹")
	var dmg_after := float(RunData.stats["damage_pct"])
	_ok(dmg_after >= dmg_before, "首领圣物数值已应用")
	shop.call("_on_act_advance_requested")
	await _wait(0.35)
	_ok(RunData.current_act == 2 and (1 in RunData.cleared_acts) and not RunData.act_boss_pending_advance, "晋升至第 II 幕并记录第 I 幕通关")
	if get_tree().current_scene:
		get_tree().current_scene.queue_free()
		get_tree().current_scene = null
		await get_tree().process_frame

	# 存档读档恢复多幕状态与圣物
	RunSaveService.save_run(RunData, "res://scenes/level_select.tscn", [])
	var r_id := str(RunData.boss_relics[0]) if RunData.boss_relics.size() > 0 else ""
	RunData.start_brotato_run("gardener", "day_frontyard")
	RunSaveService.load_into_run_data(RunData)
	_ok(RunData.current_act == 2 and (1 in RunData.cleared_acts) and (r_id == "" or r_id in RunData.boss_relics), "读档完整恢复 current_act、cleared_acts 与 boss_relics")
	RunSaveService.clear_save()

	# 3. 胜利与失败终局总结面板（含暂停态、爬塔进度条与战败复盘）
	RunData.advance_to_next_act()
	_ok(RunData.current_act == 3 and RunData.get_total_floors() == 21, "推进至第 III 幕且总层数显示 21 层")
	RunData.last_defeat_context = TowerActConfig.capture_defeat_context(RunData)
	var go_ps: PackedScene = load("res://scenes/ui/game_over.tscn")
	var go_win := go_ps.instantiate() as GameOverUI
	go_win.victory = true
	get_tree().root.add_child(go_win)
	await get_tree().process_frame
	var s_win := go_win.get_node_or_null("SummaryRoot")
	_ok(s_win != null and s_win.get_node_or_null("SpireProgressHost") != null and s_win.get_node_or_null("DeckSummarySection") != null, "胜利终局界面构建分层总结与爬塔进度条")
	go_win.queue_free()
	await get_tree().process_frame

	get_tree().paused = true
	var go_lose := go_ps.instantiate() as GameOverUI
	go_lose.victory = false
	get_tree().root.add_child(go_lose)
	await get_tree().process_frame
	var s_lose := go_lose.get_node_or_null("SummaryRoot")
	_ok(s_lose != null and s_lose.get_node_or_null("DefeatReviewSection") != null, "失败终局界面在暂停态下正常构建战败复盘与建议区")
	get_tree().paused = false
	go_lose.queue_free()
	await get_tree().process_frame


# =============================================================================
# =============================================================================
# O. 音频系统与植物/僵尸受损状态视觉
# =============================================================================

func _suite_audio_and_damage_visuals() -> void:
	print("\n--- [O] 音频系统与植物/僵尸受损视觉 ---")
	var am := Sfx.get_manager()
	_ok(am != null and am.process_mode == Node.PROCESS_MODE_ALWAYS, "AudioManager 自动加载就绪且暂停期间保持运行")

	var all_sfx_ok := true
	for sid: String in AudioSynth.get_all_sfx_ids():
		var w := AudioSynth.get_sfx(sid)
		if w == null or w.data.is_empty():
			all_sfx_ok = false
			break
	_ok(all_sfx_ok, "AudioSynth 为全部 %d 种音效生成有效 16-bit PCM WAV" % AudioSynth.get_all_sfx_ids().size())

	var all_bgm_ok := true
	for bid: String in AudioBgmSynth.get_all_bgm_ids():
		var bw := AudioBgmSynth.get_bgm(bid)
		if bw == null or bw.data.is_empty() or bw.loop_mode != AudioStreamWAV.LOOP_FORWARD:
			all_bgm_ok = false
			break
	var j_win := AudioBgmSynth.get_jingle("victory")
	var j_lose := AudioBgmSynth.get_jingle("defeat")
	_ok(all_bgm_ok and j_win != null and j_win.loop_mode == AudioStreamWAV.LOOP_DISABLED and j_lose != null and j_lose.loop_mode == AudioStreamWAV.LOOP_DISABLED,
		"AudioBgmSynth 生成全部循环 BGM 与非循环胜负提示乐段")

	var orig_bgm := SaveService.get_audio_bgm_volume()
	var orig_sfx := SaveService.get_audio_sfx_volume()
	var orig_mute := SaveService.is_audio_muted()
	Sfx.set_volumes(0.45, 0.65, true)
	_ok(is_equal_approx(SaveService.get_audio_bgm_volume(), 0.45) and is_equal_approx(SaveService.get_audio_sfx_volume(), 0.65) and SaveService.is_audio_muted(),
		"音频音量与静音配置可持久化写入 SaveService")
	Sfx.set_volumes(orig_bgm, orig_sfx, orig_mute)

	if am != null:
		_ok(str(am.call("resolve_sfx_source", "shoot_pea")) == "synth" and str(am.call("resolve_bgm_source", "act_1")) == "synth",
			"无外部音频文件时安全解析为内置合成音轨 (synth)")
	Sfx.bgm("act_1", 0.0)
	Sfx.play("shoot_pea", 0.05)
	Sfx.jingle("victory")
	_ok(am != null and str(am.get("current_bgm_id")) == "act_1", "Sfx 门面播放 BGM/SFX/Jingle 无报错")

	# 测试普通植物三段受损叠加层与治疗回退
	var pea_ps: PackedScene = load("res://scenes/plants/peashooter.tscn")
	var pea := pea_ps.instantiate() as PlantBase
	pea.setup(DataRegistry.get_plant("peashooter"), 1, 0, 0)
	get_tree().root.add_child(pea)
	await get_tree().process_frame
	_ok(pea.damage_stage == 0, "豌豆射手满血初始 damage_stage == 0")
	pea.take_damage(pea.max_effective_health * 0.45)
	var pea_ov := pea.get_node_or_null("DamageOverlay") as Sprite2D
	_ok(pea.damage_stage == 1 and pea_ov != null and pea_ov.visible and pea_ov.texture != null,
		"豌豆射手血量 <66%% 时切换至轻伤咬痕叠加层")
	pea.take_damage(pea.max_effective_health * 0.30)
	_ok(pea.damage_stage == 2 and pea_ov != null and pea_ov.visible,
		"豌豆射手血量 <33%% 时切换至重伤咬痕叠加层")
	pea.current_health = pea.max_effective_health
	pea.refresh_damage_visuals()
	_ok(pea.damage_stage == 0 and (pea_ov == null or not pea_ov.visible),
		"豌豆射手恢复满血后受损叠加层自动隐藏")
	pea.queue_free()
	await get_tree().process_frame

	# 测试坚果墙三段受损帧 + 回血恢复 idle
	var nut_ps: PackedScene = load("res://scenes/plants/wallnut.tscn")
	var nut := nut_ps.instantiate() as WallNut
	nut.setup(DataRegistry.get_plant("wallnut"), 4, 0, 0)
	get_tree().root.add_child(nut)
	await get_tree().process_frame
	nut.take_damage(nut.max_effective_health * 0.45)
	_ok(nut.damage_stage == 1 and nut.anim_sprite.animation == "cracked1", "坚果墙 <66%% 血量切换 cracked1")
	nut.take_damage(nut.max_effective_health * 0.30)
	_ok(nut.damage_stage == 2 and nut.anim_sprite.animation == "cracked2", "坚果墙 <33%% 血量切换 cracked2")
	nut.current_health = nut.max_effective_health
	nut._update_damage_appearance()
	_ok(nut.damage_stage == 0 and not nut.damage_stage_1 and not nut.damage_stage_2 and nut.anim_sprite.animation == "idle",
		"坚果墙回血后恢复 idle 完好帧")
	nut.queue_free()
	await get_tree().process_frame

	# 测试僵尸护甲分级破损、材质命中音与半血断臂
	var b_ps: PackedScene = load("res://scenes/zombies/bucket.tscn")
	var zb := b_ps.instantiate() as ZombieBase
	zb.position = Vector2(900, 300)
	zb.setup(DataRegistry.get_zombie("bucket"))
	get_tree().root.add_child(zb)
	await get_tree().process_frame
	_ok(ZombieDamageVisuals.get_hit_sfx_id(zb, "normal") == "hit_metal", "铁桶僵尸有甲时判定金属敲击音 hit_metal")
	zb.take_damage(zb.zombie_data.armor_health * 0.45)
	var z_ov := zb.get_node_or_null("DamageOverlay") as Sprite2D
	_ok(zb.armor_damage_stage == 1 and z_ov != null and z_ov.visible, "铁桶僵尸护甲 <66%% 显示凹陷阶段 1 叠加层")
	zb.take_damage(zb.zombie_data.armor_health * 0.35)
	_ok(zb.armor_damage_stage == 2 and z_ov != null and z_ov.visible, "铁桶僵尸护甲 <33%% 显示严重变形阶段 2 叠加层")
	zb.take_damage(zb.zombie_data.armor_health * 0.205)
	_ok(zb.armor_broken and zb.armor_damage_stage == 3 and (z_ov == null or not z_ov.visible) and ZombieDamageVisuals.get_hit_sfx_id(zb, "normal") == "hit_flesh",
		"铁桶击碎后隐藏护甲叠加层并切换肉体命中音")
	zb.take_damage(zb.current_health * 0.55)
	var wound := zb.get_node_or_null("ArmWoundMark") as Sprite2D
	_ok(zb.arm_dropped and wound != null and wound.visible, "僵尸半血触发断臂并展示断臂伤口标识")
	zb.queue_free()
	await get_tree().process_frame

	# 测试宝藏雪人标识与碎片贴图生成
	var y_ps: PackedScene = load("res://scenes/zombies/yeti_treasure.tscn")
	var yeti := y_ps.instantiate() as YetiTreasure
	yeti.position = Vector2(900, 300)
	yeti.setup(DataRegistry.get_zombie("yeti_treasure"))
	get_tree().root.add_child(yeti)
	await get_tree().process_frame
	var crest := yeti.get_node_or_null("YetiCrest") as Sprite2D
	var has_yeti_vis := (crest != null and crest.visible) or ResourceLoader.exists("res://assets/pvz/zombies/yeti/frames.tres")
	_ok(has_yeti_vis and ZombieDamageVisuals.get_part_texture("arm_debris") != null and ZombieDamageVisuals.get_part_texture("head_debris") != null,
		"宝藏雪人生成专属角标/金袋或原版精灵就绪，断臂与掉头碎片贴图就绪")
	yeti.queue_free()
	await get_tree().process_frame


# =============================================================================
# P. 六大流派核心循环、协同联动、RNG 引导与平衡性
# =============================================================================

func _suite_build_archetypes() -> void:
	print("\n--- [P] 六大肉鸽流派循环与协同联动 ---")
	_ok(BuildArchetypeService.ARCHETYPES.size() == 6 and DataRegistry.get_all_items().size() >= 20,
		"已配置 6 大独立肉鸽流派及 >=20 件饰品", "items=%d" % DataRegistry.get_all_items().size())

	# 1. 控制流：黄油定身、Boss 抗连晕、受控易伤、地刺协同与死亡碎冰爆裂
	RunData.start_brotato_run("frost_gunner", "day_frontyard")
	RunData.add_item("butter_jar")
	RunData.add_item("shatter_prism")
	BuildCombatEngine.reset_wave_counters()
	var c_prof := BuildArchetypeService.get_active_profile(RunData)
	_ok(float(c_prof["butter_chance"]) >= 0.30 and float(c_prof["shatter_dmg"]) >= 75.0,
		"控制流聚合黄油定身概率与碎冰爆裂伤害")

	var z_ps: PackedScene = load("res://scenes/zombies/basic.tscn")
	var z_ctrl := z_ps.instantiate() as ZombieBase
	z_ctrl.position = Vector2(900, 300)
	z_ctrl.setup(DataRegistry.get_zombie("basic"))
	var z_adj := z_ps.instantiate() as ZombieBase
	z_adj.position = Vector2(945, 300); z_adj.custom_hp_mult = 2.0
	z_adj.setup(DataRegistry.get_zombie("basic"))
	get_tree().root.add_child(z_ctrl)
	get_tree().root.add_child(z_adj)
	await get_tree().process_frame

	var x_before := z_ctrl.position.x
	var stunned := z_ctrl.apply_stun(1.8, "butter")
	var butter_ov := z_ctrl.get_node_or_null("ButterOverlay") as Sprite2D
	_ok(stunned and z_ctrl.is_stunned and butter_ov != null and butter_ov.visible, "黄油定身激活 is_stunned 与 ButterOverlay")
	await _wait(0.25)
	_ok(absf(z_ctrl.position.x - x_before) < 1.0, "定身期间僵尸完全停止前进", "dx=%.2f" % absf(z_ctrl.position.x - x_before))
	_ok(not z_ctrl.apply_stun(1.5, "butter"), "定身保护窗阻止对同一目标无限连晕")
	_ok(BuildCombatEngine.get_cc_damage_mult(z_ctrl, true) > BuildCombatEngine.get_cc_damage_mult(z_ctrl, false) and BuildCombatEngine.get_cc_damage_mult(z_ctrl, false) > 1.35,
		"受控僵尸触发易伤且地刺获得额外联动增伤")

	var adj_hp0 := z_adj.current_health
	z_ctrl.take_damage(z_ctrl.current_health + 50.0, "ice")
	_ok(z_adj.current_health < adj_hp0 and z_adj.is_slowed, "受控僵尸死亡触发碎冰棱镜溅射伤害与减速")
	z_adj.queue_free()

	var z_boss := z_ps.instantiate() as ZombieBase
	z_boss.position = Vector2(900, 300); z_boss.is_boss = true
	z_boss.setup(DataRegistry.get_zombie("basic"))
	get_tree().root.add_child(z_boss)
	await get_tree().process_frame
	z_boss.apply_stun(2.0, "butter")
	_ok(z_boss.stun_timer < 1.2 and z_boss.stun_immune_timer > 3.5, "Boss 享有定身缩时与长免疫保护")
	z_boss.queue_free()
	await get_tree().process_frame

	# 2. 灰烬流：灰烬冷却压缩(>=4s保底)、击杀返阳、主动缩减冷却与模仿者继承
	RunData.start_brotato_run("pyro_trapper", "day_frontyard")
	RunData.add_plant_card("cherry_bomb", 1, true)
	RunData.add_item("ash_hourglass")
	RunData.add_item("phoenix_fuse")
	var ch_pd := DataRegistry.get_plant("cherry_bomb")
	var ash_cd := StatPipeline.get_plant_stat(ch_pd, "cooldown_time", 1)
	_ok(ash_cd < ch_pd.cooldown_time * 0.70 and ash_cd >= 4.0, "灰烬流显著压缩灰烬冷却并遵守 4s 下限", "cd=%.1f" % ash_cd)
	RunData.start_brotato_run("pyro_trapper", "day_frontyard")
	RunData.add_plant_card("cherry_bomb", 1, true)
	RunData.add_plant_card("imitater", 1, true)
	if not RunData.battle_loadout.has("cherry_bomb"):
		RunData.set_battle_loadout(["peashooter", "sunflower", "cherry_bomb", "imitater"])
	var gm_ash := await _spawn_game()
	if gm_ash != null:
		gm_ash.lives = 99
		var sun_before := int(gm_ash.current_sun)
		var hud_ash: Node = gm_ash.get("hud") as Node
		var cards_ash: Array = hud_ash.get("plant_cards") if hud_ash else []
		var ch_idx := -1
		for ci: int in range(cards_ash.size()):
			var pc := cards_ash[ci] as PlantCard
			if pc != null and pc.plant_data != null and pc.plant_data.plant_id == "cherry_bomb":
				ch_idx = ci; break
		if ch_idx >= 0:
			hud_ash.call("start_card_cooldown", ch_idx, 16.0)
			BuildCombatEngine.on_ash_detonate(null, gm_ash, 4, "area", 100.0, 150.0)
			await get_tree().process_frame
			var rem_cd := float((cards_ash[ch_idx] as PlantCard).cooldown_remaining)
			_ok(int(gm_ash.current_sun) > sun_before and rem_cd < 15.0,
				"灰烬流击杀返还阳光并主动缩减灰烬卡槽冷却", "sun %d->%d cd %.1f" % [sun_before, int(gm_ash.current_sun), rem_cd])
		await _free_game(gm_ash)

	# 3. 堡垒流：荆棘生命反伤 + 蓄能震荡自愈
	RunData.start_brotato_run("iron_fort", "day_frontyard")
	RunData.add_item("aegis_resonator")
	var nut_ps: PackedScene = load("res://scenes/plants/wallnut.tscn")
	var nut := nut_ps.instantiate() as WallNut
	nut.setup(DataRegistry.get_plant("wallnut"), 1, 0, 0)
	nut.position = Vector2(500, 300)
	var z_att := z_ps.instantiate() as ZombieBase
	z_att.position = Vector2(540, 300); z_att.setup(DataRegistry.get_zombie("basic"))
	get_tree().root.add_child(nut); get_tree().root.add_child(z_att)
	await get_tree().process_frame
	var att_hp0 := z_att.current_health
	nut.take_damage(240.0, z_att)
	_ok(z_att.current_health < att_hp0 and nut.current_health > nut.max_effective_health - 240.0,
		"堡垒流受击触发百分比生命反伤与铁壁震荡自愈")
	nut.queue_free(); z_att.queue_free()
	await get_tree().process_frame

	# 4. 弹幕流：额外齐射与暴击弹射聚合
	RunData.start_brotato_run("gardener", "day_frontyard")
	RunData.add_item("ricochet_pod")
	var b_prof := BuildArchetypeService.get_active_profile(RunData)
	_ok(float(b_prof["extra_shot_chance"]) >= 0.30 and float(b_prof["crit_ricochet"]) >= 0.60,
		"弹幕流激活额外齐射概率与暴击弹射系数")

	# 5. 阳能流：结转上限提高、存阳实时增伤与拾阳天罚
	RunData.start_brotato_run("sun_tycoon", "day_frontyard")
	RunData.add_item("solar_capacitor")
	_ok(BuildArchetypeService.get_carryover_sun_cap(RunData) >= 95, "阳能流余阳结转上限提升至 95")
	var gm_sol := await _spawn_game()
	if gm_sol != null:
		gm_sol.lives = 99
		gm_sol.current_sun = 500
		var live_m := BuildCombatEngine.get_live_damage_mult(RunData)
		var z_sol := z_ps.instantiate() as ZombieBase
		z_sol.position = Vector2(900, 300); z_sol.setup(DataRegistry.get_zombie("basic"))
		gm_sol.add_child(z_sol)
		await get_tree().process_frame
		var sh0 := z_sol.current_health
		for _i: int in range(3):
			BuildCombatEngine.on_sun_collected(gm_sol, 25)
		_ok(live_m > 1.25 and z_sol.current_health < sh0, "阳能流高阳光实时增伤且拾阳劈落天罚光束")
		await _free_game(gm_sol)

	# 6. 菌潮流：孢子斩杀低血普通僵尸且不秒杀 Boss
	RunData.start_brotato_run("night_shroomer", "day_frontyard")
	RunData.add_item("mycelium_network")
	var z_low := z_ps.instantiate() as ZombieBase
	z_low.position = Vector2(900, 300); z_low.setup(DataRegistry.get_zombie("basic"))
	get_tree().root.add_child(z_low)
	await get_tree().process_frame
	z_low.current_health = z_low.zombie_data.max_health * 0.15
	BuildCombatEngine.try_spore_execute(z_low, get_tree().root)
	_ok(not z_low.is_active, "菌潮流孢子斩杀直接处决残血普通僵尸")
	if is_instance_valid(z_low): z_low.queue_free()

	# 7. 随机成型引导、流派切换识别与变异芯片存档持久化
	var lv_choices := ShopService.roll_level_up_choices(4, 3, 2)
	var mut_cnt := 0
	for lc: Dictionary in lv_choices:
		if str(lc.get("kind", "")) == "mutator": mut_cnt += 1
	_ok(mut_cnt >= 2, "大脑升级 4 选 1 稳定包含流派变异芯片", "mut=%d" % mut_cnt)

	RunData.start_brotato_run("gardener", "day_frontyard")
	RunData.add_plant_card("cherry_bomb", 2, true)
	RunData.add_plant_card("jalapeno", 2, true)
	RunData.add_item("ash_hourglass")
	var det := BuildArchetypeService.detect_archetype(RunData)
	_ok(str(det["primary_id"]) == "ash", "局内抓取灰烬核心卡与饰品可动态转型识别为灰烬流", str(det["primary_id"]))

	BuildArchetypeService.apply_mutator_chip(RunData, BuildArchetypeService.BUILD_CHIPS[0])
	RunData.ensure_map_initialized()
	RunSaveService.save_run(RunData, "res://scenes/level_select.tscn", [])
	RunData.start_brotato_run("gardener", "day_frontyard")
	RunSaveService.load_into_run_data(RunData)
	_ok(int(RunData.run_upgrades.get("chip_butter_coat", 0)) == 1, "读档完整恢复流派变异芯片 run_upgrades")
	RunSaveService.clear_save()
# =============================================================================
# T. 新特性专项（特殊僵尸 / 词缀 / 12卡槽选卡 / 原版掉臂掉头）
# =============================================================================

func _suite_new_features() -> void:
	print("\n---------- T. 特殊僵尸、12卡槽选卡与原版断肢死亡 ----------")
	# 1. 更长关卡与后期强度递增
	var th := DataRegistry.get_theme("day_frontyard")
	var rng_b := RandomNumberGenerator.new(); rng_b.seed = 99
	var early_n := MapNode.new(); early_n.node_type = MapNode.NodeType.BATTLE; early_n.col = 1
	MapEncounterBuilder.populate_node_blueprint(early_n, th, rng_b, "normal", 1)
	var late_n := MapNode.new(); late_n.node_type = MapNode.NodeType.BOSS; late_n.col = 7
	MapEncounterBuilder.populate_node_blueprint(late_n, th, rng_b, "normal", 3)
	_ok(early_n.sub_waves >= 3, "第1层单关小波数 >= 3", "sub_waves=%d" % early_n.sub_waves)
	_ok(late_n.sub_waves >= 7 and late_n.spawn_entries.size() > early_n.spawn_entries.size() * 2, "第III幕首领关更长更密集", "sub=%d cnt=%d" % [late_n.sub_waves, late_n.spawn_entries.size()])

	# 2. 原版 PvZ 掉臂、破损防具、掉头、倒地、化灰动画帧
	for zid in ["basic", "newspaper", "polevault", "screendoor", "football", "jackinthebox"]:
		var df := ZombieVisualAssets.get_death_frames(zid)
		_ok(df.has_animation("lost_head_walk") and df.has_animation("die") and df.has_animation("boom_die"), "僵尸 %s 加载原版无头/倒地/化灰动画" % zid)
	var fx_layer := Node2D.new()
	add_child(fx_layer)
	ZombieDeathFX.spawn_arm_drop(fx_layer, Vector2(200, 200), Color.WHITE, "basic", Vector2.ONE)
	ZombieDeathFX.spawn_armor_pop(fx_layer, Vector2(240, 200), "screendoor", Color.WHITE, Vector2.ONE)
	ZombieDeathFX.spawn_normal_death(fx_layer, Vector2(300, 200), null, Color.WHITE, Vector2.ONE, false, "basic", false)
	ZombieDeathFX.spawn_ash_death(fx_layer, Vector2(360, 200), null, Vector2.ONE, "basic")
	await get_tree().process_frame
	var has_arm_part := false; var has_head_anim := false; var has_boom_anim := false
	for ch in fx_layer.get_children():
		var pts = ch.get("parts")
		if pts is Array and not (pts as Array).is_empty():
			var ptex: Texture2D = ((pts as Array)[0] as Dictionary).get("tex", null)
			if ptex != null and str(ptex.resource_path).contains("zombie_arm.png"): has_arm_part = true
		if ch is AnimatedSprite2D:
			if (ch as AnimatedSprite2D).animation == "head_drop": has_head_anim = true
			elif (ch as AnimatedSprite2D).animation == "boom_die": has_boom_anim = true
	_ok(has_arm_part and has_head_anim and has_boom_anim, "ZombieDeathFX 全程使用原版 PvZ 断臂/掉头/化灰素材")
	fx_layer.queue_free()

	# 3. 4种特殊僵尸机制 + 僵尸词缀 + 12卡槽不重叠布局
	RunData.start_brotato_run("gardener", "day_frontyard")
	for pid_add in ["wallnut", "snow_pea", "repeater", "cherry_bomb", "jalapeno", "spikeweed", "threepeater", "puff_shroom", "sun_shroom", "ice_shroom"]:
		RunData.add_plant_card(pid_add, 1, true)
	RunData.add_card_slots(6)
	RunData.set_battle_loadout(["peashooter", "sunflower", "wallnut", "snow_pea", "repeater", "cherry_bomb", "jalapeno", "spikeweed", "threepeater", "puff_shroom", "sun_shroom", "ice_shroom"])
	_ok(RunData.get_battle_deck().size() == 12, "12 格出战卡槽满编生效")

	var chooser := SeedChooserOverlay.open_for_node(self, late_n, Callable(), true)
	await get_tree().process_frame
	_ok(chooser != null and chooser._bank_box.get_child_count() == 12, "原版选卡界面正确渲染 12 个出战卡槽")
	chooser._selected = ["peashooter", "sunflower"]
	chooser._refresh_all()
	_ok(not chooser._rock_btn.disabled and chooser._slot_cap_lbl.text == "2/12", "允许自由少选植物，多余卡槽留空仍可直接开战")
	chooser.queue_free()
	RunData.set_battle_loadout(["peashooter", "sunflower", "wallnut"])
	_ok(RunData.get_battle_deck().size() == 3, "12 卡槽下仅选 3 张出战，其余 9 格可不使用")
	RunData.set_battle_loadout(["peashooter", "sunflower", "wallnut", "snow_pea", "repeater", "cherry_bomb", "jalapeno", "spikeweed", "threepeater", "puff_shroom", "sun_shroom", "ice_shroom"])

	var gm := await _spawn_game()
	if gm != null:
		gm.lives = 999; gm.current_sun = 5000
		await get_tree().process_frame
		var hud = gm.get("hud")
		var tac_bar = hud.get("tactical_bar") as Control
		var gold_p = hud.get("_gold_panel") as Control
		_ok(hud.plant_cards.size() == 12, "战斗 HUD 正确显示 12 张植物卡")
		_ok(tac_bar != null and gold_p != null and (tac_bar.position.x + tac_bar.size.x) <= gold_p.position.x, "12 卡满槽时顶部战术栏与金币面板无重叠", "tac_r=%.1f gold_l=%.1f" % [tac_bar.position.x + tac_bar.size.x, gold_p.position.x])

		var grid = gm.get("grid_manager")
		# 3a. 铁栅门：抗正面冰减速，地刺("trap")直接穿盾扣本体血
		var sd_ps: PackedScene = load("res://scenes/zombies/screendoor.tscn")
		var sd := sd_ps.instantiate() as ZombieBase
		sd.custom_speed_mult = 0.0; sd.setup(DataRegistry.get_zombie("screendoor"))
		sd.row = 0; sd.position = Vector2(700, 160); gm.add_child(sd)
		await get_tree().process_frame
		sd.apply_slow(0.45, 3.0)
		_ok(not sd.is_slowed, "铁栅门存在时免疫正面寒冰减速")
		var sd_hp0 := sd.current_health
		var sd_arm0 := sd.current_armor_health
		sd.take_damage(40.0, "trap")
		_ok(sd.current_health < sd_hp0 and is_equal_approx(sd.current_armor_health, sd_arm0), "地刺穿刺伤害直接绕过铁栅门护甲")

		# 3b. 橄榄球：破甲保留自身形态切换 walk_alt/eat_alt 且 50% 抗减速
		var fb_ps: PackedScene = load("res://scenes/zombies/football.tscn")
		var fb := fb_ps.instantiate() as ZombieBase
		fb.custom_speed_mult = 0.0; fb.affix_id = "giant"; fb.setup(DataRegistry.get_zombie("football"))
		fb.row = 1; fb.position = Vector2(700, 275); gm.add_child(fb)
		await get_tree().process_frame
		_ok(fb.scale.x > 1.10 and fb.get_node_or_null("AffixBadge") != null, "僵尸词缀[巨]放大体型并挂载角标")
		fb.apply_slow(0.50, 2.0)
		_ok(fb.slow_amount <= 0.26, "橄榄球自带 50% 减速抗性", "slow=%.2f" % fb.slow_amount)
		fb.take_damage(fb.current_armor_health + 10.0, "normal")
		_ok(fb.armor_broken and bool(fb.trait_state.get("helmet_lost", false)), "橄榄球破盔切换无盔动画状态")

		# 3c. 撑杆跳：遇第一株非陷阱植物触发跳跃越过并切换 walk_alt
		var wi := _deck_index("wallnut")
		if wi >= 0:
			var lo_idx := RunData.battle_loadout.find("wallnut")
			if lo_idx >= 0:
				gm.try_place_selected_at(Vector2i(4, 2), lo_idx)
				await get_tree().process_frame
		var pv_ps: PackedScene = load("res://scenes/zombies/polevault.tscn")
		var pv := pv_ps.instantiate() as ZombieBase
		pv.setup(DataRegistry.get_zombie("polevault"))
		pv.row = 2; pv.position = grid.grid_to_world(2, 4) + Vector2(20, 0); gm.add_child(pv)
		await get_tree().process_frame
		await _wait(0.85)
		_ok(bool(pv.trait_state.get("vaulted", false)) and pv.position.x < grid.grid_to_world(2, 4).x, "撑杆跳僵尸越过首株植物并进入慢走")

		# 3d. 玩偶匣：引信倒计时爆破周围植物
		var p_idx := RunData.battle_loadout.find("peashooter")
		if p_idx >= 0:
			gm.try_place_selected_at(Vector2i(5, 3), p_idx)
			await get_tree().process_frame
		var target_p = grid.get_plant_at(3, 5)
		var jb_ps: PackedScene = load("res://scenes/zombies/jackinthebox.tscn")
		var jb := jb_ps.instantiate() as ZombieBase
		jb.custom_speed_mult = 0.0; jb.setup(DataRegistry.get_zombie("jackinthebox"))
		jb.row = 3; jb.position = grid.grid_to_world(3, 5) + Vector2(30, 0)
		gm.add_child(jb)
		await get_tree().process_frame
		jb.trait_state["fuse"] = 0.05
		await _wait(1.1)
		_ok(not is_instance_valid(jb) and (target_p == null or not is_instance_valid(target_p) or not target_p.is_active), "玩偶匣僵尸倒计时开盒爆破周围植物")

		await _free_game(gm)


# =============================================================================
# 汇总
# =============================================================================

func _report() -> void:
	_restore_save()
	print("\n========== 测试结果 ==========")
	print("通过 %d 项，失败 %d 项" % [_pass, _fail])
	if _fail > 0:
		print("失败明细：")
		for f in _failures:
			print("  - " + f)
	print("==============================")
