extends Node2D
class_name VictoryPrizeFX

## 原版 PvZ 战利品掉落拾取与放射圣光居中结算演出（普通战钱袋子 / Boss战黄金奖杯）

const MONEYBAG_TEX := "res://assets/ui/moneybag.png"
const TROPHY_TEX := "res://assets/ui/victory_trophy.png"

var _prize_sprite: Sprite2D = null
var _hint_label: Label = null
var _white_flash: ColorRect = null
var _glow_alpha: float = 0.0
var _glow_pos: Vector2 = Vector2(640.0, 360.0)
var _ray_phase: float = 0.0
var _collected: bool = false
var _done_callback: Callable = Callable()


static func play_and_await(gm: GameManager, world_pos: Vector2, is_boss: bool, is_final: bool) -> void:
	if gm == null or not is_instance_valid(gm) or not gm.is_inside_tree():
		return
	if DisplayServer.get_name() == "headless":
		await gm.get_tree().create_timer(0.05).timeout
		return
	var fx := VictoryPrizeFX.new()
	fx.name = "VictoryPrizeFX"
	fx.z_index = 90
	gm.add_child(fx)
	await fx._run_sequence(world_pos, is_boss, is_final)
	if is_instance_valid(fx):
		fx.queue_free()


func _process(delta: float) -> void:
	if _glow_alpha > 0.01:
		_ray_phase += delta * 1.4
		queue_redraw()


func _draw() -> void:
	if _glow_alpha <= 0.01:
		return
	var center := _glow_pos
	for i in range(12):
		var a0 := _ray_phase + float(i) * (TAU / 12.0)
		var a1 := a0 + 0.14
		var r := 680.0
		var pts := PackedVector2Array([center, center + Vector2(cos(a0), sin(a0)) * r, center + Vector2(cos(a1), sin(a1)) * r])
		draw_colored_polygon(pts, Color(1.0, 0.96, 0.72, 0.24 * _glow_alpha))
	draw_circle(center, 72.0, Color(1.0, 0.95, 0.65, 0.30 * _glow_alpha))


func _run_sequence(world_pos: Vector2, is_boss: bool, is_final: bool) -> void:
	var spawn_p := Vector2(clampf(world_pos.x, 260.0, 1020.0), clampf(world_pos.y, 180.0, 560.0))
	_glow_pos = spawn_p
	var tex_path := TROPHY_TEX if is_boss else MONEYBAG_TEX
	var tex := load(tex_path) as Texture2D if ResourceLoader.exists(tex_path) else null

	_prize_sprite = Sprite2D.new()
	_prize_sprite.texture = tex
	_prize_sprite.position = spawn_p
	_prize_sprite.scale = Vector2(0.55, 0.55)
	_prize_sprite.z_index = 2
	add_child(_prize_sprite)

	var click_btn := Button.new()
	click_btn.flat = true
	click_btn.position = spawn_p - Vector2(64.0, 64.0)
	click_btn.size = Vector2(128.0, 128.0)
	click_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	add_child(click_btn)

	_hint_label = Label.new()
	_hint_label.position = spawn_p + Vector2(-110.0, -78.0)
	_hint_label.size = Vector2(220.0, 26.0)
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.text = "点击拾取首领奖杯！" if is_boss else "点击拾取战利品！"
	_hint_label.add_theme_font_size_override("font_size", 16)
	_hint_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.38))
	_hint_label.add_theme_color_override("font_outline_color", Color(0.12, 0.06, 0.02))
	_hint_label.add_theme_constant_override("outline_size", 4)
	add_child(_hint_label)

	var layer := CanvasLayer.new()
	layer.layer = 110
	add_child(layer)
	_white_flash = ColorRect.new()
	_white_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_white_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_white_flash.color = Color(1.0, 0.98, 0.90, 0.0)
	layer.add_child(_white_flash)

	var drop_tw := create_tween()
	drop_tw.set_ignore_time_scale(true)
	drop_tw.tween_property(_prize_sprite, "position", spawn_p + Vector2(0.0, -46.0), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	drop_tw.parallel().tween_property(_prize_sprite, "scale", Vector2(1.02, 1.02), 0.22).set_trans(Tween.TRANS_BACK)
	drop_tw.tween_property(_prize_sprite, "position", spawn_p, 0.20).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	_glow_alpha = 0.85
	Sfx.play("gold_drop", 0.05, -2.0)

	var picked := [false]
	click_btn.pressed.connect(func() -> void: picked[0] = true)
	var wait_t := 0.0
	while not bool(picked[0]) and wait_t < 1.85:
		if not is_inside_tree():
			return
		await get_tree().process_frame
		wait_t += get_process_delta_time()

	if is_instance_valid(click_btn):
		click_btn.queue_free()
	if is_instance_valid(_hint_label):
		_hint_label.visible = false
	Sfx.play("slot_win", 0.02, -1.0)
	Sfx.jingle("final_victory" if is_final else "victory")

	var fly_tw := create_tween()
	fly_tw.set_ignore_time_scale(true)
	fly_tw.tween_property(_prize_sprite, "position", Vector2(640.0, 340.0), 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	fly_tw.parallel().tween_property(self, "_glow_pos", Vector2(640.0, 340.0), 0.65)
	fly_tw.parallel().tween_property(_prize_sprite, "scale", Vector2(1.65, 1.65), 0.65)
	fly_tw.parallel().tween_property(self, "_glow_alpha", 1.5, 0.65)
	fly_tw.tween_interval(1.15)
	fly_tw.tween_property(_white_flash, "color:a", 0.85, 0.55)
	await fly_tw.finished
