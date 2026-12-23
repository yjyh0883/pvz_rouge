---
name: pvz-zombie-animation
description: >-
  Use when creating, remaking, or fixing 2D zombie spritesheets and animations in
  pvz_rouge, including Method 4C hybrid 8-part foot-locked walk baking, hand-drawn
  skill strips, two-layer weapon grips, PvZ1 armless bone stumps, Zombotany
  plant-head swaps, or debugging floating shoes, open armholes, detached props,
  clipped overhead frames, or foot sliding.
---

# PvZ Zombie Animation Pipeline

Reusable production guide for building PvZ1-style, Android-safe (`<= 4096px`), foot-locked zombie spritesheets in `pvz_rouge`.

**Core principle:** Separate continuous locomotion from high-perspective attacks, then bake everything offline into standard `sheet.png + sheet.json` for `AnimatedSprite2D` (zero `Skeleton2D`/`Bone2D`/`Polygon2D` runtime cost).

## Choose the Right Pipeline

| Scenario | Pipeline | Output |
|---|---|---|
| Custom / DLC / Canal zombie (`walk` + `eat` + skill + `walk_armless`) | **Pipeline A — Method 4C Hybrid** (8-part pure `Node2D`/`Sprite2D` `skew` lock baked to 16f walk + 8f hand-drawn strips) | `sheet.png` (<=4096px wide) + `sheet.json` (+ optional tall-skill sheet) |
| Classic `basic` body with swapped plant head (`peashooter_zombie`, `wallnut_zombie`, etc.) | **Pipeline B — Zombotany Composite** (`tools/bake_zombotany_sheets.py`) | `sheet.png` (24f `walk`, 20f `eat`, `*_armless`, optional `*_dmg1/2`) |
| Adding `.tres`/`.tscn`/gameplay hooks after art is approved | Pair with **`pvz-content-authoring`** Skill | `.tres`, `.tscn`, trait helper (`<= 300` lines) |

---

## Pipeline A — Method 4C Hybrid Workflow

1. **Generate 4 style-locked pure `#FFFFFF` sheets** from ONE reference portrait (exact prompt templates in [references/method4c-rig-math.md](./references/method4c-rig-math.md)):
   - `eat_8f` (8×1 horizontal strip)
   - `<skill>_8f` (8×1 horizontal strip, e.g. `net_smash`, `harpoon_thrust`)
   - **Card A (Upper 4 Parts)**: `head` (whole head + hat), `body_upper` (**MUST have sealed shoulders, NO hollow armhole**), `front_arm`, `rear_arm`
   - **Card B (Lower 4 Parts)**: `hips_lower` (shorts/coat hem), `front_leg_boot` (**whole leg wearing boot**), `rear_leg_boot` (**whole darker leg wearing boot**), optional `weapon/prop`
2. **Cut out & prepare derived parts** using `python` with [scripts/zombie_rig_tools.py](./scripts/zombie_rig_tools.py):
   - Cut white background + 1-pass anti-halo feather (`remove_white_bg`), extract components (`extract_components`).
   - Darken far-side limbs (`0.78×–0.80×`) for depth separation.
   - Generate `front_arm_stump.png` via `build_arm_stump()` for authentic PvZ1 `walk_armless` (torn sleeve + dark cavity + 4× double-knobby ivory bone).
   - For weapon-holding zombies (spear/harpoon/pole): trim open hands below wrist rope, generate two-layer `fist_back` / `fist_front` via `build_gripping_fists()`, and measure native shaft tilt with `measure_shaft_angle()`.
   - Soften the hard black inner-left shoulder cut edge on `front_arm` & `front_arm_stump` via `soften_inner_shoulder()` (keep `alpha = 255` opaque).
3. **Measure true pixel pivots before writing Godot rig**:
   - Inspect zoomed grid PNGs for: `body_upper` shoulder bulb center, `front_arm` shoulder cap center, `hips_lower` left/right leg openings, each leg's **sole bottom center** AND **native rest-lean angle** (`atan2(thigh_top_x - sole_x, sole_y - thigh_top_y)`).
4. **Bake 16f `walk` + `walk_armless` in Godot D3D12** (pure `Node2D`/`Sprite2D`, `CanvasGroup` root, `SubViewport` with `transparent_bg = true`):
   - **Z-order (strict)**: `RearArm(2)` → `RearLegBoot(3)` → `FrontLegBoot(5)` → `HipsLower(6)` → `BodyUpper(7)` → `FistBack(7)` → `Weapon(8)` → `FrontArmSlot(9)` → `FistFront(10)` → `Head(11)`.
   - **Sole-locked `skew` formula** (stance `p < 0.5`, swing `p >= 0.5`):
     ```gdscript
     var tgt_lean := atan2(hip_w.x - foot_x, dy)
     var skew_rad := clampf(tgt_lean - rot_rad - deg_to_rad(rest_lean_deg), deg_to_rad(-24.0), deg_to_rad(24.0))
     ```
   - **Stride matching speed** (16f @ 12 FPS = `1.333s`, `scale = 0.78`, `220px` rig vs `134px` sheet):
     `STRIDE_HALF = (speed * 1.3333 / (0.78 * 134.0 / 220.0)) / 4.0`
     (`22 px/s → 15.5 px`, `24 px/s → 16.8 px`).
   - **Staggered follow-through**: Hip `0f` → Torso `1f` (`BodyUpper` only ±2.5% squash, never squash `Head`) → Head & Arms `2f` → Skirt/Shorts `2.5f` → Back prop/net `3.5f`.
