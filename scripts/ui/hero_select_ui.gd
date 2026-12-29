extends Control
class_name HeroSelectUI



const GOLD_SEL: = Color(1.0, 0.86, 0.28, 1.0)
const SUBTLE_BORDER: = Color(0.42, 0.3, 0.16, 0.72)

var selected_theme_id: String = "day_frontyard"
var selected_brain_id: String = "ocd"
var selected_plants: Array[String] = ["sunflower", "snow_pea", "ice_shroom"]
var selected_difficulty_id: String = "normal"; var selected_ascension: int = 0
var selected_rarity_filter: String = "all"; var draft_mode: bool = true
var _draft_pool: Array[String] = []; var _draft_reroll_n: int = 0
var current_step: int = 1
var brain_cards: Dictionary = {}
var diff_buttons: Dictionary = {}

var _detail_panel: Panel = null; var _step2_bar: Panel = null; var _slots_panel: Panel = null
var _pool_panel: Panel = null; var _almanac_panel: Panel = null; var _preview_plant_id: String = ""
var _rarity_bar: HBoxContainer = null; var _pool_grid: GridContainer = null; var _seed_input: LineEdit = null
var _step1_btn: Button = null; var _step2_btn: Button = null; var _quick_start_btn: Button = null

@onready var header_panel: Panel = $HeaderPanel
@onready var difficulty_panel: Panel = $DifficultyPanel
@onready var diff_buttons_box: HBoxContainer = $DifficultyPanel / DiffButtons
@onready var diff_desc_label: Label = $DifficultyPanel / DiffDesc
@onready var heroes_container: GridContainer = $HeroesContainer
@onready var back_button: Button = $BackButton
@onready var summary_panel: Panel = $SummaryPanel
@onready var summary_label: Label = $SummaryPanel / SummaryLabel
@onready var start_run_button: Button = $StartRunButton


func _ready() -> void :
	var base_world: = WorldDLCRegistry.get_base_world()
	if base_world != null and base_world.theme_id != "":
		selected_theme_id = base_world.theme_id

	header_panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.2, 0.13, 0.06, 0.92), SUBTLE_BORDER))
	difficulty_panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.15, 0.11, 0.06, 0.92), SUBTLE_BORDER))
	summary_panel.visible = false
	VisualAssets.apply_stone_button_style(back_button)
	VisualAssets.apply_cta_button_style(start_run_button)
	VisualAssets.add_hover_pop(back_button, 1.05)
	VisualAssets.add_hover_pop(start_run_button, 1.05)

	back_button.pressed.connect(_on_back_pressed)
	start_run_button.pressed.connect(_on_start_pressed)
	draft_mode = not PlatformProfile.is_touch_ui()
	HeroSelectMetaHelper.setup(self)
	if not draft_mode: _apply_recommended_for_brain(selected_brain_id)
	_init_wizard_chrome()

	_build_difficulty_buttons()
	_build_brain_cards()
	_rebuild_draft(true)
	set_step(1)
	add_to_group("mvh_font_refresh")
	MobileViewportHelper.attach_centered_layout(self)
	HeroSelectWizardHelper.apply_responsive_layout(self)
	Sfx.bgm("menu")


func _init_wizard_chrome() -> void :
	var chrome: = HeroSelectWizardHelper.build_chrome(self)
	_step1_btn = chrome["step1_btn"] as Button;_step2_btn = chrome["step2_btn"] as Button
	_detail_panel = chrome["detail_panel"] as Panel;_step2_bar = chrome["step2_bar"] as Panel
	_pool_panel = chrome["pool_panel"] as Panel;_rarity_bar = chrome["rarity_bar"] as HBoxContainer
	_pool_grid = chrome["pool_grid"] as GridContainer
	_slots_panel = chrome["slots_panel"] as Panel;_almanac_panel = chrome["almanac_panel"] as Panel


func set_step(step: int) -> void :
	current_step = clampi(step, 1, 2)
	_refresh_selection()


