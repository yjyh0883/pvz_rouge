extends RefCounted
class_name AlmanacLayoutHelper

## 图鉴共享安全区自适应几何计算与视口尺寸监听（零 Autoload 静态引用）
## - 分别读取左/右/上/下 4 向安全边距，彻底消除宽屏黑边与二次居中偏移
## - 预留固定滑轨宽度，筛选切换时不导致卡片列跳动

const SCROLLBAR_RESERVE := 14.0


static func compute_book_rect(owner: Node = null, vp_size_override: Vector2 = Vector2.ZERO) -> Rect2:
	var vp: Viewport = owner.get_viewport() if (owner != null and is_instance_valid(owner)) else null
	var vsz := vp_size_override if (vp_size_override.x > 1.0 and vp_size_override.y > 1.0) else (vp.get_visible_rect().size if vp != null else Vector2(1280.0, 720.0))
	var sm := PlatformProfile.get_safe_margins_viewport(vp)
	var sl := float(sm.get("left", 0.0))
	var st := float(sm.get("top", 0.0))
	var sr := float(sm.get("right", 0.0))
	var sb := float(sm.get("bottom", 0.0))
	var safe_w := maxf(800.0, vsz.x - sl - sr)
	var safe_h := maxf(540.0, vsz.y - st - sb)
	var bw := 0.0
	var bh := 0.0
	if PlatformProfile.is_mobile():
		bw = maxf(minf(safe_w - 28.0, 1540.0), minf(safe_w, 960.0))
		bh = clampf(safe_h - 24.0, 560.0, 704.0)
	else:
		bw = clampf(safe_w - 56.0, 1152.0, 1224.0)
		bh = clampf(safe_h - 32.0, 640.0, 688.0)
	var ox := roundf(sl + (safe_w - bw) * 0.5)
	var oy := roundf(st + (safe_h - bh) * 0.5)
	return Rect2(Vector2(ox, oy), Vector2(roundf(bw), roundf(bh)))


static func compute_shell_rects(book_size: Vector2, right_ratio: float, is_mobile: bool) -> Dictionary:
	var pad := 18.0
	var top_h := 56.0
	var fbar_h := 44.0 if is_mobile else 38.0
	var foot_h := 14.0
	var gap := 14.0
	var inner_w := book_size.x - pad * 2.0
	var right_w := floorf(inner_w * right_ratio)
	var left_w := inner_w - right_w - gap
	var body_y := top_h + 6.0
	var body_h := book_size.y - body_y - foot_h
	var left_bg_rect := Rect2(Vector2(pad, body_y + fbar_h + 6.0), Vector2(left_w, body_h - fbar_h - 6.0))
	var scroll_rect := Rect2(Vector2(10.0, 10.0), Vector2(left_bg_rect.size.x - 20.0, left_bg_rect.size.y - 20.0))
	var right_bg_rect := Rect2(Vector2(pad + left_w + gap, body_y), Vector2(right_w, body_h))
	return {
		"fbar_rect": Rect2(Vector2(pad, body_y), Vector2(left_w, fbar_h)),
		"left_bg_rect": left_bg_rect,
		"scroll_rect": scroll_rect,
		"right_bg_rect": right_bg_rect,
		"body_y": body_y,
	}


static func compute_grid_metrics(scroll_w: float, is_mobile: bool, card_h_mob: float = 130.0, card_h_pc: float = 124.0, h_sep: float = 8.0, min_card_w: float = 126.0) -> Dictionary:
	var avail_w := maxf(240.0, scroll_w - SCROLLBAR_RESERVE)
	var cols := 3
	if avail_w >= min_card_w * 5.0 + h_sep * 4.0:
		cols = 5
	elif avail_w >= min_card_w * 4.0 + h_sep * 3.0:
		cols = 4
	var card_w := floorf((avail_w - h_sep * float(cols - 1)) / float(cols))
	var bump := 18.0 if (is_mobile and DisplayAdaptService.get_font_preset() == "xlarge") else 0.0
	var card_h := (card_h_mob + bump) if is_mobile else card_h_pc
	return {
		"cols": cols,
		"card_w": card_w,
		"card_h": card_h,
	}


static func attach_resize_listener(owner: CanvasLayer, on_resize: Callable) -> void:
	if owner == null or not is_instance_valid(owner):
		return
	if not owner.is_in_group("mvh_font_refresh"):
		owner.add_to_group("mvh_font_refresh")
	var vp := owner.get_viewport()
	if vp == null or bool(owner.get_meta("_alm_resize_bound", false)):
		return
	owner.set_meta("_alm_resize_bound", true)
	var w_owner: WeakRef = weakref(owner)
	vp.size_changed.connect(func() -> void:
		var o := w_owner.get_ref() as CanvasLayer
		if o != null and is_instance_valid(o) and not o.is_queued_for_deletion():
			on_resize.call()
	)
