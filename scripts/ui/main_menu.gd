extends Control
class_name MainMenu



const SLAB_ADV: = "res://assets/ui/selector_slab_adv_blank.png"
const SLAB_ADV_HL: = "res://assets/ui/selector_slab_adv_blank_hl.png"
const SLAB_MID: = "res://assets/ui/selector_slab_mid_blank.png"
const SLAB_MID_HL: = "res://assets/ui/selector_slab_mid_blank_hl.png"
const SLAB_BOT: = "res://assets/ui/selector_slab_bot_blank.png"
const SLAB_BOT_HL: = "res://assets/ui/selector_slab_bot_blank_hl.png"


const RECT_ROW1: = Rect2(38, 12, 488, 146)
const RECT_ROW2: = Rect2(50, 124, 466, 130)
const RECT_ROW3: = Rect2(62, 224, 444, 124)
const RECT_ROW4: = Rect2(74, 320, 424, 118)

@onready var title_label: Label = $TitleLabel
@onready var menu_panel: TextureRect = $MenuPanel
@onready var continue_button: Button = $MenuPanel / ContinueButton
@onready var start_button: Button = $MenuPanel / StartButton
@onready var travel_button: Button = $MenuPanel / TravelButton
@onready var almanac_button: Button = $MenuPanel / AlmanacButton
@onready var zombie_almanac_button: Button = $MenuPanel / ZombieAlmanacButton
@onready var keybind_button: Button = $KeybindButton
@onready var help_button: Button = $HelpButton
@onready var quit_button: Button = $QuitButton

var _challenge_slab_btn: Button = null
var _izombie_slab_btn: Button = null
var _side_action_btn: Button = null
var _settings_menu: SettingsMenu = null