func set_ascension(lv: int, force: bool = false) -> void :
	HeroSelectMetaHelper.set_ascension(self, lv, force)


func _build_difficulty_buttons() -> void :
	for c in diff_buttons_box.get_children():
		c.queue_free()
	diff_buttons.clear()
	for tier in DifficultyConfig.get_all_tiers():
		var did: = str(tier["id"])
		var btn: = Button.new()
		btn.custom_minimum_size = Vector2(84, 40);btn.flat = false
		btn.text = str(tier["name"]);btn.add_theme_font_size_override("font_size", FontStyles.sz(15, 17))
		btn.pressed.connect( func() -> void :
			selected_difficulty_id = did
			Sfx.play("ui_click", 0.04)
			_sanitize_selected_plants()
			_refresh_selection()
		)
		diff_buttons_box.add_child(btn)
		diff_buttons[did] = btn


func _build_brain_cards() -> void :
	for child in heroes_container.get_children():
		child.queue_free()
	brain_cards.clear()
	for trait_d in BrainTraitCatalog.get_all_traits():
		var bid: = str(trait_d["id"])
		var entry: = BrainDraftRenderer.build_brain_card(trait_d, _on_pick_brain)
		heroes_container.add_child(entry["btn"] as Control)
		brain_cards[bid] = entry


func _on_pick_brain(bid: String) -> void :
	selected_brain_id = bid
	Sfx.play("ui_click", 0.04)
	if draft_mode: _draft_reroll_n = 0;_rebuild_draft(true)
	else: _sanitize_selected_plants()
	_refresh_selection()


func _on_pick_rarity_filter(fid: String) -> void :
	selected_rarity_filter = fid; (_pool_grid.get_parent() as ScrollContainer).scroll_vertical = 0
	Sfx.play("ui_click", 0.04)
	_refresh_selection()


func set_draft_mode(enabled: bool) -> void :
	draft_mode = enabled;_draft_reroll_n = 0; (_pool_grid.get_parent() as ScrollContainer).scroll_vertical = 0
	_rebuild_draft(false);_refresh_selection()


func _on_toggle_draft_mode() -> void : Sfx.play("ui_click", 0.04);set_draft_mode( not draft_mode)
func reroll_draft() -> void : Sfx.play("ui_click", 0.04);_draft_reroll_n += 1;_rebuild_draft(true);_refresh_selection()


func _rebuild_draft(reset_picks: bool = false) -> void :
	StarterDraftService.sync_hero_select_draft(self, DataRegistry, reset_picks)


func _sanitize_selected_plants() -> void :
	selected_plants = StarterShopService.sanitize_picks(selected_brain_id, selected_difficulty_id, selected_plants, DataRegistry)


func _apply_recommended_for_brain(bid: String) -> void :
	if draft_mode and not _draft_pool.is_empty():
		selected_plants = StarterDraftService.pick_valid_from_pool(bid, selected_difficulty_id, _draft_pool, DataRegistry);return
	var t: = BrainTraitCatalog.get_trait(bid)
	var rec: Array = t.get("recommended", ["sunflower", "peashooter", "wallnut"]) as Array
	selected_plants = StarterShopService.sanitize_picks(bid, selected_difficulty_id, rec, DataRegistry)


func _on_use_recommended() -> void :
	Sfx.play("ui_click", 0.04)
	_apply_recommended_for_brain(selected_brain_id)
	_refresh_selection()


func _on_randomize_brain() -> void :
	Sfx.play("ui_click", 0.04)
	var traits: = BrainTraitCatalog.get_all_traits()
	selected_brain_id = str(traits[randi() % traits.size()]["id"])
	if draft_mode: _draft_reroll_n = 0;_rebuild_draft(true)
	else: _sanitize_selected_plants()
	_refresh_selection()


