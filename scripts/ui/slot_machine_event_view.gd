extends Control
class_name SlotMachineEventView



signal finished(summary: String)
signal gold_updated()

const OVERLAY_TEX: = "res://assets/ui/events/slot_machine_overlay.png"
const SPIN_COSTS: = [0, 25, 40]
const MAX_SPINS: = 3
const SCALE: = 2.05
const REEL_X: = [61.0, 120.0, 179.0]
const REEL_Y: = 19.0
const REEL_W: = 42.0
const REEL_H: = 44.0
const SYMBOLS: = [
	{"id": "sun", "name": "太阳", "weight": 24, "tex": "res://assets/effects/sun/frame_00.png"}, 
	{"id": "gold", "name": "金币袋", "weight": 26, "tex": "res://assets/ui/events/moneybag.png"}, 
	{"id": "plant", "name": "植物卡", "weight": 22, "tex": "res://assets/plants/peashooter/frame_00.png"}, 
	{"id": "present", "name": "宝物匣", "weight": 15, "tex": "res://assets/ui/map_nodes/node_treasure_present.png"}, 
	{"id": "zombie", "name": "僵尸头", "weight": 13, "tex": ""}, 
]
const PLANT_POOL: = ["repeater", "snow_pea", "threepeater", "spikeweed", "cherry_bomb", "fume_shroom", "tall_nut", "starfruit", "torchwood", "cattail", "magnet_shroom", "plantern"]

var spins_used: int = 0
var _spinning: bool = false
var _reel_icons: Array[TextureRect] = []
var _marquee_lbl: Label = null
var _log_lbl: Label = null
var _spin_btn: Button = null
var _leave_btn: Button = null
var _logs: Array[String] = []


func _ready() -> void :
	_build_ui()
	_refresh_buttons()


func _build_ui() -> void :
	var ox: = (740.0 - 285.0 * SCALE) * 0.5
	var oy: = 2.0
	for i in range(3):
		var slot_bg: = ColorRect.new()
		slot_bg.position = Vector2(ox + REEL_X[i] * SCALE, oy + REEL_Y * SCALE)
		slot_bg.size = Vector2(REEL_W * SCALE, REEL_H * SCALE)
		slot_bg.color = Color(0.95, 0.91, 0.8, 1.0)
		slot_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(slot_bg)

		var icon: = TextureRect.new()
		icon.position = Vector2(10.0, 12.0)
		icon.size = Vector2(slot_bg.size.x - 20.0, slot_bg.size.y - 24.0)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.texture = _get_symbol_texture(str(SYMBOLS[i]["id"]))
		slot_bg.add_child(icon)
		_reel_icons.append(icon)

	var frame: = TextureRect.new()
	frame.position = Vector2(ox, oy)
	frame.size = Vector2(285.0 * SCALE, 108.0 * SCALE)
	frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame.stretch_mode = TextureRect.STRETCH_SCALE
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.texture = VisualAssets.get_texture(OVERLAY_TEX)
	add_child(frame)

	_marquee_lbl = _make_lbl("首摇免费", 15, Color(1.0, 0.94, 0.42))
	FontStyles.apply_title(_marquee_lbl)
	_marquee_lbl.position = Vector2(ox + 16.0 * SCALE, oy + 76.0 * SCALE)
	_marquee_lbl.size = Vector2(252.0 * SCALE, 23.0 * SCALE)
	add_child(_marquee_lbl)

	var rules: = _make_lbl("三连：+60初阳 | +120G | 幼苗(2阶/1幕前1阶+35G) | 饰品 | 脑+160/金+50(-8%血)", 13, FontStyles.INK_PARCHMENT_MUTED, true)
	FontStyles.apply_clean_ink(rules, FontStyles.INK_PARCHMENT_MUTED, 13, false)
	rules.position = Vector2(16, 224)
	rules.size = Vector2(708, 42)
	add_child(rules)

	var row: = HBoxContainer.new()
	row.position = Vector2(90, 272)
	row.size = Vector2(560, 48)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	add_child(row)

	_spin_btn = Button.new()
	_spin_btn.custom_minimum_size = Vector2(280, 46)
	_spin_btn.add_theme_font_size_override("font_size", FontStyles.sz(17, 18, 20))
	VisualAssets.apply_cta_button_style(_spin_btn)
	_spin_btn.pressed.connect( func() -> void : spin_once(false))
	row.add_child(_spin_btn)

	_leave_btn = Button.new()
	_leave_btn.custom_minimum_size = Vector2(210, 46)
	_leave_btn.text = "离开"
	_leave_btn.add_theme_font_size_override("font_size", FontStyles.sz(16, 18, 20))
	VisualAssets.apply_stone_button_style(_leave_btn)
	_leave_btn.pressed.connect(finish_now)
	row.add_child(_leave_btn)

	_log_lbl = _make_lbl("尚未摇奖。", 14, Color(0.08, 0.32, 0.08), true)
	FontStyles.apply_clean_ink(_log_lbl, Color(0.08, 0.32, 0.08), 14, false)
	FontStyles.reading_scroll(self, _log_lbl, Vector2(20, 326), Vector2(700, 74))


