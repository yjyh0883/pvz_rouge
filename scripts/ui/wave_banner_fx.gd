extends RefCounted
class_name WaveBannerFX

## 原版 PvZ 一大波僵尸来袭 / 最后一波旗帜横幅特效（无 Autoload 直接引用）

const HUGE_BANNER_PATH := "res://assets/ui/huge_wave_banner.png"
const FINAL_BANNER_PATH := "res://assets/ui/final_wave_banner.png"
const FLAG_ICON_PATH := "res://assets/ui/flag_wave_icon.png"


static func _load_tex(path: String) -> Texture2D:
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


static func show_banner(parent: Node, kind: String = "huge") -> Control:
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return null
	var old := parent.get_node_or_null("PvzWaveBanner")
	if old != null and is_instance_valid(old):
		parent.remove_child(old)
		old.queue_free()

	var is_final := (kind == "final")
	var banner_tex := _load_tex(FINAL_BANNER_PATH if is_final else HUGE_BANNER_PATH)
	var flag_tex := _load_tex(FLAG_ICON_PATH)

	var box := Control.new()
	box.name = "PvzWaveBanner"
	box.position = Vector2(290.0, 286.0)
	box.size = Vector2(700.0, 128.0)
	box.pivot_offset = box.size * 0.5
	box.z_index = 85
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var backdrop := Panel.new()
	backdrop.position = Vector2(10.0, 14.0)
	backdrop.size = Vector2(680.0, 100.0)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.03, 0.02, 0.42)
	sb.border_color = Color(0.85, 0.22, 0.16, 0.55)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(22)
	backdrop.add_theme_stylebox_override("panel", sb)
	box.add_child(backdrop)

	var flag_w := 68.0
	var b_size := Vector2(360.0, 96.0) if is_final else Vector2(510.0, 56.0)
	var total_w := flag_w + 14.0 + b_size.x
	var start_x := (box.size.x - total_w) * 0.5

	var flag_rect := TextureRect.new()
	flag_rect.name = "WaveFlagIcon"
	flag_rect.texture = flag_tex
	flag_rect.position = Vector2(start_x, (box.size.y - 96.0) * 0.5)
	flag_rect.size = Vector2(flag_w, 96.0)
	flag_rect.pivot_offset = Vector2(10.0, 90.0)
	flag_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	flag_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	flag_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(flag_rect)

	var banner_rect := TextureRect.new()
	banner_rect.name = "WaveBannerTex"
	banner_rect.texture = banner_tex
	banner_rect.position = Vector2(start_x + flag_w + 14.0, (box.size.y - b_size.y) * 0.5)
	banner_rect.size = b_size
	banner_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	banner_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	banner_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(banner_rect)

	parent.add_child(box)

	var wave_tw := flag_rect.create_tween().set_loops(5)
	wave_tw.set_ignore_time_scale(true)
	wave_tw.tween_property(flag_rect, "rotation", -0.15, 0.22).set_trans(Tween.TRANS_SINE)
	wave_tw.tween_property(flag_rect, "rotation", 0.12, 0.22).set_trans(Tween.TRANS_SINE)

	box.scale = Vector2(0.35, 0.35)
	box.modulate.a = 0.0
	var tw := box.create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(box, "modulate:a", 1.0, 0.16)
	tw.parallel().tween_property(box, "scale", Vector2(1.08, 1.08), 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(box, "scale", Vector2.ONE, 0.10)
	tw.tween_interval(1.90)
	tw.tween_property(box, "modulate:a", 0.0, 0.42)
	tw.tween_callback(box.queue_free)
	return box