5. **Compose sheet & mandatory 4-item review gate** (do NOT overwrite `assets/zombies/<id>/` until approved):
   1. **Parts overview** (grass/checkerboard split, verify clean cutout, zero white holes, intact eyes/props).
   2. **`rest_pose` vs `eat f0` 50% ghost overlay** (height/hat/body parity ≤ 3%).
   3. **2× zoomed seam sheet** (shoulders, weapon grips, boots/shorts, `walk_armless` bone stump across `f00/f04/f08/f12`).
   4. **Treadmill GIF + transition demo GIF** (`walk → eat → skill → walk`).

---

## Pipeline B — Zombotany Composite Workflow

Use `python tools/bake_zombotany_sheets.py` when pairing classic `assets/zombies/basic/sheet.png` (24f `walk`, 20f `eat`, 24f `walk_armless`, 20f `eat_armless`) with plant heads from `assets/plants/`.
- Detect per-frame landmarks: **eyes (`ex, ey`), red tie (`tx, ty`), brown shoulder peak (`sx, sy`)**.
- Compute diagonal collar line from tie front up-right to shoulder peak; erase only above it (preserves brown shoulder curve, tie, shirt, and raised hands).
- Draw a 3× supersampled stem/neck behind the collar lapel so heads emerge organically from the shirt (never floating over the tie).
- For armored heads (`wallnut_zombie`), bake `walk_dmg1/2` and `eat_dmg1/2` into rows 4–7 and save `*_dmg1/2/broken.png` under `assets/zombies/parts/`.

---

## Integration Checklist (`pvz_rouge` Hard Rules)

1. **Android 4096px limit & `180px` walk height**:
   - Keep `sheet.png` width `<= 4096` (`16 × 240 = 3840`).
   - If an existing test asserts `walk` frame height `== 180` (e.g. canal zombies in `test_runner.gd`) while a skill frame rises taller (e.g. `198px`), put the skill in a dedicated `<skill>_sheet.png` padded to match the **exact center-to-foot offset** (`walk`: `cell_h=180, cy=90, foot=174 → +84`; `skill`: `cell_h=252, cy=126, foot=210 → +84` → `0.00px` foot jump).
2. **`ZombieVisualAssets._load_sheet_frames()`** supports optional per-animation `"sheet"`, `"cell_w"`, `"cell_h"` in `sheet.json`.
3. **Add skill names** (e.g. `"net_cast"`, `"net_smash"`, `"harpoon_thrust"`) to `TRANSIENT_ANIMS` in `scripts/zombies/zombie_damage_visuals.gd` so hit reactions don't interrupt attacks.
4. **Disable double procedural wobble** in `scripts/zombies/zombie_mechanic_anim_helper.gd` for 16f baked-lock walks and sync `speed_scale` to exact world speed (`22 px/s → 12 FPS`).
5. **Respect `<= 300` lines/script**: trigger transient actions via `ZombieMechanicAnimHelper.play_transient_anim()` / `tick_transient_anim()`.
6. **Verify**: run `powershell -ExecutionPolicy Bypass -File .agents/skills/godot-headless-qa/scripts/qa_check.ps1` (do not use `-SkipImport` after adding assets).

---

## Common Mistakes & Fixes

| Symptom | Root Cause | Fix |
|---|---|---|
| Empty boot hole / leg behind shoe ("鞋子没穿在脚上") | Separate boot PNG drawn over leg | Use unified `*_leg_boot` sprites (or split legacy boot along front cuff lip: `boot_back → leg → boot_front` as **siblings** of `leg`, never non-uniformly scaled child) |
| Thigh bulb bulges out back of shorts under `skew` | `skew` omitted leg's native rest-lean angle | Subtract `rest_lean_deg = atan2(thigh_top_x - sole_x, sole_y - thigh_top_y)` |
| Bare dark armhole exposed during swing | `FrontArmSlot` offset above shoulder oval / hollow torso | Prompt sealed-shoulder `body_upper`; map slot from measured shoulder bulb px; soften inner-left cut edge (`alpha=255`) |
| Weapon floats / open hand | Open splayed hand sprite, wrong shaft tilt, uncoupled prop | Measure shaft tilt (`measure_shaft_angle`); lock prop to `r_grip`; wrap two-layer `fist_back` + `fist_front` rotated to `shaft_ang` |
| Armless zombie shows empty shoulder hole | `FrontArmSlot.visible = false` with no stump | Show `front_arm_stump.png` (`build_arm_stump`) swinging in sync |
| Zombotany head hovers / flat jacket cut | Anchored to red tie + horizontal erase | Track eye + tie + shoulder peak; diagonal erase + collar stem bridge |
| Overhead skill clipped or zombie shrinks | Crammed into `180px` cell height | Split into taller `<skill>_sheet.png` with identical center-to-foot offset |
| Plant head covers chin / arm blocks neck | Wrong Z-order | Keep `Head` strictly above `FrontArm` (`z=11 > z=9`) |

## Supporting Files

- Math formulas, prompt templates & Godot rig blueprint: [references/method4c-rig-math.md](./references/method4c-rig-math.md)
- Reusable Python + Pillow helper library: [scripts/zombie_rig_tools.py](./scripts/zombie_rig_tools.py)