func spin_once(instant: bool = false, forced_reels: Array = []) -> Dictionary:
	if _spinning or spins_used >= MAX_SPINS:
		return {"ok": false}
	var cost: int = SPIN_COSTS[spins_used]
	if cost > 0 and not RunData.spend_gold(cost):
		Sfx.play("ui_error", 0.03)
		return {"ok": false, "reason": "gold"}
	gold_updated.emit()
	spins_used += 1
	var reels: Array[String] = _roll_reels()
	if forced_reels.size() == 3:
		reels = [str(forced_reels[0]), str(forced_reels[1]), str(forced_reels[2])]
	if instant or not is_inside_tree():
		_apply_reel_textures(reels)
		return _settle_reels(reels)
	_spinning = true
	_refresh_buttons()
	_run_spin_anim(reels)
	return {"ok": true, "pending": true}


func _run_spin_anim(final_reels: Array[String]) -> void :
	Sfx.play("slot_spin", 0.04, -2.0)
	for step in range(9):
		if not is_inside_tree():
			return
		for i in range(3):
			if step < 4 + i * 2:
				var sid: = str(SYMBOLS[randi() % SYMBOLS.size()]["id"])
				_reel_icons[i].texture = _get_symbol_texture(sid)
			else:
				_reel_icons[i].texture = _get_symbol_texture(final_reels[i])
		if step % 2 == 0:
			Sfx.play("slot_tick", 0.1, -5.0)
		await get_tree().create_timer(0.08, true).timeout
	_spinning = false
	_apply_reel_textures(final_reels)
	_settle_reels(final_reels)


func _apply_reel_textures(reels: Array[String]) -> void :
	for i in range(mini(3, _reel_icons.size())):
		_reel_icons[i].texture = _get_symbol_texture(reels[i])


func _roll_reels() -> Array[String]:
	if randf() < 0.24:
		var jp: = _pick_weighted_symbol()
		return [jp, jp, jp]
	return [_pick_weighted_symbol(), _pick_weighted_symbol(), _pick_weighted_symbol()]


func _pick_weighted_symbol() -> String:
	var total: = 0
	for s in SYMBOLS:
		total += int(s["weight"])
	var r: = randi() % maxi(1, total)
	for s in SYMBOLS:
		r -= int(s["weight"])
		if r < 0:
			return str(s["id"])
	return "gold"


