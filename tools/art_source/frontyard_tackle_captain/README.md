# Frontyard tackle captain — state binding, 2026-12-24

Uses the pre-existing local captain sheet.png, action_sheet.png and separated arm/helmet textures. The binding adds state-specific frames without using classic football art; source generation method is not independently established here.
Run python bind_variants.py <project-root> to recreate derived state atlases, metadata, and helmet fragments. 302 frames / 42 actions; all atlas dimensions <=4096. The original action sheet is retained; its clipped backwards die strip is no longer referenced. The dedicated death sheet uses the existing bare-head armless stance and a forward fall.
