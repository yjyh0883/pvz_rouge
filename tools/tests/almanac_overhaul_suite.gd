extends RefCounted
class_name AlmanacOverhaulSuite

## 图鉴重构专项验收（ALM-01 ~ ALM-16，严格隔离解锁状态与显示设置，零污染真实存档）


static func run(r: Node) -> void:
	print("\n--- [AlmanacOverhaul] 图鉴大立绘/自适应书壳/双页签/趣味短评验收 ---")
	var snap := UnlockService.snapshot_state()
	UnlockService.test_isolate_disk = true
	var tree := r.get_tree()
	var dr := r.get_node("/root/DataRegistry")

	# ALM-01: 2000x909 (1584x720, safe_left=80) -> 5列4排完整20株
	PlatformProfile.set_mobile_preview(true)
	PlatformProfile.set_safe_margins_override(80.0, 0.0, 0.0, 0.0)
	DisplayAdaptService.save_and_apply({"font_preset": "large"}, tree, true)
	var b1 := AlmanacLayoutHelper.compute_book_rect(r, Vector2(1584.0, 720.0))
	var s1 := AlmanacLayoutHelper.compute_shell_rects(b1.size, 0.42, true)
	var scr1 := s1["scroll_rect"] as Rect2
	var g1 := AlmanacLayoutHelper.compute_grid_metrics(scr1.size.x, true, 130.0, 124.0, 8.0, 124.0)
	var rows4_h := float(g1["card_h"]) * 4.0 + 8.0 * 3.0
	_ok(r, b1.position.x >= 80.0 and b1.end.x <= 1584.0 and int(g1["cols"]) == 5 and rows4_h <= scr1.size.y + 0.5,
		"ALM-01: 2000x909移动端安全区扩宽且5列4排(20株)完整落入可视高度",
		"book=%s cols=%d r4=%.1f scr_h=%.1f" % [str(b1), int(g1["cols"]), rows4_h, scr1.size.y])

	# ALM-02: xlarge + 非对称左右挖孔仍严格不越安全区
	PlatformProfile.set_safe_margins_override(96.0, 12.0, 48.0, 10.0)
	DisplayAdaptService.save_and_apply({"font_preset": "xlarge"}, tree, true)
	var b2 := AlmanacLayoutHelper.compute_book_rect(r, Vector2(1584.0, 720.0))
	var s2 := AlmanacLayoutHelper.compute_shell_rects(b2.size, 0.42, true)
	var g2 := AlmanacLayoutHelper.compute_grid_metrics((s2["scroll_rect"] as Rect2).size.x, true, 130.0, 124.0, 8.0, 124.0)
	_ok(r, b2.position.x >= 96.0 and b2.end.x <= 1536.0 and b2.position.y >= 12.0 and b2.end.y <= 710.0 and float(g2["card_h"]) >= 145.0,
		"ALM-02: 超大字号与双侧非对称挖孔安全区自适应无越界",
		"book=%s ch=%.1f" % [str(b2), float(g2["card_h"])])

	# ALM-03: 1280x720桌面端五字植物名与属性下置双页签不重叠
	PlatformProfile.reset_override()
	PlatformProfile.set_mobile_preview(false)
	DisplayAdaptService.reset_to_defaults(tree, true)
	var pa := PlantAlmanacOverlay.new()
	tree.root.add_child(pa)
	await tree.process_frame
	var alm03_ok := true
	var stage_host := pa.find_child("StageWindowHost", true, false) as Control
	var tab_base := pa.find_child("DetailTabBase", true, false) as Control
	for pid5: String in ["cob_cannon", "twin_sunflower", "cabbage_pult", "umbrella_leaf", "grave_buster"]:
		pa.select_plant(pid5)
		var nr := pa._detail_name.get_global_rect()
		if stage_host != null and nr.intersects(stage_host.get_global_rect()):
			alm03_ok = false
		if tab_base != null and nr.intersects(tab_base.get_global_rect()):
			alm03_ok = false
	_ok(r, alm03_ok and pa._detail_name.size.x >= 260.0,
		"ALM-03: 1280x720桌面端五字长名与舞台窗及双页签零重叠", "nw=%.1f" % pa._detail_name.size.x)

	# ALM-04 & ALM-14: 全 51 株遍历 + 快速切换 100 次无空/无报错/无泄漏
	UnlockService.restore_state({
		"bypass": true, "backfilled": true,
		"unlocked": {"plant": {}, "item": {}, "relic": {}},
		"discovered": {"plant": {}, "item": {}, "relic": {}},
		"picks": {"plant": {}, "item": {}, "relic": {}},
		"zombie_kills": {}, "stats": {}, "unique_stats": {},
	}, false)
	pa._refresh_grid()
	var all_pids: Array = dr.call("get_all_plant_ids")
	var alm04_ok := all_pids.size() == 51
	for pid_v: Variant in all_pids:
		var pid := str(pid_v)
		pa.select_plant(pid)
		if pa._detail_name.text == "" or AlmanacFlavorCatalog.get_plant_flavor(pid) == "":
			alm04_ok = false
	for i: int in range(100):
		pa.select_plant(str(all_pids[i % all_pids.size()]))
	_ok(r, alm04_ok, "ALM-04/14: 全51株植物逐一切换与100次速切稳定无缺失")

	# ALM-05: 睡莲25 / 花盆25 / 水兵菇0 阳光角标明确显示
	var sun_ok := true
	for pair: Array in [["lily_pad", "25"], ["flower_pot", "25"], ["sea_shroom", "0"]]:
		var btn := pa._card_btns.get(str(pair[0]), null) as Button
		var sl := btn.find_child("SunCostLabel", true, false) as Label if btn != null else null
		if sl == null or sl.text != str(pair[1]):
			sun_ok = false
	_ok(r, sun_ok, "ALM-05: 睡莲(25)、花盆(25)、水兵菇(0)阳光角标准确")

	# ALM-06: 模仿者/巨坚果/玉米炮舞台等比缩放不越界
	var stage_ok := true
	var anim_n := pa.find_child("StageAnim", true, false) as AnimatedSprite2D
	for sp_id: String in ["imitater", "giant_wallnut", "cob_cannon"]:
		pa.select_plant(sp_id)
		if anim_n == null or not anim_n.visible or anim_n.scale.x <= 0.1 or anim_n.scale.x > 2.5:
			stage_ok = false
	_ok(r, stage_ok, "ALM-06: 模仿者/巨坚果/玉米炮动态舞台等比缩放正常")

	# ALM-07: 4 株有改造分支植物不重复显示普通 4 阶特性
	var br_ok := true
	for bid: String in ["peashooter", "sunflower", "wallnut", "snow_pea"]:
		pa.select_plant(bid)
		pa.set_detail_tab("growth")
		var txt := pa._detail_eco.text
		if not ("二选一改造" in txt) or ("【4阶特性" in txt):
			br_ok = false
	_ok(r, br_ok, "ALM-07: 4株分支植物仅展示4阶二选一改造A/B，零重复")

	# ALM-12: 机枪射手/双发射手/三线射手真实核心效能文案
	var p_gat := PlantAlmanacInfoHelper.format_core_perf(dr.call("get_plant", "gatling_pea") as PlantData)
	var p_rep := PlantAlmanacInfoHelper.format_core_perf(dr.call("get_plant", "repeater") as PlantData)
	var p_tri := PlantAlmanacInfoHelper.format_core_perf(dr.call("get_plant", "threepeater") as PlantData)
	_ok(r, ("×4" in p_gat) and ("×2" in p_rep) and ("3路" in p_tri),
		"ALM-12: 多发/多路植物按真实攻击方式展示核心效能",
		"gat=%s rep=%s tri=%s" % [p_gat, p_rep, p_tri])

	# ALM-10: 全解锁时锁筛选钮保持纯图标、计数0并禁用
	pa._refresh_filter_styles()
	var lf := pa._filter_btns.get("locked") as Button
	_ok(r, lf != null and lf.text == "" and lf.icon != null and lf.disabled,
		"ALM-10: 零锁定条目时锁筛选钮纯图标禁用防空列表")

	# ALM-13: 复杂植物升阶页签保留木质滚动条可达
	pa.select_plant("torchwood")
	pa.set_detail_tab("growth")
	await tree.process_frame
	var vbar := pa._detail_eco.get_v_scroll_bar()
	_ok(r, vbar != null and vbar.custom_minimum_size.x >= 10.0,
		"ALM-13: 复杂植物支持木质滚动条查看完整说明")

	# ALM-08 & ALM-09: 隔离锁定态验证（阳光角标不与待收录圆点重叠、锁定植物零泄露）
	UnlockService.restore_state({
		"bypass": false, "backfilled": true,
		"unlocked": {"plant": {}, "item": {}, "relic": {}},
		"discovered": {"plant": {}, "item": {}, "relic": {}},
		"picks": {"plant": {}, "item": {}, "relic": {}},
		"zombie_kills": {}, "stats": {}, "unique_stats": {},
	}, false)
	pa._refresh_filter_styles()
	pa._refresh_grid()
	pa.select_plant("winter_melon")
	await tree.process_frame
	var wm_lock := pa._detail_portrait.get_node_or_null("LockIcon") as TextureRect
	var wm_anim := pa.find_child("StageAnim", true, false) as AnimatedSprite2D
	var wm_no_leak := pa._detail_name.text == "???" and (wm_anim == null or not wm_anim.visible) \
		and (wm_lock != null and wm_lock.visible) and not ("冰瓜" in pa._detail_eco.text)
	var badge_ok := true
	var p_btn := pa._card_btns.get("peashooter", null) as Button
	if p_btn != null:
		var sb := p_btn.get_node_or_null("StateBadge") as Control
		var sc := p_btn.get_node_or_null("SunCostBadge") as Control
		if sb != null and sc != null:
			badge_ok = sb.position.x > p_btn.size.x * 0.5 and not Rect2(sb.position, sb.size).intersects(Rect2(sc.position, sc.size))
	_ok(r, wm_no_leak and badge_ok, "ALM-08/09: 待收录角标移至右上零碰撞阳光徽章且锁定植物零泄露",
		"noleak=%s badge=%s" % [str(wm_no_leak), str(badge_ok)])

	# ALM-11 / 15 / 16: 四页签切换无二次偏移、饰品3位数角标无截断、全部短评齐全
	var counts := AlmanacNavBar.get_tab_progress_counts(tree)
	var z_all := (dr.call("get_all_zombies") as Array)
	var flav_ok := true
	for pv: Variant in all_pids:
		if AlmanacFlavorCatalog.get_plant_flavor(str(pv)) == "": flav_ok = false
	for zv: Variant in z_all:
		if zv is ZombieData and AlmanacFlavorCatalog.get_zombie_flavor((zv as ZombieData).zombie_id) == "": flav_ok = false
	var tab_item := pa.find_child("TabBtn_item", true, false) as Button
	var alm15_ok := tab_item != null and tab_item.size.x >= 118.0 and ("/%d" % int((counts["item"] as Dictionary)["tot"])) in tab_item.text
	var no_global_pct := pa.find_child("AlmanacGlobalFoot", true, false) == null
	pa.queue_free()
	await tree.process_frame

	var x_list: Array[float] = []
	for ov: CanvasLayer in [PlantAlmanacOverlay.new(), ItemAlmanacOverlay.new(), ZombieAlmanacOverlay.new(), WeatherAlmanacOverlay.new()]:
		tree.root.add_child(ov)
		await tree.process_frame
		var bk := ov.get_node_or_null("AlmanacBook") as Control
		x_list.append(bk.position.x if bk != null else -1.0)
		ov.queue_free()
		await tree.process_frame
	var align_ok := x_list.size() == 4 and absf(x_list[0] - x_list[1]) < 1.0 and absf(x_list[1] - x_list[2]) < 1.0 and absf(x_list[2] - x_list[3]) < 1.0
	_ok(r, align_ok and alm15_ok and no_global_pct and flav_ok,
		"ALM-11/15/16: 四页签书框零偏移/无总百分比/饰品3位数不溢出/51植物+77僵尸短评全齐",
		"align=%s xs=%s i15=%s nog=%s flav=%s" % [str(align_ok), str(x_list), str(alm15_ok), str(no_global_pct), str(flav_ok)])

	UnlockService.test_isolate_disk = false
	UnlockService.restore_state(snap, false)
	DisplayAdaptService.reset_to_defaults(tree, true)
	PlatformProfile.reset_override()


static func _ok(r: Node, cond: bool, label: String, detail: String = "") -> void:
	if r.has_method("_ok"):
		r.call("_ok", cond, label, detail)
