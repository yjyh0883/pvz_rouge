extends RefCounted
class_name IZombiePlanningPanel


static func _label(host: Control, where: Vector2, size: Vector2, value: String, font: int = 15) -> Label:
	var l: = Label.new()
	l.position = where
	l.size = size
	l.text = value
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font)
	host.add_child(l)
	return l


static func _button(host: Control, name_id: String, where: Vector2, size: Vector2, value: String, cb: Callable) -> Button:
	var b: = Button.new()
	b.name = name_id
	b.position = where
	b.size = size
	b.text = value
	b.focus_mode = Control.FOCUS_NONE
	VisualAssets.apply_stone_button_style(b)
	b.pressed.connect(cb)
	host.add_child(b)
	return b


static func _board_text(board: Dictionary, hand: Array[String]) -> String:
	var lines: PackedStringArray = []
	var row_n: int = 0
	for row: Dictionary in board.get("rows", []):
		row_n += 1
		var plants: PackedStringArray = []
		for p: Dictionary in row.get("plants", []):
			var id: String = str(p.get("id", ""))
			var plant: PlantData = DataRegistry.get_plant(id)
			var plant_name: = plant.plant_name if plant != null and not plant.plant_name.is_empty() else id
			plants.append("%d格%s" % [int(p.get("col", 0)) + 1, plant_name])
		var tools: PackedStringArray = []
		var must: Array = row.get("hard_counters_required", [])
		var roles: Array = row.get("weaknesses", []) if must.is_empty() else must
		for id: Variant in roles:
			if str(id) in hand:
				tools.append(str(IZombieRogueCatalog.get_any_card(str(id)).get("short_name", id)))
		lines.append("%d路：%s · %d☀\n%s：%s" % [row_n, " / ".join(plants), int(row.get("sun_yield", 0)), "破阵" if must.is_empty() else "克制牌", "、".join(tools) if not tools.is_empty() else "无推荐"])
	return "\n".join(lines)


static func build(host: Control, manager: Node, refresh: Callable) -> void :
	var stage: int = IZombieMode.stage_index + 1
	var hand: Array[String] = manager.get("hand_ids")
	var is_fork: bool = IZombieRoutePlanner.is_fork(stage)
	var boards: Array[Dictionary] = IZombieRoutePlanner.fork_boards(stage, hand) if is_fork else [IZombieRoutePlanner.default_board(stage, hand)]
	var status: = _label(host, Vector2(28, 396), Vector2(940, 22), "")
	if is_fork and not boards.is_empty() and IZombieRoutePlanner.target_stage != stage:
		if not IZombieRoutePlanner.choose(stage, 0, hand):
			status.text = "预览尚未保存；出发前会重试。"
	_label(host, Vector2(28, 60), Vector2(936, 25), "第 %d 关侦察 · 掠夺量、破阵成本均为估算" % stage, 18)
	for i: int in range(boards.size()):
		var board: Dictionary = boards[i]
		var x: float = 28.0 + 474.0 * i
		var selected: int = IZombieRoutePlanner.picked if IZombieRoutePlanner.target_stage == stage else 0
		var caption: = "路线 %s" % ("A" if i == 0 else "B") if is_fork else "下关阵型"
		var detail: = "%s  ·  掠夺 %d☀ / 破阵约 %d☀" % [caption, board.get("total_sun_yield", 0), board.get("total_clear_cost", 0)]
		_label(host, Vector2(x, 90), Vector2(456, 24), detail, 16)
		_label(host, Vector2(x, 118), Vector2(456, 232), _board_text(board, hand), 13)
		if is_fork:
			var b: = _button(host, "IZRoute%d" % i, Vector2(x, 354), Vector2(190, 34), "当前路线" if i == selected else "选择 " + caption, func() -> void :
				if IZombieRoutePlanner.choose(stage, i, hand): refresh.call()
				else: status.text = "路线无法保存，选择未更改")
			b.disabled = i == selected and IZombieRoutePlanner.target_stage == stage
	if boards.is_empty():
		_label(host, Vector2(28, 100), Vector2(920, 45), "没有通过预算检查的备选阵型，将沿用普通路线。")
	if IZombieLabRuntime.injection_open():
		var ex_names: Array = [["IZInjection", IZombieLabCatalog.EXP_INJECTION], ["IZCulture", IZombieLabCatalog.EXP_CULTURE], ["IZAdvanceLine", IZombieLabCatalog.EXP_ADVANCE_LINE], ["IZBerserkSerum", IZombieLabCatalog.EXP_BERSERK]]
		var ex_x: float = 28.0
		for pair: Array in ex_names:
			var eid: String = str(pair[1]); var def: Dictionary = IZombieLabCatalog.get_experiment(eid)
			var picked_e: bool = IZombieLabRuntime.experiment_id == eid and IZombieLabRuntime.experiment_stage == stage
			var pot_pick: String = _first_storable_potion() if eid == IZombieLabCatalog.EXP_CULTURE else ""
			var btn_e: Button = _button(host, str(pair[0]), Vector2(ex_x, 424), Vector2(228, 42), ("已选:%s" if picked_e else "%s·%d币") % ([str(def["name"])] if picked_e else [str(def["name"]), int(def["cost"])]), func() -> void:
				var body: String = "支出 %d 僵王币。\n增益：%s\n代价：%s" % [int(def["cost"]), str(def["gain"]), str(def["drawback"])]
				_confirm(host, str(def["name"]), body, func() -> void:
					if IZombieLabRuntime.buy_experiment(eid, pot_pick): refresh.call()
					else: status.text = "实验未能保存或条件不足，未扣费"))
			btn_e.tooltip_text = ""
			btn_e.disabled = picked_e or not IZombieLabRuntime.can_buy_experiment(eid, pot_pick)
			ex_x += 238.0
	if IZombieMode.stage_index >= 4:
		var fu_list: Array = [["IZFusion", IZombieLabCatalog.FUSE_VAULT_SHIELD], ["IZFusionCatapult", IZombieLabCatalog.FUSE_BUCKET_CATAPULT], ["IZFusionDigger", IZombieLabCatalog.FUSE_DIGGER_JACK]]
		var fx: float = 28.0
		for fp: Array in fu_list:
			var fid: String = str(fp[1]); var fdef: Dictionary = IZombieLabCatalog.get_fusion(fid)
			var is_this: bool = IZombieLabRuntime.fused and IZombieLabRuntime.fused_id == fid
			var b_f: Button = _button(host, str(fp[0]), Vector2(fx, 476), Vector2(304, 46), ("已融合：%s" % str(fdef["name"])) if is_this else ("%s · %d币" % [str(fdef["name"]), int(fdef["coin_cost"])]), func() -> void:
				var mats: String = " + ".join(fdef["materials"] as Array)
				var fbody: String = "支出 %d 僵王币，本局封存[%s]。\n投放 %d☀：%s" % [int(fdef["coin_cost"]), mats, int(fdef["cost"]), str(fdef["desc"])]
				_confirm(host, str(fdef["name"]), fbody, func() -> void:
					if IZombieLabRuntime.buy_fusion_recipe(fid, hand):
						manager.call("sync_hand_from_runtime"); refresh.call()
					else: status.text = "融合未能保存，未扣费"))
			b_f.tooltip_text = ""
			b_f.disabled = not IZombieLabRuntime.can_fuse_recipe(fid, hand)
			fx += 318.0

