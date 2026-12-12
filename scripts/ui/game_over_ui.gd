extends Control
class_name GameOverUI

## 游戏结束界面
## 展示胜利或失败结果与本局流派/主题/波次战绩

var victory: bool = false

@onready var background: TextureRect = $Background
@onready var dim_overlay: ColorRect = $DimOverlay
@onready var banner_icon: TextureRect = $BannerIcon
@onready var title_label: Label = $TitleLabel
@onready var stats_panel: Panel = $StatsPanel
@onready var stats_label: Label = $StatsPanel/StatsLabel
@onready var restart_button: Button = $RestartButton
@onready var main_menu_button: Button = $MainMenuButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if RunData.last_run_victory:
		victory = true
		RunData.last_run_victory = false
	stats_panel.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style(Color(0.18, 0.12, 0.08, 0.92), Color(0.66, 0.48, 0.20, 1.0)))
	VisualAssets.apply_cta_button_style(restart_button)
	VisualAssets.apply_stone_button_style(main_menu_button)
	VisualAssets.add_hover_pop(restart_button, 1.05)
	VisualAssets.add_hover_pop(main_menu_button, 1.05)

	restart_button.pressed.connect(_on_restart_pressed)
	main_menu_button.pressed.connect(_on_main_menu_pressed)
	_display_results()


func _display_results() -> void:
	if victory:
		background.texture = VisualAssets.get_texture("res://assets/backgrounds/lawn_day.jpg")
		dim_overlay.color = Color(0.06, 0.05, 0.01, 0.42)
		banner_icon.texture = VisualAssets.get_texture("res://assets/ui/icon_trophy.png")
		title_label.text = "★ 胜利！守卫家园成功！★"
		title_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.30))
	else:
		background.texture = VisualAssets.get_texture("res://assets/backgrounds/lawn_night.jpg")
		dim_overlay.color = Color(0.08, 0.02, 0.02, 0.58)
		banner_icon.texture = VisualAssets.get_texture("res://assets/ui/grave.png")
		title_label.text = "僵尸吃掉了你的脑子！"
		title_label.add_theme_color_override("font_color", Color(0.58, 0.96, 0.32))

	var th := DataRegistry.get_theme(RunData.selected_theme_id)
	var hr := DataRegistry.get_hero(RunData.selected_hero_id)
	var d_name := DifficultyConfig.get_tier_name(RunData.difficulty_id)
	stats_label.text = "难度: %s  |  世界: %s  |  流派: %s\n推进层数: 第 %d / %d 层  |  大脑等级: Lv.%d\n击杀僵尸: %d  |  脑细胞经验: %d\n放置植物: %d  |  收集阳光: %d" % [
		d_name, th.display_name if th else "经典草坪", hr.hero_name if hr else "经典园丁",
		RunData.current_wave, RunData.max_waves, RunData.player_level,
		RunData.total_zombies_killed, RunData.total_brain_cells,
		RunData.total_plants_placed, RunData.total_sun_collected
	]


func _on_restart_pressed() -> void:
	get_tree().paused = false
	RunData.reset_run()
	get_tree().change_scene_to_file("res://scenes/hero_select.tscn")
	queue_free()


func _on_main_menu_pressed() -> void:
	get_tree().paused = false
	RunData.reset_run()
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	queue_free()
