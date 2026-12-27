extends RefCounted
class_name GardenDeathSuite

const METHOD4C_GARDEN_IDS: Array[String] = [
	"garden_tanghulu",
	"garden_taiji",
	"garden_face_changer",
	"garden_fire_breather",
	"garden_stilt_walker",
]
const ALL_GARDEN_IDS: Array[String] = [
	"garden_tanghulu",
	"garden_taiji",
	"garden_face_changer",
	"garden_fire_breather",
	"garden_stilt_walker",
	"garden_official",
	"garden_lantern",
]


static func _ok(r: Node, cond: bool, title: String, extra: String = "") -> void:
	r.call("_ok", cond, title, extra)


static func run(r: Node) -> void:
	print("\n--- [Suite GardenDeath] 中华园林僵尸掉头前倒死亡回归验收 ---")
	var basic_df: SpriteFrames = ZombieVisualAssets.get_death_frames("basic")
	var art_errs: Array[String] = []
	for zid: String in ALL_GARDEN_IDS:
		var df: SpriteFrames = ZombieVisualAssets.get_death_frames(zid)
		var lay: Dictionary = ZombieVisualAssets.get_sprite_layout(zid)
		var head_part: String = str(lay.get("head_part", ""))
		if zid in ZombieDlcCatalog.SKIP_LOST_HEAD:
			art_errs.append("%s:in_SKIP_LOST_HEAD" % zid)
		if head_part == "" or not ResourceLoader.exists("res://assets/zombies/parts/" + head_part):
			art_errs.append("%s:missing_head_part(%s)" % [zid, head_part])
		if not df.has_animation("lost_head_walk") or not df.has_animation("lost_head_eat") or not df.has_animation("die"):
			art_errs.append("%s:missing_anim" % zid)
		elif df.get_animation_loop("die"):
			art_errs.append("%s:die_loops" % zid)
		elif df.get_frame_texture("die", 0) == basic_df.get_frame_texture("die", 0):
			art_errs.append("%s:fallback_basic_die" % zid)
		if df.has_animation("boom_die"):
			art_errs.append("%s:has_boom_die" % zid)
		if zid in METHOD4C_GARDEN_IDS:
			if df.get_frame_count("lost_head_walk") != 8 or df.get_frame_count("lost_head_eat") != 8 or df.get_frame_count("die") != 12:
				art_errs.append("%s:bad_counts(%d/%d/%d)" % [zid, df.get_frame_count("lost_head_walk"), df.get_frame_count("lost_head_eat"), df.get_frame_count("die")])
	_ok(r, art_errs.is_empty(), "GDEATH-1: 7只中华园林僵尸具备专属掉头件、残肢摇晃与前倒die帧且不回退普通僵尸", str(art_errs))

	RunData.start_brain_run("ocd", ["wallnut", "peashooter"], "day_frontyard", "normal", 99127)
	var gm: GameManager = await r.call("_spawn_game") as GameManager
	if gm == null:
		return
	gm.zombie_spawner.set_process(false)
	gm.wave_director.set_process(false)

	var rt_errs: Array[String] = []
	for i: int in range(METHOD4C_GARDEN_IDS.size()):
		var zid: String = METHOD4C_GARDEN_IDS[i]
		var lay: Dictionary = ZombieVisualAssets.get_sprite_layout(zid)
		var head_tex: Texture2D = load("res://assets/zombies/parts/" + str(lay["head_part"])) as Texture2D
		var before_ids: Dictionary = {}
		for n: Node in gm.get_children():
			before_ids[n.get_instance_id()] = true
		var zs: Array = DebugActions.spawn_zombie_at(gm, Vector2(820.0, gm.grid_manager.grid_to_world(i, 0).y), i, zid)
		if zs.is_empty():
			rt_errs.append("%s:spawn_failed" % zid)
			continue
		var z: ZombieBase = zs[0] as ZombieBase
		z.set_process(false)
		z.die()
		var corpse: AnimatedSprite2D = null
		var head_debris: Node2D = null
		for n: Node in gm.get_children():
			if before_ids.has(n.get_instance_id()):
				continue
			if n is AnimatedSprite2D:
				var asp: AnimatedSprite2D = n as AnimatedSprite2D
				if asp.sprite_frames != null and asp.sprite_frames.has_animation("lost_head_walk") and asp.sprite_frames.has_animation("die"):
					corpse = asp
			elif n is Node2D and n.get("tex") == head_tex:
				head_debris = n as Node2D
		if corpse == null or corpse.animation != "lost_head_walk":
			rt_errs.append("%s:no_lost_head_corpse" % zid)
		if head_debris == null:
			rt_errs.append("%s:no_head_debris" % zid)
		if corpse != null:
			corpse.call("_process", 0.42)
			if corpse.animation != "die":
				rt_errs.append("%s:no_die_transition(%s)" % [zid, str(corpse.animation)])
			corpse.animation_finished.emit()
			corpse.call("_process", 0.70)
			if not corpse.is_queued_for_deletion():
				rt_errs.append("%s:corpse_not_cleaned" % zid)
		if head_debris != null and is_instance_valid(head_debris):
			head_debris.queue_free()
		await gm.get_tree().process_frame
	_ok(r, rt_errs.is_empty(), "GDEATH-2: 5只重制园林僵尸死亡时先掉头、残肢摇晃、前倒并自动清理", str(rt_errs))
	await r.call("_free_game", gm)
	RunData.reset_run()
