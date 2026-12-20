extends RefCounted
class_name TravelMigrationService

## 旅行无尽模式世界迁移结算（抵达奖励、泳池中路花盆转睡莲与强迫症宽限，零 Autoload 静态引用）


static func apply_migration(rd: Node, target_scene_id: String, dr: Node) -> Dictionary:
	if rd == null:
		return {}
	var st := TravelRunService.get_state(rd)
	var scene := TravelSceneCatalog.get_scene(target_scene_id)
	var sid := str(scene["id"])
	st["scene_id"] = sid
	st["pending_migration"] = false
	var summary := {
		"scene_id": sid,
		"repaired_mower": false,
		"brain_cells": 0,
		"granted_lily": false,
		"converted_pots": 0,
		"ocd_grace": false,
	}

	if sid == "frost_tundra":
		var mowers: Variant = rd.get("damaged_mower_rows")
		if mowers is Array and not (mowers as Array).is_empty():
			(mowers as Array).remove_at(0)
			summary["repaired_mower"] = true
	elif sid == "thunder_garden":
		rd.call("add_brain_cells", 120)
		summary["brain_cells"] = 120
	elif sid in ["pool_canal", "moonlit_pool"]:
		var lpd := dr.call("get_plant", "lily_pad") as PlantData if dr != null else null
		if lpd != null and int(rd.call("find_plant_slot", "lily_pad")) < 0 and not BrainTraitService.is_plant_banned(rd, lpd):
			rd.call("add_plant_card", "lily_pad", 1, true)
			summary["granted_lily"] = true
		var raw_snap: Variant = st.get("board_snapshot", [])
		if raw_snap is Array:
			var snap := raw_snap as Array
			var converted := 0
			for i in range(snap.size()):
				if converted >= 3:
					break
				if snap[i] is Dictionary:
					var d := (snap[i] as Dictionary).duplicate(true)
					if int(d.get("row", -1)) == 2 and str(d.get("plant_id", "")) == "flower_pot":
						d["plant_id"] = "lily_pad"
						d["slot"] = "carrier"
						d["state"] = {}
						snap[i] = d
						converted += 1
			st["board_snapshot"] = snap
			summary["converted_pots"] = converted

	if BrainTraitService.get_active_brain_id(rd) == "ocd":
		st["ocd_relocate_grace"] = true
		summary["ocd_grace"] = true

	TravelRunService.set_state(rd, st)
	return summary
