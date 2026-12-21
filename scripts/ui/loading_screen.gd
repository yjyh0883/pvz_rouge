extends Control
class_name LoadingScreen



const NEXT_SCENE_PATH: = "res://scenes/main_menu.tscn"
const MIN_DISPLAY_SEC: = 1.45

var _elapsed: float = 0.0
var _progress: float = 0.0
var _loaded_scene: PackedScene = null
var _ready_to_start: bool = false
var _transitioning: bool = false
var _threaded_started: bool = false
var _motes: Array[Dictionary] = []
var _mote_time: float = 0.0
var _mote_layer: Control = null
var _pulse_tween: Tween = null

@onready var logo_rect: TextureRect = $LogoRect
@onready var sun_decor: AnimatedSprite2D = $DecorLayer / SunDecor
@onready var load_bar: LoadingBarWidget = $LoadBar
@onready var start_btn: Button = $StartButton
@onready var status_label: Label = $StatusLabel


func _ready() -> void :
	DisplayAdaptService.apply_to_tree(get_tree())
	MobileViewportHelper.ensure_android_back_policy(get_tree())
	MobileViewportHelper.attach_centered_layout(self)
	var ver_lbl: = get_node_or_null("VersionLabel") as Label
	var app_ver: = str(ProjectSettings.get_setting("application/config/version", "")).strip_edges()
	if ver_lbl != null and app_ver != "":
		ver_lbl.text = "v%s" % app_ver

	_init_ambient_motes()

	if sun_decor != null:
		sun_decor.sprite_frames = VisualAssets.get_sun_frames()
		sun_decor.play("idle")
		var stw: = create_tween().set_loops()
		stw.tween_property(sun_decor, "position:y", 142.0, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		stw.tween_property(sun_decor, "position:y", 126.0, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	if logo_rect != null:
		logo_rect.modulate.a = 0.0
		logo_rect.position.y = -18.0
		var ltw: = create_tween().set_parallel(true)
		ltw.tween_property(logo_rect, "modulate:a", 1.0, 0.36)
		ltw.tween_property(logo_rect, "position:y", 14.0, 0.48).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		ltw.chain().tween_callback( func() -> void :
			if not is_instance_valid(logo_rect):
				return
			var ftw: = create_tween().set_loops()
			ftw.tween_property(logo_rect, "position:y", 20.0, 2.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			ftw.tween_property(logo_rect, "position:y", 12.0, 2.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		)

	if status_label != null:
		FontStyles.apply_title(status_label)

	if start_btn != null:
		start_btn.visible = false
		start_btn.pressed.connect(_enter_main_menu)
		start_btn.mouse_entered.connect(_on_start_hover.bind(true))
		start_btn.mouse_exited.connect(_on_start_hover.bind(false))
		_style_overlay_start_button(start_btn)

	var err: = ResourceLoader.load_threaded_request(NEXT_SCENE_PATH)
	_threaded_started = (err == OK)
	Sfx.bgm("menu")


func _init_ambient_motes() -> void :
	for i in range(22):
		var right_side: = (i % 2 == 1)
		_motes.append({
			"x": (randf_range(680.0, 1260.0) if right_side else randf_range(20.0, 620.0)), 
			"y": randf_range(30.0, 640.0), 
			"r": randf_range(2.0, 4.6), 
			"vx": randf_range(-8.0, 12.0), 
			"vy": randf_range(-12.0, -4.0), 
			"ph": float(i) * 0.63, 
			"col": Color(0.84, 0.62, 1.0, 0.55) if right_side else Color(1.0, 0.92, 0.52, 0.58), 
		})
	var decor: = get_node_or_null("DecorLayer")
	if decor == null:
		return
	var layer: = Control.new()
	layer.name = "AmbientMotes"
	layer.size = Vector2(1280.0, 720.0)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.draw.connect( func() -> void :
		for mt in _motes:
			var pulse: = 0.45 + 0.55 * sin(_mote_time * 2.1 + float(mt["ph"]))
			var p: = Vector2(float(mt["x"]), float(mt["y"]))
			var r: = float(mt["r"])
			var c: Color = mt["col"]
			layer.draw_circle(p, r * 2.0, Color(c.r, c.g, c.b, c.a * 0.25 * pulse))
			layer.draw_circle(p, r, Color(minf(1.0, c.r + 0.12), minf(1.0, c.g + 0.12), minf(1.0, c.b + 0.12), c.a * pulse))
	)
	decor.add_child(layer)
	_mote_layer = layer


func _style_overlay_start_button(btn: Button) -> void :
	var empty: = StyleBoxEmpty.new()
	empty.content_margin_top = 34.0
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		btn.add_theme_stylebox_override(st, empty)
	btn.add_theme_color_override("font_color", Color(1.0, 0.92, 0.44))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 0.84))
	btn.add_theme_color_override("font_pressed_color", Color(0.92, 0.78, 0.28))
	btn.add_theme_color_override("font_outline_color", Color(0.14, 0.07, 0.02))
	btn.add_theme_constant_override("outline_size", 6)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	FontStyles.apply_title(btn)


func _on_start_hover(hovered: bool) -> void :
	if load_bar != null:
		load_bar.set_hovered(hovered)
	if start_btn != null:
		start_btn.pivot_offset = start_btn.size * 0.5
		var tw: = create_tween()
		tw.tween_property(start_btn, "scale", Vector2(1.05, 1.05) if hovered else Vector2.ONE, 0.12)


func _process(delta: float) -> void :
	_mote_time += delta
	for mt in _motes:
		mt["x"] = float(mt["x"]) + float(mt["vx"]) * delta + sin(_mote_time + float(mt["ph"])) * 4.0 * delta
		mt["y"] = float(mt["y"]) + float(mt["vy"]) * delta
		if float(mt["y"]) < -10.0:
			mt["y"] = 680.0
		if float(mt["x"]) < -10.0:
			mt["x"] = 1270.0
		elif float(mt["x"]) > 1290.0:
			mt["x"] = 10.0
	if _mote_layer != null:
		_mote_layer.queue_redraw()

	if _ready_to_start:
		return
	_elapsed += delta
	var raw_p: = 1.0
	if _threaded_started:
		var prog_arr: Array = []
		var st: = ResourceLoader.load_threaded_get_status(NEXT_SCENE_PATH, prog_arr)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			if _loaded_scene == null:
				_loaded_scene = ResourceLoader.load_threaded_get(NEXT_SCENE_PATH) as PackedScene
			raw_p = 1.0
		elif st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			raw_p = float(prog_arr[0]) if not prog_arr.is_empty() else 0.5
		else:
			if _loaded_scene == null:
				_loaded_scene = load(NEXT_SCENE_PATH) as PackedScene
			raw_p = 1.0
	else:
		if _loaded_scene == null:
			_loaded_scene = load(NEXT_SCENE_PATH) as PackedScene
	var time_p: = clampf(_elapsed / MIN_DISPLAY_SEC, 0.0, 1.0)
	_progress = minf(raw_p, time_p)
	if load_bar != null:
		load_bar.set_progress(_progress)
	if status_label != null:
		status_label.text = "载入中…… %d%%" % int(round(_progress * 100.0))
	if raw_p >= 0.999 and time_p >= 1.0 and _loaded_scene != null:
		_finish_loading()


func _finish_loading() -> void :
	_ready_to_start = true
	_progress = 1.0
	if load_bar != null:
		load_bar.set_completed()
	if status_label != null:
		status_label.visible = false
	Sfx.play("loading_flower", 0.02, -3.0)
	if start_btn != null:
		start_btn.visible = true
		start_btn.modulate.a = 0.0
		start_btn.pivot_offset = start_btn.size * 0.5
		start_btn.scale = Vector2(0.9, 0.9)
		var tw: = create_tween().set_parallel(true)
		tw.tween_property(start_btn, "modulate:a", 1.0, 0.22)
		tw.tween_property(start_btn, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.chain().tween_callback( func() -> void :
			if not is_instance_valid(start_btn):
				return
			_pulse_tween = create_tween().set_loops()
			_pulse_tween.tween_property(start_btn, "modulate", Color(1.0, 1.0, 0.88, 1.0), 0.95).set_trans(Tween.TRANS_SINE)
			_pulse_tween.tween_property(start_btn, "modulate", Color(1.0, 0.92, 0.68, 1.0), 0.95).set_trans(Tween.TRANS_SINE)
		)


func _unhandled_input(event: InputEvent) -> void :
	if not _ready_to_start or _transitioning:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kc: = (event as InputEventKey).keycode
		if kc == KEY_ENTER or kc == KEY_KP_ENTER or kc == KEY_SPACE:
			_enter_main_menu()
			get_viewport().set_input_as_handled()


func _enter_main_menu() -> void :
	if _transitioning:
		return
	_transitioning = true
	if _pulse_tween != null and _pulse_tween.is_valid():
		_pulse_tween.kill()
	Sfx.play("button_click", 0.04)
	var fade: = ColorRect.new()
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.color = Color(0.0, 0.0, 0.0, 0.0)
	fade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(fade)
	var tw: = create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.18)
	tw.tween_callback( func() -> void :
		if _loaded_scene != null:
			get_tree().change_scene_to_packed(_loaded_scene)
		else:
			get_tree().change_scene_to_file(NEXT_SCENE_PATH)
	)