func _settle_reels(reels: Array[String]) -> Dictionary:
	var counts: Dictionary = {}
	for sid in reels:
		counts[sid] = int(counts.get(sid, 0)) + 1
	var best_id: = ""
	var best_n: = 0
	for k in counts:
		if int(counts[k]) > best_n:
			best_n = int(counts[k]);best_id = str(k)

	var line: = ""
	if best_n == 3:
		match best_id:
			"sun":
				RunData.starting_sun_bonus += 60
				line = "三连太阳！开局阳光永久 +60"
			"gold":
				RunData.add_gold(120)
				line = "三连金币！+120G"
			"plant":
				var pid: = MapEventService.pick_allowed_plant_id(RunData, PLANT_POOL, RunRngService.next_for_run(RunData, "slot_machine_plant"))
				var s_tier: = ProgressionGateService.get_slot_plant_tier(RunData, 3)
				if s_tier < 2:
					RunData.add_gold(35)
					line = "三连幼苗！%s +35G" % MapEventService.grant_plant_card(RunData, pid, 1)
				else:
					line = "三连幼苗！%s" % MapEventService.grant_plant_card(RunData, pid, 2)
			"present":
				line = "三连礼盒！%s" % MapEventService.grant_random_relic(RunData, RunRngService.next_for_run(RunData, "slot_machine_relic"))
			"zombie":
				RunData.add_brain_cells(160)
				RunData.add_gold(50)
				RunData.apply_stat_deltas({"plant_hp_pct": -0.08})
				line = "三连僵尸赌约！+160 脑细胞 +50G（植物生命 -8%）"
		Sfx.play("slot_jackpot", 0.03, -1.0)
	elif best_n == 2:
		match best_id:
			"sun": RunData.starting_sun_bonus += 25;line = "二连太阳：开局阳光 +25"
			"gold": RunData.add_gold(45);line = "二连金币：获得 +45G"
			"plant": line = "二连幼苗：%s" % MapEventService.grant_plant_card(RunData, MapEventService.pick_allowed_plant_id(RunData, PLANT_POOL, RunRngService.next_for_run(RunData, "slot_machine_plant")), 1)
			"present": RunData.add_brain_cells(65);RunData.add_gold(20);line = "二连礼盒：+65 脑细胞 + 20G"
			"zombie": RunData.add_brain_cells(80);line = "二连僵尸研究：+80 脑细胞"
		Sfx.play("slot_win", 0.04, -2.0)
	else:
		RunData.add_brain_cells(25)
		line = "安慰奖：获得 +25 脑细胞"
		Sfx.play("ui_click", 0.04)

	RunTelemetryService.record(RunData, "interactive_step", {"event_id": "dave_slot_machine", "step": spins_used, "cost": SPIN_COSTS[maxi(0, spins_used - 1)], "reels": reels, "summary": line})
	_logs.append("第%d次：%s" % [spins_used, line])
	if _marquee_lbl: _marquee_lbl.text = line
	if _log_lbl: _log_lbl.text = "\n".join(_logs)
	gold_updated.emit()
	_refresh_buttons()
	return {"reels": reels, "summary": line, "match_count": best_n}


func _refresh_buttons() -> void :
	if _spin_btn == null:
		return
	if spins_used >= MAX_SPINS:
		_spin_btn.text = "次数已尽"
		_spin_btn.disabled = true
	else:
		var cost: int = SPIN_COSTS[spins_used]
		_spin_btn.text = "拉动 免费" if cost == 0 else ("拉动 %dG" % cost)
		_spin_btn.disabled = _spinning or (cost > 0 and not RunData.can_afford_gold(cost))
	if _leave_btn:
		_leave_btn.disabled = _spinning
		_leave_btn.text = "继续" if spins_used >= MAX_SPINS else "离开"


func finish_now() -> void :
	if _spinning:
		return
	var summary: = "疯狂戴夫摇奖机结算：\n" + ("\n".join(_logs) if not _logs.is_empty() else "未摇奖，直接离开了。")
	finished.emit(summary)


func _get_symbol_texture(sid: String) -> Texture2D:
	if sid == "zombie":
		return VisualAssets.get_zombie_portrait("basic")
	for s in SYMBOLS:
		if str(s["id"]) == sid and str(s["tex"]) != "":
			return VisualAssets.get_texture(str(s["tex"]))
	return VisualAssets.get_texture("res://assets/ui/events/moneybag.png")


func _make_lbl(txt: String, sz: int, col: Color, wrap: bool = false) -> Label:
	var l: = Label.new();l.text = txt;l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER;l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", FontStyles.sz(sz, maxi(18, sz + 2), maxi(20, sz + 4)));l.add_theme_color_override("font_color", col)
	l.add_theme_constant_override("outline_size", 2)
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