func _on_randomize_deck() -> void :
	Sfx.play("ui_click", 0.04)
	if draft_mode:
		_draft_reroll_n += 1;_rebuild_draft(false)
		var cand: = StarterDraftService.pick_valid_from_pool(selected_brain_id, selected_difficulty_id, _draft_pool, DataRegistry)
		if not cand.is_empty(): selected_plants = cand
	else:
		selected_plants = StarterShopService.pick_random_starter(selected_brain_id, selected_difficulty_id, DataRegistry)
		if not bool(StarterShopService.evaluate_starter_readiness(selected_brain_id, selected_plants, selected_difficulty_id, DataRegistry)["can_start"]):
			_apply_recommended_for_brain(selected_brain_id)
	_refresh_selection()


func _on_randomize_all() -> void :
	Sfx.play("ui_click", 0.04)
	var traits: = BrainTraitCatalog.get_all_traits()
	selected_brain_id = str(traits[randi() % traits.size()]["id"])
	if draft_mode: _draft_reroll_n += 1;_rebuild_draft(true)
	else:
		selected_plants = StarterShopService.pick_random_starter(selected_brain_id, selected_difficulty_id, DataRegistry)
		if not bool(StarterShopService.evaluate_starter_readiness(selected_brain_id, selected_plants, selected_difficulty_id, DataRegistry)["can_start"]):
			_apply_recommended_for_brain(selected_brain_id)
	_refresh_selection()


func _on_add_plant(pid: String) -> void :
	if MobileUiInspectHelper.handle_hero_pool_tap(self, pid): return
	_confirm_add_plant(pid)

func _confirm_add_plant(pid: String) -> void:
	if draft_mode and not _draft_pool.is_empty() and not (pid in _draft_pool):
		Sfx.play("ui_error", 0.04);return
	var pd: = DataRegistry.get_plant(pid)
	var res: = StarterShopService.can_buy_starter_plant(selected_brain_id, selected_difficulty_id, selected_plants, pid, pd, DataRegistry)
	if not bool(res["ok"]):
		Sfx.play("ui_error", 0.04);return
	Sfx.play("shop_buy", 0.04)
	selected_plants.append(pid)
	_refresh_selection()


func _on_remove_plant(idx: int) -> void :
	if idx >= 0 and idx < selected_plants.size():
		Sfx.play("ui_click", 0.04)
		var res: = StarterShopService.remove_starter_plant(selected_plants, idx, DataRegistry)
		var new_picks: Array[String] = []
		for pv in (res["picks"] as Array):
			new_picks.append(str(pv))
		selected_plants = new_picks
		_refresh_selection()


func _on_hover_plant(pid: String) -> void :
	if PlatformProfile.is_touch_ui(): return
	_preview_plant_id = pid
	StarterAlmanacPanel.render_plant_almanac(_almanac_panel, pid, selected_brain_id, selected_difficulty_id, selected_plants, DataRegistry)


