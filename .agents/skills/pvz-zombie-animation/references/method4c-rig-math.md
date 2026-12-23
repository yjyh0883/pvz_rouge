# Method 4C Rig Math, Prompts & Dual-Sheet Specs

Detailed reference companion for `pvz-zombie-animation`.

## 1. AI Generation Prompt Templates (Pure `#FFFFFF` Background)

Always pass the zombie's master portrait (e.g. `tmp/素材合集/gemini/inbox/canal_zombies/<id>.png`) as the strict style/palette/proportion reference.

### Sheet 1: `eat_8f` (8×1 Horizontal Strip)
- Pure solid `#FFFFFF` background, NO grid/borders/text/ground shadow.
- EXACTLY 8 non-overlapping frames in 1 horizontal row with generous white gaps, all facing LEFT, identical height/head/prop scale & foot baseline.
- Beats: `f0` neutral hunch → `f1` lean back jaw open → `f2` lunge bite → `f3` clamp shut → `f4` pull back slight variation → `f5` second chomp → `f6` clamp forward → `f7` settle to `f0`.

### Sheet 2: `<skill>_8f` (8×1 Horizontal Strip)
- Same strict white background, spacing, left-facing, constant scale.
- Beats: `f0` ready crouch → `f1–f2` anticipation coil/windup (glint/flash) → `f3` explosive lunge/throw (crisp cyan/white motion lines) → `f4–f5` impact follow-through (tiny spark/splash) → `f6` recoil/pull-back → `f7` settle to `f0`.

### Sheet 3: Card A — Upper 4 Parts
Single horizontal row, huge white margins, NO labels/borders/overlap:
1. `head`: Complete zombie head WITH hat/helmet/hair wisps, clean neck base.
2. `body_upper`: Upper torso ONLY. **Explicitly require BOTH shoulders completely SEALED/CLOSED in solid fabric — NO empty dark armhole, NO hollow cutout hole, NO arms/head/legs.**
3. `front_arm`: Near-side single arm with rounded shoulder cap at top (for weapon zombies, empty loose grip or cropped later for `fist_back`/`fist_front`).
4. `rear_arm`: Far-side single arm, slightly darker shaded.

### Sheet 4: Card B — Lower 4 Parts
Single horizontal row, huge white margins, flat boot soles parallel to bottom edge:
1. `hips_lower`: Waistband/shorts/coat skirt hem ONLY (covers upper thigh tops).
2. `front_leg_boot`: **ONE unified near-side leg ALREADY WEARING the boot/shoe** — DO NOT separate boot from leg.
3. `rear_leg_boot`: **ONE unified far-side darker leg ALREADY WEARING the boot/shoe** — DO NOT separate boot from leg.
4. `prop` (optional): Back sack / fishing net / standalone straight weapon pointing LEFT (NO hands holding it).

---

## 2. Exact Pivot & Angle Measurements

Before writing the Godot bake script, inspect 1×/2× grid overlays on each PNG:

| Part | Required Measured Coordinates (image pixels) |
|---|---|
| `head` | Neck base center (inside shirt collar) |
| `body_upper` | Waist belt pivot, **sealed shoulder bulb center** (maps to `FrontArmSlot.position` in `_torso` space: `slot = body_pos + (bulb_px - body_piv_px) * BODY_SC`) |
| `hips_lower` | Top waistband center, left/right pant-leg socket centers |
| `front_arm` / `rear_arm` | Shoulder cap center, wrist-rope center (where gripping fist connects) |
| `front_leg_boot` / `rear_leg_boot` | Flat **sole bottom center**, thigh top center → `rest_lean_deg = atan2(thigh_top_x - sole_x, sole_y - thigh_top_y)` |
| `weapon` | Grip point behind ferrule/collar + `shaft_deg = measure_shaft_angle(img, x0, x1)` |

---

## 3. Godot 4C Sole-Locked `skew` & Two-Hand Grip Equations

### Leg Solver (No Ankle Joint Needed)
```gdscript
func _solve_leg_skew(leg: Sprite2D, hip_off: Vector2, rest_lean_deg: float, u: float, phase_off: float, hip_pos: Vector2, stance_cx: float) -> void:
	var p := fposmod(u + phase_off, 1.0)
	var foot_x: float
	var foot_y: float
	var rot_deg: float
	if p < 0.5:
		var s := p / 0.5
		foot_x = stance_cx + lerpf(-STRIDE_HALF, STRIDE_HALF, s)
		foot_y = 0.0
		rot_deg = lerpf(-7.0, 0.0, s / 0.14) if s < 0.14 else (0.0 if s < 0.80 else lerpf(0.0, 9.0, (s - 0.80) / 0.20))
	else:
		var s := (p - 0.5) / 0.5
		var ease_s := -cos(s * PI) * 0.5 + 0.5
		foot_x = stance_cx + lerpf(STRIDE_HALF, -STRIDE_HALF, ease_s)
		foot_y = -sin(s * PI) * 14.0
		rot_deg = lerpf(9.0, -7.0, s)

	var hip_w := hip_pos + hip_off
	var dy := maxf(48.0, foot_y - hip_w.y)
	var rot_rad := deg_to_rad(rot_deg)
	var tgt_lean := atan2(hip_w.x - foot_x, dy)
	var skew_rad := clampf(tgt_lean - rot_rad - deg_to_rad(rest_lean_deg), deg_to_rad(-24.0), deg_to_rad(24.0))
	var sy_fit := clampf(dy / REST_LEG_H, 0.84, 1.15)
	leg.position = Vector2(foot_x, foot_y)
	leg.rotation = rot_rad
	leg.skew = skew_rad
	leg.scale = Vector2(LEG_SC, LEG_SC * sy_fit)
```

