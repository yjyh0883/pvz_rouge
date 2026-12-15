extends RefCounted
class_name ImitaterVisuals

## 模仿者原版卡片、禁用卡片、立绘与动画帧加载器

const CARD_PATH := "res://assets/cards/card_imitater.png"
const DISABLED_CARD_PATH := "res://assets/cards/card_imitater_disabled.png"
const PORTRAIT_PATH := "res://assets/plants/imitater/frame_00.png"
const FRAMES_DIR := "res://assets/plants/imitater"

static var _frames: SpriteFrames = null


static func get_card_texture() -> Texture2D:
	return VisualAssets.get_texture(CARD_PATH)


static func get_disabled_card_texture() -> Texture2D:
	return VisualAssets.get_texture(DISABLED_CARD_PATH)


static func get_portrait_texture() -> Texture2D:
	return VisualAssets.get_texture(PORTRAIT_PATH)


static func get_sprite_frames() -> SpriteFrames:
	if _frames != null:
		return _frames
	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	VisualAssets._add_dir_frames(sf, "idle", FRAMES_DIR, 12.0, true)
	_frames = sf
	return _frames
