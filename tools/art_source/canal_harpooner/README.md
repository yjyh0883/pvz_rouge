# Canal Harpooner V2
Approved source. Editable RGBA cutouts are in parts/. The original attack row is preserved in old_sheet.png. The source art and companion build_preview.py reproduce the original review; build_runtime.py uses the prepared pieces without overwriting edits. Both use Pillow, without Godot runtime rigging.

From the repository root, recreate assets in a staging directory:
    python -B tools/art_source/canal_harpooner/build_runtime.py tmp/work_previews/canal_harpooner_v2_review/runtime_build

Copy sheet.png and sheet.json to assets/zombies/canal_harpooner/, and canal_harpooner_arm.png and canal_harpooner_head.png to assets/zombies/parts/. Keep existing die/ frames unchanged. This version uses 216x180 cells on a 3456x1080 atlas, the 174 px opaque sole line, and original runtime position/scale. Each of the walk/walk_armless rows contains 16 frames at 12 FPS; eat/eat_armless and harpoon_thrust/harpoon_thrust_armless each contain 8 frames at 10 FPS. The thrust is non-looping, release on F03.
