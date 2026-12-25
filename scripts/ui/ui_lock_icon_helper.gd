extends RefCounted
class_name UiLockIconHelper



const LOCK_TEX_PATH: = "res://assets/ui/store/lock.png"
const DEFAULT_TINT: = Color(1.0, 0.94, 0.78, 0.96)


static func make_lock_icon(icon_size: float = 16.0, tint: Color = DEFAULT_TINT) -> TextureRect:
	var eff_sz: float = maxf(icon_size, 20.0) if PlatformProfile.is_touch_ui() else icon_size
	var ic: = TextureRect.new()
	ic.name = "LockIcon"
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.custom_minimum_size = Vector2(eff_sz, eff_sz)
	ic.texture = VisualAssets.get_texture(LOCK_TEX_PATH)
	ic.size = Vector2(eff_sz, eff_sz)
	ic.modulate = tint
	return ic


static func set_node_lock_icon(parent: Control, locked: bool, pos: Vector2, icon_size: float = 16.0, tint: Color = DEFAULT_TINT) -> TextureRect:
	if parent == null:
		return null
	var existing: = parent.get_node_or_null("LockIcon") as TextureRect
	if not locked:
		if existing != null:
			existing.visible = false
		return existing
	if existing == null:
		existing = make_lock_icon(icon_size, tint)
		parent.add_child(existing)
	existing.visible = true
	existing.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	existing.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	existing.custom_minimum_size = Vector2(icon_size, icon_size)
	existing.position = pos
	existing.size = Vector2(icon_size, icon_size)
	existing.modulate = tint
	return existing


static func tighten_button_margins(btn: Button, pad_x: int = 6, pad_y: int = 4) -> void :
	if btn == null:
		return
	for st: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		if not btn.has_theme_stylebox_override(st):
			continue
		var sb: = btn.get_theme_stylebox(st)
		if sb != null:
			var dup: = sb.duplicate() as StyleBox
			dup.content_margin_left = pad_x
			dup.content_margin_right = pad_x
			dup.content_margin_top = pad_y
			dup.content_margin_bottom = pad_y
			btn.add_theme_stylebox_override(st, dup)


static func apply_button_lock_icon(btn: Button, max_width: int = 20, tip: String = "") -> void :
	if btn == null:
		return
	btn.text = ""
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	VisualAssets.apply_button_icon(btn, LOCK_TEX_PATH, max_width)
	if tip != "":
		btn.tooltip_text = tip


static func clear_button_lock_icon(btn: Button) -> void :
	if btn == null:
		return
	btn.icon = null
