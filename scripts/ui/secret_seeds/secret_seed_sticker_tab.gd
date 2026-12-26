extends RefCounted
class_name SecretSeedStickerTab

## 成就面板第 4 页签：6+1 彩蛋种子纪念贴纸册（独立进度展示，含 DAVECHAOS 解锁进度）


static func render(body: Control) -> void:
	if body == null:
		return
	var core_cl := SecretSeedMetaService.get_core_clear_count()
	var chaos_ok := SecretSeedMetaService.is_dave_chaos_unlocked()

	var hdr := Panel.new()
	hdr.position = Vector2(0, 0)
	hdr.size = Vector2(1036, 52)
	hdr.add_theme_stylebox_override("panel", AlmanacBookHelper.make_tile_style(Color(0.24, 0.16, 0.09, 0.96), Color(0.84, 0.66, 0.24), 2, 8))
	body.add_child(hdr)

	var hl := Label.new()
	hl.position = Vector2(18, 12)
	hl.size = Vector2(1000, 28)
	hl.add_theme_font_size_override("font_size", 16)
	hl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.56))
	hl.text = "彩蛋贴纸进度：%d / 6  |  终极彩蛋【戴夫忘吃药了】：%s" % [core_cl, "已解锁！口令 DAVECHAOS" if chaos_ok else "集齐 6 枚贴纸后解锁"]
	hdr.add_child(hl)

	var grid := GridContainer.new()
	grid.position = Vector2(0, 64)
	grid.size = Vector2(1036, 442)
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 10)
	body.add_child(grid)

	for sid: String in SecretSeedCatalog.ALL_IDS:
		var def := SecretSeedCatalog.get_def(sid)
		var disc := SecretSeedMetaService.is_discovered(sid)
		var cleared := SecretSeedMetaService.is_cleared(sid)
		var best := SecretSeedMetaService.get_best_record(sid)
		var col := SecretSeedCatalog.get_color(sid)

		var card := Panel.new()
		card.custom_minimum_size = Vector2(510, 102)
		var bg := Color(0.95, 0.89, 0.72) if (disc or cleared) else Color(0.22, 0.16, 0.12, 0.94)
		var bd := col if cleared else (col.darkened(0.30) if disc else Color(0.45, 0.36, 0.28))
		card.add_theme_stylebox_override("panel", AlmanacBookHelper.make_tile_style(bg, bd, 3 if cleared else 2, 10))
		grid.add_child(card)

		var stamp := Panel.new()
		stamp.position = Vector2(12, 16)
		stamp.size = Vector2(70, 70)
		stamp.add_theme_stylebox_override("panel", AlmanacBookHelper.make_tile_style(col if cleared else Color(0.36, 0.30, 0.24), Color(0.18, 0.11, 0.06), 2, 35))
		card.add_child(stamp)

		var st_lbl := Label.new()
		st_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		st_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		st_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		st_lbl.add_theme_font_size_override("font_size", 20)
		st_lbl.add_theme_color_override("font_color", Color(0.18, 0.10, 0.04) if cleared else Color(0.76, 0.70, 0.62))
		st_lbl.text = "✓" if cleared else ("★" if disc else "?")
		stamp.add_child(st_lbl)

		var title := Label.new()
		title.position = Vector2(96, 10)
		title.size = Vector2(398, 26)
		title.add_theme_font_size_override("font_size", 17)
		title.add_theme_color_override("font_color", Color(0.22, 0.12, 0.05) if (disc or cleared) else Color(0.84, 0.78, 0.68))
		title.text = ("%s  ·  %s" % [str(def["name"]), str(def["sticker_name"])]) if (disc or cleared) else "???  （未发现彩蛋）"
		FontStyles.apply_title(title)
		card.add_child(title)

		var sub := Label.new()
		sub.position = Vector2(96, 38)
		sub.size = Vector2(398, 56)
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sub.add_theme_font_size_override("font_size", 12)
		sub.add_theme_color_override("font_color", Color(0.32, 0.20, 0.10) if (disc or cleared) else Color(0.70, 0.64, 0.56))
		if disc or cleared:
			var rec_txt := "最佳: 第%d层  ·  通关%d次" % [int(best.get("best_floor", 0)), int(best.get("clears", 0))]
			if str(best.get("best_diff", "")) != "":
				rec_txt += " (%s)" % DifficultyConfig.get_tier_name(str(best["best_diff"]))
			sub.text = "口令: %s  |  %s\n%s" % [str(def["canon"]), rec_txt, str(def["summary"])]
		else:
			sub.text = "线索：" + str(def["riddle"])
		card.add_child(sub)
