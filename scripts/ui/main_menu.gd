extends Control
class_name MainMenu

## 主菜单
## 游戏入口界面

@onready var logo_rect: TextureRect = $LogoRect
@onready var title_label: Label = $TitleLabel
@onready var subtitle_badge: Panel = $SubtitleBadge
@onready var menu_panel: TextureRect = $MenuPanel
@onready var start_button: Button = $MenuPanel/StartButton
@onready var quit_button: Button = $MenuPanel/QuitButton
@onready var peashooter_decor: AnimatedSprite2D = $DecorLayer/PeashooterDecor
@onready var sunflower_decor: AnimatedSprite2D = $DecorLayer/SunflowerDecor
@onready var basic_zombie_decor: AnimatedSprite2D = $DecorLayer/BasicZombieDecor
@onready var cone_zombie_decor: AnimatedSprite2D = $DecorLayer/ConeZombieDecor
@onready var sun_decor: AnimatedSprite2D = $DecorLayer/SunDecor


func _ready() -> void:
	start_button.pressed.connect(_on_start_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	title_label.text = "植物大战僵尸 · 肉鸽模式"

	_setup_styles()
	_setup_decor_animations()
	_play_intro_animation()


func _setup_styles() -> void:
	subtitle_badge.add_theme_stylebox_override("panel", VisualAssets.make_wood_panel_style())
	VisualAssets.apply_cta_button_style(start_button)
	VisualAssets.apply_stone_button_style(quit_button)
	VisualAssets.add_hover_pop(start_button, 1.06)
	VisualAssets.add_hover_pop(quit_button, 1.05)


func _setup_decor_animations() -> void:
	peashooter_decor.sprite_frames = VisualAssets.get_plant_frames("peashooter")
	peashooter_decor.play("idle")

	sunflower_decor.sprite_frames = VisualAssets.get_plant_frames("sunflower")
	sunflower_decor.play("idle")

	basic_zombie_decor.sprite_frames = VisualAssets.get_zombie_frames("basic")
	basic_zombie_decor.speed_scale = 0.65
	basic_zombie_decor.play("walk")

	cone_zombie_decor.sprite_frames = VisualAssets.get_zombie_frames("cone")
	cone_zombie_decor.speed_scale = 0.55
	cone_zombie_decor.play("walk")

	sun_decor.sprite_frames = VisualAssets.get_sun_frames()
	sun_decor.play("idle")

	var sun_tw := create_tween().set_loops()
	sun_tw.tween_property(sun_decor, "position:y", 158.0, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	sun_tw.tween_property(sun_decor, "position:y", 136.0, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _play_intro_animation() -> void:
	logo_rect.modulate.a = 0.0
	title_label.modulate.a = 0.0
	menu_panel.modulate.a = 0.0

	var tw := create_tween().set_parallel(true)
	tw.tween_property(logo_rect, "modulate:a", 1.0, 0.35)
	tw.tween_property(title_label, "modulate:a", 1.0, 0.45)
	tw.tween_property(menu_panel, "modulate:a", 1.0, 0.45)

	var float_tw := create_tween().set_loops()
	float_tw.tween_property(title_label, "position:y", 123.0, 1.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	float_tw.tween_property(title_label, "position:y", 116.0, 1.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _on_start_pressed() -> void:
	"""进入流派与主题选择界面"""
	RunData.reset_run()
	get_tree().change_scene_to_file("res://scenes/hero_select.tscn")


func _on_quit_pressed() -> void:
	get_tree().quit()