func _ready() -> void :
	DisplayAdaptService.apply_to_tree(get_tree())
	MobileViewportHelper.ensure_android_back_policy(get_tree())
	continue_button.pressed.connect(_on_continue_pressed)
	start_button.pressed.connect(_on_start_pressed)
	travel_button.pressed.connect(_on_travel_pressed)
	almanac_button.pressed.connect(_on_almanac_pressed)
	zombie_almanac_button.pressed.connect(_on_zombie_almanac_pressed)
	keybind_button.pressed.connect(_on_keybind_pressed)
	help_button.pressed.connect(_on_help_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	title_label.text = "植物大战僵尸爬塔版"
	menu_panel.clip_contents = false

	_setup_carved_version_label()
	_install_ambient_layers()
	_build_left_decor()
	_build_extra_mode_slabs()
	_setup_styles()
	_refresh_save_state()
	MobileViewportHelper.attach_centered_layout(self)
	_play_intro_animation()
	Sfx.bgm("menu")


func _setup_carved_version_label() -> void :
	var ver_lbl: = get_node_or_null("VersionLabel") as Label
	if ver_lbl == null:
		return
	var app_ver: = str(ProjectSettings.get_setting("application/config/version", "")).strip_edges()
	ver_lbl.text = "爬塔版 v%s" % (app_ver if app_ver != "" else "0.7.0")
	ver_lbl.position = Vector2(18, 686)
	ver_lbl.size = Vector2(220, 24)
	ver_lbl.rotation_degrees = 0.0
	ver_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	ver_lbl.add_theme_font_override("font", load(MainMenuDecorHelper.PVZ_FONT_PATH) as Font)
	ver_lbl.add_theme_font_size_override("font_size", 13)
	ver_lbl.add_theme_color_override("font_color", Color(0.9, 0.9, 0.86, 0.65))
	ver_lbl.add_theme_color_override("font_shadow_color", Color(0.06, 0.06, 0.04, 0.55))
	ver_lbl.add_theme_constant_override("shadow_offset_x", 1)
	ver_lbl.add_theme_constant_override("shadow_offset_y", 1)
	ver_lbl.add_theme_constant_override("outline_size", 0)


func _install_ambient_layers() -> void :
	var sky_fx: = MainMenuAmbientFx.new()
	sky_fx.name = "AmbientSkyFx"
	sky_fx.is_foreground = false
	add_child(sky_fx)
	move_child(sky_fx, 2)


func _build_left_decor() -> void :
	var clears: = SaveService.get_total_clears()
	MainMenuDecorHelper.build_welcome_sign(self, Vector2(72, -12), Vector2(398, 202), clears)

	_side_action_btn = Button.new()
	_side_action_btn.name = "ChallengeButton"
	_side_action_btn.position = Vector2(76, 174)
	_side_action_btn.size = Vector2(392, 92)
	_side_action_btn.text = "每日挑战"
	add_child(_side_action_btn)
	MainMenuDecorHelper.apply_hanging_wood_button(_side_action_btn, MainMenuDecorHelper.WOODSIGN2_BLANK_PATH, 0.13, 25, 0.4, 3.6)
	_side_action_btn.pressed.connect(_on_side_action_pressed)

	var log_btn: = Button.new()
	log_btn.name = "OpenTelemetryButton"
	log_btn.position = Vector2(86, 256)
	log_btn.size = Vector2(236, 54)
	log_btn.text = "对局日志"
	log_btn.tooltip_text = "打开本地对局记录目录"
	add_child(log_btn)
	MainMenuDecorHelper.apply_hanging_wood_button(log_btn, MainMenuDecorHelper.WOOD_PLANK_PATH, 0.24, 20, -1.0, 4.0)
	log_btn.pressed.connect( func() -> void :
		if RunTelemetryService.open_directory() != OK:
			log_btn.tooltip_text = "打开失败"
	)

	MainMenuDecorHelper.add_wood_chip_decor(self, Vector2(96, 304), Vector2(88, 38))
	MainMenuDecorHelper.build_trophy_pedestal_button(self, Vector2(76, 424), Vector2(154, 232), func() -> void :
		Sfx.play("ui_click", 0.04)
		AchievementsOverlay.open(self)
	)


func _build_extra_mode_slabs() -> void :
	_challenge_slab_btn = Button.new()
	_challenge_slab_btn.name = "ChallengeSlabButton"
	_challenge_slab_btn.tooltip_text = str(GameModeCatalog.get_mode(GameModeCatalog.MODE_CHALLENGE).get("tooltip", ""))
	_challenge_slab_btn.pressed.connect( func() -> void : Sfx.play("grave_button", 0.04);ChallengeHubOverlay.open(self))
	menu_panel.add_child(_challenge_slab_btn)

	_izombie_slab_btn = Button.new()
	_izombie_slab_btn.name = "IZombieSlabButton"
	_izombie_slab_btn.tooltip_text = str(GameModeCatalog.get_mode(GameModeCatalog.MODE_I_ZOMBIE).get("tooltip", ""))
	_izombie_slab_btn.pressed.connect(_on_izombie_pressed)
	menu_panel.add_child(_izombie_slab_btn)


func _setup_styles() -> void :
	MainMenuDecorHelper.apply_almanac_book_button(almanac_button)
	MainMenuDecorHelper.apply_mini_stone_button(zombie_almanac_button, "僵尸\n图鉴")
	if PlatformProfile.is_mobile():
		MainMenuDecorHelper.build_mobile_actions(self, [keybind_button, help_button, quit_button])
	else:
		MainMenuDecorHelper.apply_vase_hotspot_button(keybind_button, "菜单 / 选项设置")
		MainMenuDecorHelper.apply_vase_hotspot_button(help_button, "帮助 / 核心玩法")
		MainMenuDecorHelper.apply_vase_hotspot_button(quit_button, "退出游戏")
	continue_button.z_index = 4
	start_button.z_index = 4
	travel_button.z_index = 3
	if _challenge_slab_btn != null:
		_challenge_slab_btn.z_index = 2
	if _izombie_slab_btn != null:
		_izombie_slab_btn.z_index = 1


func _refresh_save_state() -> void :
	var has_save: = RunSaveService.has_saved_run()
	var has_travel: = TravelSaveService.has_saved_travel()
	continue_button.visible = has_save
	start_button.visible = not has_save
	zombie_almanac_button.visible = false
	almanac_button.visible = true
	almanac_button.tooltip_text = ""

	var side_lbl: = _side_action_btn.get_node_or_null("WoodLabel") as Label if _side_action_btn != null else null
	if has_save:
		var sm: = RunSaveService.get_saved_summary()
		var h_name: = BrainTraitCatalog.resolve_display_name(str(sm.get("brain_id", "")), str(sm.get("hero_id", "gardener")), DataRegistry)
		var d_name: = DifficultyConfig.get_tier_name(str(sm.get("difficulty_id", "normal")))
		var place: = "整备站" if "shop_ui" in str(sm.get("resume_scene", "")) else "路线图"
		continue_button.tooltip_text = "继续 %s %s ♥%d/5 %s" % [h_name, d_name, int(sm.get("run_lives", 5)), place]
		var adv_badge: = "第%d幕 %d/%d" % [int(sm.get("current_act", 1)), int(sm.get("global_floor", 0)), int(sm.get("total_floors", 36))]
		_place_and_style(continue_button, RECT_ROW1, SLAB_ADV, SLAB_ADV_HL, "继续爬塔", 7.4, 46, 12.0, adv_badge, Vector2(164, 22))
		if side_lbl != null: side_lbl.text = "新的冒险"
		if _side_action_btn != null: _side_action_btn.tooltip_text = "放弃当前进度并开启新一局植物爬塔"
	else:
		start_button.tooltip_text = str(GameModeCatalog.get_mode(GameModeCatalog.MODE_PLANT_TOWER).get("tooltip", ""))
		_place_and_style(start_button, RECT_ROW1, SLAB_ADV, SLAB_ADV_HL, "植物爬塔", 7.4, 46, 12.0, "邻居肉鸽", Vector2(164, 22))
		var today_spec: = ChallengeCatalog.get_daily_spec(Time.get_date_dict_from_system(), DataRegistry)
		var today_done: = bool(MetaProgressionService.get_daily_record(str(today_spec.get("date_key", ""))).get("cleared", false))
		if side_lbl != null: side_lbl.text = "每日挑战 ✓" if today_done else "每日挑战"
		if _side_action_btn != null: _side_action_btn.tooltip_text = "今日每日挑战已完成！" if today_done else "快捷进入今日随机规则挑战"

	var travel_label: = ("无尽旅行 · R%d" % int(TravelSaveService.get_saved_summary().get("round", 1))) if has_travel else "无尽旅行"
	travel_button.disabled = not has_travel
	travel_button.modulate = Color.WHITE if has_travel else Color(0.84, 0.84, 0.88, 0.78)
	travel_button.tooltip_text = "继续无尽旅行模式" if has_travel else str(GameModeCatalog.get_mode(GameModeCatalog.MODE_ENDLESS_TRAVEL).get("tooltip", ""))
	_place_and_style(travel_button, RECT_ROW2, SLAB_MID, SLAB_MID_HL, travel_label, 6.9, 34, -2.0)
	MainMenuDecorHelper.attach_lock_icon(travel_button, not has_travel, 28.0)
	_place_and_style(_challenge_slab_btn, RECT_ROW3, SLAB_BOT, SLAB_BOT_HL, "挑战模式", 7.6, 38, -2.0)
	_place_and_style(_izombie_slab_btn, RECT_ROW4, SLAB_BOT, SLAB_BOT_HL, "我是僵尸", 7.9, 36, -2.0)
	if _izombie_slab_btn != null:
		_izombie_slab_btn.modulate = Color.WHITE
	MobileUiInspectHelper.apply_main_menu_mobile(self)


func _place_and_style(btn: Button, rect: Rect2, n_path: String, hl_path: String, txt: String, tilt: float, fsz: int, y_off: float, badge: String = "", badge_pos: Vector2 = Vector2.ZERO) -> void :
	if btn == null:
		return
	btn.offset_left = rect.position.x
	btn.offset_top = rect.position.y
	btn.offset_right = rect.end.x
	btn.offset_bottom = rect.end.y
	btn.size = rect.size
	MainMenuDecorHelper.apply_carved_slab_button(btn, n_path, hl_path, txt, tilt, fsz, y_off, badge, badge_pos)


func _play_intro_animation() -> void :
	var target_y: = menu_panel.position.y
	menu_panel.modulate.a = 0.0
	menu_panel.position.y = target_y + 12.0
	var tw: = create_tween().set_parallel(true)
	tw.tween_property(menu_panel, "modulate:a", 1.0, 0.3)
	tw.tween_property(menu_panel, "position:y", target_y, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_side_action_pressed() -> void :
	if RunSaveService.has_saved_run():
		_on_start_pressed()
	else:
		Sfx.play("ui_click", 0.04)
		ChallengeHubOverlay.open(self)


func _on_continue_pressed() -> void :
	Sfx.play("grave_button", 0.04)
	var target: = RunSaveService.load_into_run_data(RunData)
	get_tree().change_scene_to_file(target if target != "" else "res://scenes/level_select.tscn")


func _on_start_pressed() -> void :
	Sfx.play("grave_button", 0.04)
	RunData.reset_run()
	get_tree().change_scene_to_file("res://scenes/hero_select.tscn")


func _on_travel_pressed() -> void :
	if not TravelSaveService.has_saved_travel():
		return
	Sfx.play("grave_button", 0.04)
	if TravelSaveService.load_into_run_data(RunData):
		get_tree().change_scene_to_file("res://scenes/ui/travel_hub.tscn")


func _on_izombie_pressed() -> void :
	if PlatformProfile.is_mobile(): Sfx.play("ui_error", 0.04);return
	Sfx.play("grave_button", 0.04)
	IZombiePreviewDialog.enter_from_menu(self)


func _on_almanac_pressed() -> void :
	Sfx.play("paper_flip", 0.04)
	add_child(PlantAlmanacOverlay.new())


func _on_zombie_almanac_pressed() -> void :
	Sfx.play("paper_flip", 0.04)
	ZombieAlmanacOverlay.open(self, 60)


func _on_keybind_pressed() -> void :
	if _settings_menu == null or not is_instance_valid(_settings_menu):
		var scene: = load("res://scenes/ui/settings_menu.tscn") as PackedScene
		if scene == null:
			return
		_settings_menu = scene.instantiate() as SettingsMenu
		add_child(_settings_menu)
	_settings_menu.show_menu(false)


func _on_help_pressed() -> void :
	Sfx.play("ui_click", 0.04)
	CoreGuideOverlay.open(self, 122)


func _notification(what: int) -> void :
	if what == NOTIFICATION_WM_GO_BACK_REQUEST: MobileViewportHelper.handle_main_menu_back(self)


func _on_quit_pressed() -> void :
	get_tree().quit()
