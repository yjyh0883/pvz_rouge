extends Resource
class_name WorldDLCPackage

## PvZ2 风格「世界扩展包 (World DLC)」清单资源
## 未来新增独立世界时，打包该 .tres 与关联场景/贴图，即可免改代码热插拔挂载

@export var pack_id: String = ""
@export var world_name: String = ""
@export var world_subtitle: String = ""
@export var version: String = "1.0.0"
@export var required_base_version: String = "1.0.0"

## 关联主题 .tres 与专属地图 / 植物 / 僵尸 / 饰品 / 自定义气候机制
@export var theme_resource_path: String = ""
@export var bgm_id: String = ""
@export var boss_bgm_id: String = ""
@export var boss_skill_config_path: String = ""
@export var battle_map_paths: Array[String] = []
@export var extra_plant_paths: Array[String] = []
@export var extra_zombie_paths: Array[String] = []
@export var extra_item_paths: Array[String] = []
@export var custom_env_hazards: Array[Dictionary] = []
