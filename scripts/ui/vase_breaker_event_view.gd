extends Control
class_name VaseBreakerEventView



signal finished(summary: String)
signal gold_updated()

const MAX_SMASHES: = 3
const TEX_VASE_MYSTERY: = "res://assets/ui/events/vase_mystery.png"
const TEX_VASE_MYSTERY_OPEN: = "res://assets/ui/events/vase_mystery_open.png"
const TEX_VASE_PLANT: = "res://assets/ui/events/vase_plant.png"
const TEX_VASE_PLANT_OPEN: = "res://assets/ui/events/vase_plant_open.png"
const TEX_VASE_ZOMBIE: = "res://assets/ui/events/vase_zombie.png"
const TEX_MONEYBAG: = "res://assets/ui/events/moneybag.png"
const TEX_PRESENT: = "res://assets/ui/map_nodes/node_treasure_present.png"
const PLANT_POOL: = ["peashooter", "sunflower", "wallnut", "snow_pea", "repeater", "spikeweed", "cherry_bomb", "fume_shroom", "tall_nut", "starfruit", "chomper", "torchwood", "potato_mine", "lily_pad", "cattail", "plantern", "umbrella_leaf", "magnet_shroom", "blover"]

var smashes_used: int = 0
var _locked_by_ambush: bool = false
var _vases: Array[Dictionary] = []
var _vase_widgets: Array[Dictionary] = []
var _logs: Array[String] = []
var _status_lbl: Label = null
var _grid: GridContainer = null
var _done_btn: Button = null


func _ready() -> void :
	_build_ui()
	setup_vases()


func _build_ui() -> void :
	_status_lbl = _make_lbl("", 16, Color(0.24, 0.11, 0.03))
	FontStyles.apply_clean_ink(_status_lbl, Color(0.24, 0.11, 0.03), 16, true)
	_status_lbl.position = Vector2(20, 2);_status_lbl.size = Vector2(700, 34)
	add_child(_status_lbl)

	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.position = Vector2(68, 42)
	_grid.size = Vector2(604, 286)
	_grid.add_theme_constant_override("h_separation", 24)
	_grid.add_theme_constant_override("v_separation", 14)
	add_child(_grid)

	_done_btn = Button.new()
	_done_btn.position = Vector2(235, 344);_done_btn.size = Vector2(270, 46)
	_done_btn.add_theme_font_size_override("font_size", FontStyles.sz(17, 18, 20))
	VisualAssets.apply_cta_button_style(_done_btn)
	_done_btn.pressed.connect(finish_now)
	add_child(_done_btn)


func setup_vases(custom_vases: Array = []) -> void :
	smashes_used = 0
	_locked_by_ambush = false
	_logs.clear()
	_vases.clear()
	if custom_vases.size() == 6:
		for cv in custom_vases:
			_vases.append((cv as Dictionary).duplicate())
	else:
		var hidden: = ["gold", "cells", "gift", "ambush"]
		hidden.shuffle()
		_vases.append({"kind": "plant", "payload": "plant", "label": "植物绿罐", "smashed": false})
		_vases.append({"kind": "relic", "payload": "relic", "label": "金边秘罐", "smashed": false})
		for p in hidden:
			_vases.append({"kind": "mystery", "payload": p, "label": "神秘陶罐", "smashed": false})
		_vases.shuffle()
	_render_vases()


func _render_vases() -> void :
	_vase_widgets.clear()
	if _grid != null:
		for c in _grid.get_children():
			c.queue_free()
	for i in range(_vases.size()):
		var v: Dictionary = _vases[i]
		var kind: = str(v["kind"])
		var btn: = Button.new()
		btn.custom_minimum_size = Vector2(184, 134)
		btn.flat = false
		var bd: = Color(1.0, 0.84, 0.25) if kind == "relic" else (Color(0.45, 0.92, 0.45) if kind == "plant" else Color(0.62, 0.45, 0.24))
		var bg: = Color(0.24, 0.19, 0.08, 0.96) if kind == "relic" else Color(0.16, 0.12, 0.07, 0.95)
		btn.add_theme_stylebox_override("normal", VisualAssets.make_wood_panel_style(bg, bd))
		btn.add_theme_stylebox_override("hover", VisualAssets.make_wood_panel_style(bg.lightened(0.08), Color(1.0, 0.92, 0.38)))
		VisualAssets.add_hover_pop(btn, 1.03)

		var vase_img: = TextureRect.new()
		vase_img.position = Vector2(54, 8);vase_img.size = Vector2(76, 92)
		vase_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;vase_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		vase_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vase_img.texture = VisualAssets.get_texture(TEX_VASE_PLANT if kind == "plant" else TEX_VASE_MYSTERY)
		btn.add_child(vase_img)

		var loot_img: = TextureRect.new()
		loot_img.position = Vector2(68, 28);loot_img.size = Vector2(48, 48)
		loot_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE;loot_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		loot_img.mouse_filter = Control.MOUSE_FILTER_IGNORE;loot_img.visible = false
		btn.add_child(loot_img)

		var tag_l: = _make_lbl(str(v["label"]), 13, Color(0.98, 0.94, 0.8))
		FontStyles.apply_flavor(tag_l)
		tag_l.position = Vector2(6, 98);tag_l.size = Vector2(172, 30)
		tag_l.clip_text = true;tag_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		btn.add_child(tag_l)
		btn.pressed.connect(smash_vase.bind(i))
		if _grid != null:
			_grid.add_child(btn)
		_vase_widgets.append({"btn": btn, "vase": vase_img, "loot": loot_img, "tag": tag_l})
	_refresh_controls()


