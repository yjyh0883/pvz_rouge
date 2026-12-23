# Pansidong Queen V4 sprite source

Install Python 3 and Pillow. From the repository root:

```powershell
python tools/art_source/pansidong_queen/bake_queen.py tmp/pansidong_queen_rebake
```

Copy the generated `sheet.png` and `sheet.json` to
`assets/zombies/pansidong_queen/`, and copy `pansidong_queen_arm.png` to
`assets/zombies/parts/`. Do not copy the generated `parts/` folder into
the runtime assets. The source images and script reproduce the 14 split
components. The sheet intentionally excludes gameplay effects (silk
web, summoned allies, and falling rock). The legacy standalone death
PNGs are unchanged; the atlas death row takes priority.

The transparent atlas uses 248 x 240 cells and a y216 sole, preserving
the old 200 px cell's +96 px sole relative to its center. The runtime
position (0, -37.4) and scale (0.78, 0.78) are unchanged.

## Runtime integration

- The base body's existing 50% HP threshold drops the left arm once. All six
  armless actions use the same shoulder stump and frame counts. Healing does
  not restore the arm. Normal/ice death uses the 12-frame baked head drop and
  forward collapse (a lethal hit above half HP first emits the arm debris);
  the existing burn/ash handling remains unchanged.
- `ZombieQueenVisuals` binds melee contact to F06 and FSM skill execution to
  F05, using the existing prepare/recover durations. No base HP, movement,
  attack, cooldown, skill damage or summoning budget changes. The silk shot
  and grave rock are cosmetic effects; target selection and damage are still
  owned by the original skill code.
- F8: `boss pansidong_queen 3` uses the queen's real skill profile in row 3,
  regardless of the current map profile. Natural spawn remains governed by
  the default original-only pool; `pool all` explicitly restores DLC pools.
- Regression suite: `qa_check.ps1 -Suite queen_runtime -ForceImport`.