func _refresh_selection() -> void :
	var gest := get_node_or_null("StarterPoolGesture") as StarterPoolGestureController
	if gest != null: gest.cancel()
	for bid in brain_cards:
		BrainSelectStep1Helper.apply_card_state(brain_cards[bid] as Dictionary, bid == selected_brain_id)

	BrainMedalHelper.apply_diff_buttons_state(diff_buttons, selected_difficulty_id, selected_brain_id, GOLD_SEL, SUBTLE_BORDER)
	BrainMedalHelper.refresh_progress_bar(get_node_or_null("Step1GridHeader/BrainProgressBar") as Control)
	var cur_t: = DifficultyConfig.get_tier(selected_difficulty_id)
	diff_desc_label.text = str(cur_t["desc"])
	DifficultySelectHelper.sync_entry_bar(self)

	BrainDraftRenderer.render_step1_detail(_detail_panel, selected_brain_id, selected_difficulty_id)
	HeroSelectWizardHelper.render_step2_bar(_step2_bar, selected_brain_id, selected_difficulty_id, selected_plants, _on_use_recommended, _on_randomize_deck)
	BrainDraftRenderer.render_selected_slots(_slots_panel, selected_brain_id, selected_plants, selected_difficulty_id, _on_remove_plant, _on_hover_plant)
	BrainDraftRenderer.render_rarity_filter(_rarity_bar, selected_rarity_filter, _on_pick_rarity_filter, draft_mode, _on_toggle_draft_mode, reroll_draft)
	BrainDraftRenderer.render_plant_pool(_pool_grid, selected_brain_id, selected_difficulty_id, selected_plants, selected_rarity_filter, _on_add_plant, _draft_pool if draft_mode else ([] as Array[String]), _on_hover_plant)
	var fallback_pid: = _preview_plant_id if (_preview_plant_id != "" and ( not draft_mode or (_preview_plant_id in _draft_pool) or (_preview_plant_id in selected_plants))) else (selected_plants[0] if not selected_plants.is_empty() else (_draft_pool[0] if not _draft_pool.is_empty() else "sunflower"))
	StarterAlmanacPanel.render_plant_almanac(_almanac_panel, fallback_pid, selected_brain_id, selected_difficulty_id, selected_plants, DataRegistry)
	MobileUiInspectHelper.attach_hero_confirm_button(self, fallback_pid); StarterPoolGestureController.set_selection(_pool_grid, fallback_pid)

	var readiness: = StarterShopService.evaluate_starter_readiness(selected_brain_id, selected_plants, selected_difficulty_id, DataRegistry)
	summary_label.text = "%s  %s  %dG" % [str(BrainTraitCatalog.get_trait(selected_brain_id).get("name", "")), str(cur_t["name"]), int(readiness["remaining_gold"])]
	HeroSelectMetaHelper.refresh(self)
	HeroSelectWizardHelper.apply_step_visibility(self, current_step, bool(readiness["can_start"]))


func on_display_adapt_changed() -> void:
	HeroSelectWizardHelper.apply_responsive_layout(self)
	for did in diff_buttons:
		(diff_buttons[did] as Button).add_theme_font_size_override("font_size", FontStyles.sz(15, 17))
	_refresh_selection()


func open_difficulty_select() -> DifficultySelectOverlay:
	return DifficultySelectOverlay.open(self, selected_difficulty_id, selected_brain_id, _on_difficulty_confirmed, selected_ascension, func(lv: int) -> void: HeroSelectMetaHelper.set_ascension(self, lv))

func _on_difficulty_confirmed(did: String) -> void:
	if did != selected_difficulty_id: selected_difficulty_id = did; _sanitize_selected_plants(); _refresh_selection()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and not MobileViewportHelper.is_back_consumed_this_frame() and get_node_or_null("DifficultySelectOverlay") == null: _on_back_pressed()


func _on_back_pressed() -> void :
	Sfx.play("ui_click", 0.04)
	if current_step == 2:
		set_step(1);return
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _on_start_pressed() -> void :
	if current_step == 1:
		Sfx.play("ui_click", 0.04)
		set_step(2);return
	_launch_run()


func _on_quick_start_pressed() -> void :
	var readiness: = StarterShopService.evaluate_starter_readiness(selected_brain_id, selected_plants, selected_difficulty_id, DataRegistry)
	if not bool(readiness["can_start"]):
		Sfx.play("ui_error", 0.04);set_step(2);return
	_launch_run()


func _launch_run() -> void :
	var readiness: = StarterShopService.evaluate_starter_readiness(selected_brain_id, selected_plants, selected_difficulty_id, DataRegistry)
	if not bool(readiness["can_start"]):
		Sfx.play("ui_error", 0.04);return
	Sfx.play("ui_click", 0.04)
	var map_seed := RunRngService.parse_seed(_seed_input.text if _seed_input != null else "")
	RunData.start_brain_run(selected_brain_id, selected_plants, selected_theme_id, selected_difficulty_id, map_seed)
	AscensionConfig.apply_run_start(RunData, selected_ascension)
	RunData.ensure_map_initialized()
	RunSaveService.save_run(RunData, "res://scenes/level_select.tscn")
	get_tree().change_scene_to_file("res://scenes/level_select.tscn")
