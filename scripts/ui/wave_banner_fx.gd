extends RefCounted
class_name WaveBannerFX

## 原版 PvZ 一大波僵尸来袭 / 最后一波旗帜横幅特效（无 Autoload 直接引用）
## 使用限幅 _process(delta) 驱动，避免加载尖峰帧导致 Tween(ignore_time_scale) 瞬间跳过横幅

const HUGE_BANNER_PATH := "res://assets/ui/huge_wave_banner.png"
const FINAL_BANNER_PATH := "res://assets/ui/final_wave_banner.png"
const FLAG_ICON_PATH := "res://assets/ui/flag_wave_icon.png"


class BannerView extends Control:
	const MAX_DT := 0.05
	const FADE_IN_SEC := 0.16
	const POP_SEC := 0.24
	const SETTLE_SEC := 0.10
	const HOLD_SEC := 1.90
	const FADE_OUT_SEC := 0.42

	var flag_rect: TextureRect = null
	var _t: float = 0.0

	func _process(delta: float) -> void:
		var dt := minf(delta / maxf(0.1, Engine.time_scale), MAX_DT)
		_t += dt
		if is_instance_valid(flag_rect):
			flag_rect.rotation = sin(_t * 14.0) * 0.14 - 0.02
		if _t <= POP_SEC:
			var u := _t / POP_SEC
			var back := 1.0 + 2.70158 * pow(u - 1.0, 3.0) + 1.70158 * pow(u - 1.0, 2.0)
			var sc := lerpf(0.35, 1.08, back)
			scale = Vector2(sc, sc)
			modulate.a = clampf(_t / FADE_IN_SEC, 0.0, 1.0)
		elif _t <= POP_SEC + SETTLE_SEC:
			var u2 := (_t - POP_SEC) / SETTLE_SEC
			var sc2 := lerpf(1.08, 1.0, u2)
			scale = Vector2(sc2, sc2)
			modulate.a = 1.0
		elif _t <= POP_UP_END:
			scale = Vector2.ONE
			modulate.a = 1.0
		else:
			var u3 := (_t - POP_UP_END) / FADE_OUT_SEC
			scale = Vector2.ONE
			modulate.a = maxf(0.0, 1.0 - u3)
			if u3 >= 1.0:
				queue_free()

	const POP_UP_END := POP_SEC + SETTLE_SEC + HOLD_SEC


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

	var vp := parent.get_viewport()
	var vp_sz := vp.get_visible_rect().size if vp != null else Vector2(1280.0, 720.0)
	var box := BannerView.new()
	box.name = "PvzWaveBanner"
	box.size = Vector2(700.0, 128.0)
	box.position = Vector2((vp_sz.x - box.size.x) * 0.5, (vp_sz.y - box.size.y) * 0.5 - 10.0)
	box.pivot_offset = box.size * 0.5
	box.z_index = 96
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.scale = Vector2(0.35, 0.35)
	box.modulate.a = 0.0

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
	box.flag_rect = flag_rect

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
	return box
