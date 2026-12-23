# Baiguling skull / Long-neck bone helmet zombie

The project ID stays `baiguling_skull`. With Python 3 and Pillow installed,
run from the repository root:

```powershell
python tools/art_source/baiguling_skull/bake.py tmp/baiguling_skull_rebake
```

Copy `sheet.png`, `sheet.json`, and `neck_attack_sheet.png` to
`assets/zombies/baiguling_skull/`, and the six
`baiguling_skull_*.png` debris into `assets/zombies/parts/`.
The `parts/` directory beside this script contains all source dependencies.
No other character or original art is needed to rebake.

The 216x220 and 500x220 cells use the same center and +84 px sole position.
At scale 0.78, y=-30.68 preserves the old +68 px sole at y=-18.2:
both produce local y=34.84. The x anchor is unchanged.

Attack F04 is the impact pose in both groups. `eat*` is a long reach
across one intervening cell; `eat_near*` is the shorter attack against
a tall adjacent plant. Collision and selection live outside the art.
Detached heads are already animated in `die*`, and the helmet debris
is already animated in `helmet_break*`; avoid drawing them twice.