static func _first_storable_potion() -> String:
	for pv: Variant in (IZombieMode.supply_offers.get("potions", []) as Array):
		if pv is Dictionary:
			var pid: String = str((pv as Dictionary).get("id", ""))
			if IZombiePotionRuntime.can_store(pid):
				return pid
	return ""


static func attach_board_preview(hud: CanvasLayer) -> void :
	var panel: = Control.new()
	panel.name = "IZBattleRecon";panel.position = Vector2(1090, 646)
	hud.add_child(panel)
	_button(panel, "IZCurrentBoard", Vector2.ZERO, Vector2(165, 44), "本关阵型", func() -> void :
		var manager: Node = hud.get("manager") as Node
		if manager == null or panel.has_node("IZBoardDetails"):
			return
		var board: Dictionary = manager.get("current_board")
		var hand: Array[String] = manager.get("hand_ids")
		var dialog: = AcceptDialog.new()
		dialog.name = "IZBoardDetails"
		dialog.title = "第 %d 关初始阵型" % IZombieMode.stage_index
		dialog.dialog_text = "各路从左向右（脑→投放线），所列阳光为开场估算。\n\n" + _board_text(board, hand)
		dialog.confirmed.connect(dialog.queue_free)
		dialog.canceled.connect(dialog.queue_free)
		panel.add_child(dialog)
		dialog.popup_centered(Vector2i(660, 410)))


static func _confirm(host: Control, heading: String, body: String, cb: Callable) -> void :
	if host.has_node("IZConfirm"):
		return
	var dialog: = ConfirmationDialog.new()
	dialog.name = "IZConfirm"
	dialog.title = heading
	dialog.dialog_text = body
	dialog.ok_button_text = "确认"
	dialog.cancel_button_text = "取消"
	dialog.confirmed.connect( func() -> void :
		dialog.hide()
		dialog.queue_free()
		cb.call())
	dialog.canceled.connect( func() -> void : dialog.hide();dialog.queue_free())
	host.add_child(dialog)
	dialog.popup_centered(Vector2i(480, 150))
