extends RefCounted
class_name IZombieCardAssets




const CARDS_DIR: = "res://assets/cards/zombies/"
const CARD_REGION_ENABLED: = Rect2(0.0, 0.0, 100.0, 60.0)
const CARD_REGION_DISABLED: = Rect2(0.0, 60.0, 100.0, 60.0)

const KNOWN_IDS: Array[String] = [
	"imp", "basic", "cone", "polevault", "screendoor", "bucket", 
	"digger", "ladder", "football", "balloon", "jackinthebox", "dancing", 
	"backup_dancer", "flag", "newspaper", "pogo", "catapult", "zomboni", 
	"gargantuar", "dolphin_rider", "bobsled", "yeti_treasure", 
]

static var _atlas_cache: Dictionary = {}


static func has_card_art(zombie_id: String) -> bool:
	return ResourceLoader.exists(CARDS_DIR + zombie_id + ".png")


static func get_strip_path(zombie_id: String) -> String:
	return CARDS_DIR + zombie_id + ".png"


static func get_card_texture(zombie_id: String, enabled: bool = true) -> Texture2D:
	if IZombieLabCatalog.is_fusion_id(zombie_id): zombie_id = IZombieLabCatalog.get_template_id(zombie_id)
	var key: = "%s:%s" % [zombie_id, "on" if enabled else "off"]
	if _atlas_cache.has(key):
		return _atlas_cache[key] as Texture2D
	var path: = get_strip_path(zombie_id)
	if not ResourceLoader.exists(path):
		return null
	var sheet: = load(path) as Texture2D
	if sheet == null:
		return null
	var at: = AtlasTexture.new()
	at.atlas = sheet
	at.region = CARD_REGION_ENABLED if enabled else CARD_REGION_DISABLED
	at.filter_clip = true
	_atlas_cache[key] = at
	return at


static func get_all_known_ids() -> Array[String]:
	return KNOWN_IDS.duplicate()


static func clear_cache() -> void :
	_atlas_cache.clear()
