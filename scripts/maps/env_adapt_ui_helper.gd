extends RefCounted
class_name EnvAdaptUiHelper

## V2 地形/天气适应饰品 UI 与快捷应急部署工具助手（零 Autoload 静态引用）

const TEX_PLANTER := "res://assets/items/generated/folding_planter.png"
const TEX_NEEDLE := "res://assets/items/generated/seasonal_graft_needle.png"


static func _dr() -> Node:
	var t := Engine.get_main_loop() as SceneTree
	return t.root.get_node_or_null("DataRegistry") if t != null else null


static func _plant_name(pid: String) -> String:
	if pid == "":
		return "未指定"
	var dr := _dr()
	var pd := dr.call("get_plant", pid) as PlantData if (dr != null and dr.has_method("get_plant")) else null
	return pd.plant_name if pd != null else pid


static func apply_planter_tool(ctrl: Node, grid_pos: Vector2i) -> Dictionary:
	if ctrl == null:
		return {"ok": false}
	var gm := ctrl.get("game_manager") as Node
	var res := EnvAdaptItemEffects.try_deploy_temp_carrier(gm, grid_pos)
	if bool(res.get("ok", false)):
		ctrl.call("cancel_tool")
	elif gm != null:
		var hud := gm.get("hud") as Node
		if hud != null and hud.has_method("show_toast"):
			hud.call("show_toast", str(res.get("reason", "无法部署")), Color(1.0, 0.72, 0.38))
		if EnvAdaptItemEffects.get_planter_remaining() <= 0:
			ctrl.call("cancel_tool")
	return res


static func sync_planter_cursor(cursor_sp: Sprite2D, mouse_pos: Vector2, hover_in_grid: bool) -> void:
	if cursor_sp == null:
		return
	cursor_sp.texture = VisualAssets.get_texture(TEX_PLANTER)
	cursor_sp.position = mouse_pos + Vector2(16, -16)
	cursor_sp.rotation = -0.18 if hover_in_grid else 0.0
	cursor_sp.scale = Vector2(0.42, 0.42)
	cursor_sp.visible = true


static func draw_planter_preview(ctrl: CanvasItem, gm: Node, grid: GridManager, hover_grid: Vector2i) -> void:
	if ctrl == null or grid == null:
		return
	var env := gm.get("environment_controller") as Node if gm != null else null
	var cid := EnvAdaptItemEffects.resolve_emergency_carrier_id(grid, env, hover_grid)
	var col := Color(0.42, 0.96, 0.56) if cid != "" else Color(1.0, 0.36, 0.32)
	var wpos := grid.grid_to_world(hover_grid.y, hover_grid.x)
	var r := Rect2(wpos - GridManager.CELL_SIZE * 0.5 + Vector2(4, 4), GridManager.CELL_SIZE - Vector2(8, 8))
	ctrl.draw_rect(r, Color(col.r, col.g, col.b, 0.22))
	ctrl.draw_rect(r, Color(col.r, col.g, col.b, 0.92), false, 2.2)


static func sync_seed_chooser_graft_bar(ov: Node, right_panel: Panel, _selected: Array[String]) -> void:
	if ov == null or right_panel == null:
		return
	var own := EnvAdaptItemEffects.has_item("seasonal_graft_needle")
	var btn := right_panel.get_node_or_null("GraftPickBtn") as Button
	var rt := right_panel.get_node_or_null("NodeTitleLbl") as Label
	if not own:
		if btn != null:
			btn.visible = false
		if rt != null:
			rt.size.x = 402.0
		return
	if btn == null:
		btn = Button.new()
		btn.name = "GraftPickBtn"
		btn.position = Vector2(242, 14)
		btn.size = Vector2(176, 30)
		btn.add_theme_font_size_override("font_size", 12)
		btn.tooltip_text = ""
		VisualAssets.apply_small_button_style(btn)
		VisualAssets.apply_button_icon(btn, TEX_NEEDLE, 18)
		btn.pressed.connect(func() -> void:
			EnvAdaptItemEffects.cycle_graft_target()
			Sfx.play("ui_click", 0.04)
			refresh_graft_button_text(btn)
		)
		right_panel.add_child(btn)
	btn.visible = true
	if rt != null:
		rt.size.x = 218.0
	refresh_graft_button_text(btn)


static func sync_shop_graft_button(_shop_ui: Control, deck_panel: Panel) -> void:
	if deck_panel == null:
		return
	var own := EnvAdaptItemEffects.has_item("seasonal_graft_needle")
	var btn := deck_panel.get_node_or_null("ShopGraftBtn") as Button
	var syn_lbl := deck_panel.get_node_or_null("SynergyLabel") as Control
	if not own:
		if btn != null:
			btn.visible = false
		if syn_lbl != null:
			syn_lbl.offset_left = 396.0
		return
	if btn == null:
		btn = Button.new()
		btn.name = "ShopGraftBtn"
		btn.position = Vector2(392.0, 5.0)
		btn.size = Vector2(148.0, 34.0)
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", FontStyles.sz(13, 16, 17))
		btn.tooltip_text = ""
		VisualAssets.apply_stone_button_style(btn)
		UiLockIconHelper.tighten_button_margins(btn, 8, 4)
		VisualAssets.apply_button_icon(btn, TEX_NEEDLE, 16)
		btn.pressed.connect(func() -> void:
			EnvAdaptItemEffects.cycle_graft_target()
			Sfx.play("ui_click", 0.04)
			refresh_graft_button_text(btn)
		)
		deck_panel.add_child(btn)
	btn.visible = true
	if syn_lbl != null:
		syn_lbl.offset_left = 548.0
	refresh_graft_button_text(btn)


static func refresh_graft_button_text(btn: Button) -> void:
	if btn == null:
		return
	var tid := EnvAdaptItemEffects.get_graft_target_id()
	btn.text = "嫁接: %s" % _plant_name(tid)