### Legacy Split Boot Fallback (When Boot Was Generated Separately)
If you cannot regenerate a unified `*_leg_boot`, split the boot PNG along its elliptical front cuff lip (`lip_y(x) = cy + ry * sqrt(1 - ((x - cx)/rx)^2)` with 2px overlap on `boot_back`). Place `BootBack`, `Leg`, and `BootFront` as **siblings under `_hip`** (never child of a non-uniformly scaled `Leg` to prevent shear distortion), compute `boot_pos` directly from the leg's transformed cuff point, and apply uniform `Vector2(BOOT_SC, BOOT_SC)`.

### Two-Hand Weapon Lock (Zero Float)
```gdscript
var r_grip := _rear_arm.position + ((RARM_WRIST_PX - RARM_PIV_PX) * RARM_SC).rotated(r_rot) + Vector2(2.0, 4.0)
var f_grip := _front_arm_slot.position + ((FARM_WRIST_PX - FARM_PIV_PX) * FARM_SC).rotated(f_rot) + Vector2(-3.0, 5.0)
var shaft_ang := (f_grip - r_grip).angle() if (not armless) else deg_to_rad(18.0 + sw * 2.5)
_harpoon.position = r_grip
_harpoon.rotation = shaft_ang - deg_to_rad(POLE_SHAFT_DEG)
# Both fist back (z=7) and fist front (z=10) align strictly to shaft_ang:
_rear_fist_back.position = r_grip;  _rear_fist_back.rotation = shaft_ang
_rear_fist_front.position = r_grip; _rear_fist_front.rotation = shaft_ang
_front_fist_back.position = f_grip; _front_fist_back.rotation = shaft_ang
_front_fist_front.position = f_grip; _front_fist_front.rotation = shaft_ang
```

---

## 4. Stride & Dual-Sheet Zero-Jump Padding Math

- **Cycle travel**: `16 frames @ 12 FPS = 1.3333s`.
  - World cycle distance: `d_world = speed * 1.3333`
  - Sheet cell scale (220px rig → 134px sheet): `s_sheet = 134.0 / 220.0 = 0.609`
  - Game sprite scale: `s_game = 0.78`
  - Single-step half-stride in 220px rig space: `STRIDE_HALF = d_world / (s_sheet * s_game) / 4.0`
  - Examples: `speed=22 → 15.5 px`, `speed=24 → 16.8 px`.
- **Dual-sheet vertical centering parity** (when `test_runner.gd` requires `walk` `cell_h == 180`):
  - Main sheet (`sheet.png`): `cell_w=240, cell_h=180, foot_y=174` → `foot_y - cell_h/2 = +84.0 px`.
  - Tall skill sheet (`net_smash_sheet.png`): `cell_w=240, cell_h=252, foot_y=210` → `foot_y - cell_h/2 = +84.0 px` (**EXACT `0.00px` foot jump** when `AnimatedSprite2D` swaps animations!).
  - `sheet.json` example:
    ```json
    {
      "cell_w": 240,
      "cell_h": 180,
      "pos": [0.0, -29.6],
      "scale": [0.78, 0.78],
      "animations": [
        {"name": "walk",         "row": 0, "count": 16, "fps": 12.0, "loop": true},
        {"name": "eat",          "row": 1, "count":  8, "fps": 10.0, "loop": true},
        {"name": "walk_armless", "row": 2, "count": 16, "fps": 12.0, "loop": true},
        {"name": "net_smash",    "sheet": "net_smash_sheet.png", "cell_w": 240, "cell_h": 252, "row": 0, "count": 8, "fps": 10.0, "loop": false}
      ]
    }
    ```

---

## 5. Damage Timing Sync Example (`canal_netter`)

- `attack_cooldown = 0.50s`. Every 3rd bite triggers `net_smash` (8f @ 10 FPS = `0.10s/frame`).
- Frame `f5` (slam impact) sits at `t = 0.50s`.
- Start `net_smash` on **bite #2** (`bite_n % 3 == 2`) so the windup plays across the `0.50s` wait and `f5` lands on the EXACT frame bite #3 deals damage + splashes water.
- On direct `on_bite` test calls where `animation != "net_smash"`, play starting at `start_frame = 5` (`dur = 0.30s`).
