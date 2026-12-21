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
	var status: = _label(host, Vector2(28, 434), Vector2(940, 26), "")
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
		_label(host, Vector2(x, 94), Vector2(456, 25), detail, 17)
		_label(host, Vector2(x, 126), Vector2(456, 253), _board_text(board, hand), 14)
		if is_fork:
			var b: = _button(host, "IZRoute%d" % i, Vector2(x, 385), Vector2(190, 36), "当前路线" if i == selected else "选择 " + caption, func() -> void :
				if IZombieRoutePlanner.choose(stage, i, hand): refresh.call()
				else: status.text = "路线无法保存，选择未更改")
			b.disabled = i == selected and IZombieRoutePlanner.target_stage == stage
	if boards.is_empty():
		_label(host, Vector2(28, 100), Vector2(920, 45), "没有通过预算检查的备选阵型，将沿用普通路线。")
	if IZombieLabRuntime.injection_open():
		var bought: bool = IZombieLabRuntime.injection_stage == stage
		var b: = _button(host, "IZInjection", Vector2(28, 470), Vector2(450, 47), "已确认：先手注射" if bought else "先手注射 · %d币" % IZombieLabRuntime.INJECTION_COST, func() -> void :
			_confirm(host, "先手注射", "支出 125 僵王币。下关 +35 开局阳光，首只付费僵尸加速 4 秒；最多用 1 瓶药剂。", func() -> void :
				if IZombieLabRuntime.buy_injection(): refresh.call()
				else: status.text = "实验未能保存，未扣费"))
		b.disabled = bought or IZombieMode.zomboss_coins < IZombieLabRuntime.INJECTION_COST
		b.tooltip_text = "下关开局 +35☀；首只付费僵尸加速 4 秒；下关最多用 1 瓶药剂。"
	if IZombieMode.stage_index >= 4:
		var b: = _button(host, "IZFusion", Vector2(502, 470), Vector2(450, 47), "已融合：跃垒铁门" if IZombieLabRuntime.fused else "撑杆 + 铁门 → 跃垒铁门 · %d币" % IZombieLabRuntime.FUSION_COST, func() -> void :
			_confirm(host, "跃垒铁门", "支出 180 僵王币，本局封存撑杆与铁门。跃垒铁门投放 135☀，成功翻越后获得可被磁力菇吸走的 180 护甲。", func() -> void :
				if IZombieLabRuntime.buy_fusion(hand):
					manager.call("sync_hand_from_runtime")
					refresh.call()
				else: status.text = "融合未能保存，未扣费"))
		b.tooltip_text = "确认即封存两张材料卡，仅本局有效。投放 135☀，成功跃过植物后获得 180 金属护甲。"
		b.disabled = not IZombieLabRuntime.can_fuse(hand)
		if b.disabled and not IZombieLabRuntime.fused:
			b.tooltip_text += "\n需要足够僵王币、材料、低费卡和可解的后续阵型。"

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