func smash_vase(idx: int) -> Dictionary:
	if _locked_by_ambush or smashes_used >= MAX_SMASHES or idx < 0 or idx >= _vases.size():
		return {"ok": false}
	var v: Dictionary = _vases[idx]
	if bool(v.get("smashed", false)):
		return {"ok": false}
	v["smashed"] = true
	smashes_used += 1

	var kind: = str(v["kind"])
	var payload: = str(v["payload"])
	var line: = ""
	var short_tag: = ""
	var loot_tex: Texture2D = null

	match payload:
		"plant":
			var pid: = MapEventService.pick_allowed_plant_id(RunData, PLANT_POOL, RunRngService.next_for_run(RunData, "vase_breaker_plant"))
			line = MapEventService.grant_plant_card(RunData, pid, 1) + "（+25 脑细胞）"
			RunData.add_brain_cells(25)
			short_tag = "获得植物"
			loot_tex = VisualAssets.get_plant_portrait(pid)
		"relic":
			line = MapEventService.grant_random_relic(RunData, RunRngService.next_for_run(RunData, "vase_breaker_relic"))
			short_tag = "稀有饰品"
			loot_tex = VisualAssets.get_texture(TEX_PRESENT)
		"gold":
			RunData.add_gold(55)
			line = "金币 +55G"
			short_tag = "+55G"
			loot_tex = VisualAssets.get_texture(TEX_MONEYBAG)
		"cells":
			RunData.add_brain_cells(115)
			line = "脑细胞 +115"
			short_tag = "+115 脑细胞"
			loot_tex = VisualAssets.get_texture("res://assets/ui/icon_brain.png")
		"gift":
			RunData.add_gold(35);RunData.starting_sun_bonus += 25
			line = "+35G · 开局阳光 +25"
			short_tag = "+35G 阳+25"
			loot_tex = VisualAssets.get_texture("res://assets/effects/sun/frame_00.png")
		"ambush":
			_locked_by_ambush = true
			if RunData.run_lives > 1:
				RunData.run_lives -= 1
				line = "遇袭 · 生命 -1（%d/5）" % RunData.run_lives
				short_tag = "-1生命"
			else:
				RunData.spend_gold(mini(RunData.gold, 25))
				line = "遇袭 · 损失部分金币"
				short_tag = "突袭失金"
			loot_tex = VisualAssets.get_zombie_portrait("basic")

	RunTelemetryService.record(RunData, "interactive_step", {"event_id": "vase_breaker", "index": idx, "kind": kind, "payload": payload, "summary": line})
	_logs.append("罐 #%d：%s" % [idx + 1, line])
	Sfx.play("vase_break", 0.06, -1.0)
	if payload == "ambush":
		Sfx.play("zombie_groan", 0.06, -2.0)
	if idx < _vase_widgets.size():
		var w: Dictionary = _vase_widgets[idx]
		var v_img: = w["vase"] as TextureRect
		var l_img: = w["loot"] as TextureRect
		var t_lbl: = w["tag"] as Label
		v_img.texture = VisualAssets.get_texture(TEX_VASE_PLANT_OPEN if kind == "plant" else TEX_VASE_MYSTERY_OPEN)
		l_img.texture = loot_tex
		l_img.visible = loot_tex != null
		t_lbl.text = short_tag
		t_lbl.add_theme_color_override("font_color", Color(1.0, 0.45, 0.42) if payload == "ambush" else Color(0.68, 1.0, 0.62))
		var b: = w["btn"] as Button
		if is_inside_tree():
			var tw: = b.create_tween()
			tw.tween_property(b, "scale", Vector2(1.06, 0.94), 0.08)
			tw.tween_property(b, "scale", Vector2.ONE, 0.1)

	gold_updated.emit()
	_refresh_controls()
	return {"ok": true, "payload": payload, "summary": line, "locked": _locked_by_ambush}


func _refresh_controls() -> void :
	var rem: = MAX_SMASHES - smashes_used
	for i in range(mini(_vases.size(), _vase_widgets.size())):
		var b: = _vase_widgets[i]["btn"] as Button
		b.disabled = bool(_vases[i]["smashed"]) or _locked_by_ambush or rem <= 0
	if _status_lbl != null:
		if _locked_by_ambush:
			_status_lbl.text = "僵尸破罐封锁现场！请领取当前收获离开。"
			_status_lbl.add_theme_color_override("font_color", Color(0.62, 0.10, 0.08))
		else:
			_status_lbl.text = "剩余次数 %d/%d" % [rem, MAX_SMASHES]
			_status_lbl.add_theme_color_override("font_color", Color(0.24, 0.11, 0.03))
	if _done_btn != null:
		_done_btn.text = "离开"


func finish_now() -> void :
	var summary: = "神秘砸罐子结算：\n" + ("\n".join(_logs) if not _logs.is_empty() else "谨慎收手，未敲碎任何陶罐。")
	finished.emit(summary)


func _make_lbl(txt: String, sz: int, col: Color, wrap: bool = false) -> Label:
	var l: = Label.new();l.text = txt;l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER;l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", FontStyles.sz(sz, maxi(18, sz + 3), maxi(20, sz + 5)));l.add_theme_color_override("font_color", col)
	l.add_theme_constant_override("outline_size", 2)
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
