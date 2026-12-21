extends CanvasLayer
class_name StartBannerOverlay

## 原版 PvZ 开局三段提示动画（准备...安放...植物！）

const TEX_READY := "res://assets/ui/start_ready.png"
const TEX_SET := "res://assets/ui/start_set.png"
const TEX_PLANT := "res://assets/ui/start_plant.png"


static func play(host: Node) -> StartBannerOverlay:
	if host == null or not is_instance_valid(host) or not host.is_inside_tree():
		return null
	if DisplayServer.get_name() == "headless":
		return null
	var ov := StartBannerOverlay.new()
	ov.name = "StartBannerOverlay"
	ov.layer = 60
	host.add_child(ov)
	ov.start_sequence()
	return ov


func start_sequence() -> void:
	var root_box := Control.new()
	root_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_box)

	var pic := TextureRect.new()
	pic.name = "StartBannerTex"
	pic.set_anchors_preset(Control.PRESET_CENTER)
	pic.offset_left = -280.0
	pic.offset_top = -110.0
	pic.offset_right = 280.0
	pic.offset_bottom = 90.0
	pic.grow_horizontal = Control.GROW_DIRECTION_BOTH
	pic.grow_vertical = Control.GROW_DIRECTION_BOTH
	pic.custom_minimum_size = Vector2(560.0, 200.0)
	pic.size = Vector2(560.0, 200.0)
	pic.pivot_offset = pic.size * 0.5
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.modulate.a = 0.0
	root_box.add_child(pic)

	var t_ready := load(TEX_READY) as Texture2D if ResourceLoader.exists(TEX_READY) else null
	var t_set := load(TEX_SET) as Texture2D if ResourceLoader.exists(TEX_SET) else null
	var t_plant := load(TEX_PLANT) as Texture2D if ResourceLoader.exists(TEX_PLANT) else null
	if t_ready == null and t_set == null and t_plant == null:
		queue_free()
		return

	Sfx.play("ready_set_plant", 0.0, -1.0)
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	for step in [
		{"tex": t_ready, "hold": 0.36, "sc": Vector2(1.06, 1.06)},
		{"tex": t_set, "hold": 0.36, "sc": Vector2(1.08, 1.08)},
		{"tex": t_plant, "hold": 0.62, "sc": Vector2(1.18, 1.18)},
	]:
		var tx: Texture2D = step["tex"] as Texture2D
		var hold := float(step["hold"])
		var target_sc: Vector2 = step["sc"] as Vector2
		tw.tween_callback(func() -> void:
			if is_instance_valid(pic):
				pic.texture = tx
				pic.scale = Vector2(0.45, 0.45)
				pic.modulate.a = 0.0
		)
		tw.tween_property(pic, "modulate:a", 1.0, 0.10)
		tw.parallel().tween_property(pic, "scale", target_sc, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(pic, "scale", Vector2.ONE, 0.08)
		tw.tween_interval(hold)
	tw.tween_property(pic, "modulate:a", 0.0, 0.18)
	tw.tween_callback(queue_free)
