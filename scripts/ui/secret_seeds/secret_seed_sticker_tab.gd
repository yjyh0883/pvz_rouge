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
	hl.position = Vector2(18, 10)
	hl.size = Vector2(1000, 32)
	hl.add_theme_font_size_override("font_size", FontStyles.sz(16, 18, 20))
	hl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.56))
	hl.text = "彩蛋贴纸进度：%d / 6  |  终极彩蛋【戴夫忘吃药了】：%s" % [core_cl, "已解锁！口令 DAVECHAOS" if chaos_ok else "集齐 6 枚贴纸后解锁"]
	hdr.add_child(hl)

	var scr: ScrollContainer = ScrollContainer.new()
	scr.position = Vector2(0, 64)
	scr.size = Vector2(1036, 442)
	scr.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scr)

	var grid := GridContainer.new()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 10)
	scr.add_child(grid)

	var card_h: float = 112.0 if PlatformProfile.is_mobile() else 106.0
	for sid: String in SecretSeedCatalog.ALL_IDS:
		var def := SecretSeedCatalog.get_def(sid)
		var disc := SecretSeedMetaService.is_discovered(sid)
		var cleared := SecretSeedMetaService.is_cleared(sid)
		var best := SecretSeedMetaService.get_best_record(sid)
		var col := SecretSeedCatalog.get_color(sid)

		var card := Panel.new()
		card.custom_minimum_size = Vector2(506, card_h)
		var bg := Pvz1UiStyle.PAPER_BG if (disc or cleared) else Pvz1UiStyle.WELL_BG
		var bd := col if cleared else (col.darkened(0.30) if disc else Pvz1UiStyle.WELL_RIM)
		card.add_theme_stylebox_override("panel", AlmanacBookHelper.make_tile_style(bg, bd, 3 if cleared else 2, 10))
		grid.add_child(card)

		var stamp := Panel.new()
		stamp.position = Vector2(12, 18)
		stamp.size = Vector2(70, 70)
		stamp.add_theme_stylebox_override("panel", AlmanacBookHelper.make_tile_style(col if cleared else Color(0.36, 0.30, 0.24), Color(0.18, 0.11, 0.06), 2, 35))
		card.add_child(stamp)

		var st_lbl := Label.new()
		st_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		st_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		st_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		st_lbl.add_theme_font_size_override("font_size", FontStyles.sz(20, 22, 24))
		st_lbl.add_theme_color_override("font_color", Color(0.18, 0.10, 0.04) if cleared else Color(0.86, 0.82, 0.74))
		st_lbl.text = "✓" if cleared else ("★" if disc else "?")
		stamp.add_child(st_lbl)

		var title := Label.new()
		title.position = Vector2(96, 8)
		title.size = Vector2(394, 28)
		title.add_theme_font_size_override("font_size", FontStyles.sz(17, 19, 21))
		title.add_theme_color_override("font_color", Pvz1UiStyle.INK_DARK if (disc or cleared) else Color(0.92, 0.88, 0.78))
		title.text = ("%s  ·  %s" % [str(def["name"]), str(def["sticker_name"])]) if (disc or cleared) else "???  （未发现彩蛋）"
		FontStyles.apply_title(title)
		card.add_child(title)

		var sub := Label.new()
		sub.position = Vector2(96, 38)
		sub.size = Vector2(394, card_h - 46.0)
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sub.add_theme_font_size_override("font_size", FontStyles.sz(14, 18, 19))
		sub.add_theme_color_override("font_color", Pvz1UiStyle.INK_MUTED if (disc or cleared) else Color(0.84, 0.80, 0.72))
		sub.add_theme_constant_override("outline_size", 0)
		if disc or cleared:
			var rec_txt := "最佳: 第%d层  ·  通关%d次" % [int(best.get("best_floor", 0)), int(best.get("clears", 0))]
			if str(best.get("best_diff", "")) != "":
				rec_txt += " (%s)" % DifficultyConfig.get_tier_name(str(best["best_diff"]))
			sub.text = "口令: %s  |  %s\n%s" % [str(def["canon"]), rec_txt, str(def["summary"])]
		else:
			sub.text = "线索：" + str(def["riddle"])
		card.add_child(sub)
