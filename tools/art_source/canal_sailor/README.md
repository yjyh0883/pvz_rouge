# Canal Sailor V3 art source

The complete isolated anchor uses the same generated layer in all 72 intact prop poses. Body cutouts preserve the original left-facing sailor reference, with local cleanup where parts were occluded. Both hands bind the prop to the same grip point. Existing authored death frames under the game asset folder are intentionally unchanged.

Requirements: Python 3.10+ and Pillow. Rebuild the two atlases and metadata to a scratch folder and inspect them:

    python tools/art_source/canal_sailor/build_runtime.py tmp/work_previews/canal_sailor_rebuild
    python tools/art_source/canal_sailor/build_fx_parts.py tmp/work_previews/canal_sailor_rebuild/parts

Copy only sheet.png, anchor_actions_sheet.png and sheet.json to assets/zombies/canal_sailor/, and the five named PNGs from parts/ to assets/zombies/parts/ after review. anchor_qa.json verifies the intact prop in a padded buffer before compositing, not just the final occupied cell. The normal frame 250x180 at y174 and action frame 304x244 at y206 both place the soles 84 pixels from their cell center. The action sheet is used via per-animation sheet/cell dimensions. No Godot imported caches belong in this directory.
