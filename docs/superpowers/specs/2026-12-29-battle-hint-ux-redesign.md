# Battle Hint UX — Finalized "折中极简加强版"

Date: 2026-12-29

## Design Principle
> **环境效果靠美术识别，机制说明靠长按查看，即将造成损失的操作保留即时警告。**

## 1. Removed Hints
- **No battle-start auto terrain hints**: `HUD.initialize()` no longer calls `show_new_terrain_hints()`.
- **No special-terrain hover text** while placing or moving plants (`terrain_hover_tip_helper.gd` removed).
- **No short-tap inspect popups** for either special terrain or lawn potions.

## 2. Unified Empty-Handed Long-Press Inspect
- Trigger duration: **0.35s real time** (independent of `Engine.time_scale`).
- Progress ring starts after `0.08s` (`24..28px` radius).
- Cancels immediately if pointer releases early, moves `> 46px`, leaves the original target cell, or pause / settings / non-`PLAYING` state is active.
- Clicking empty normal grass immediately closes any open inspect card.
- Hold-to-read + release-to-dismiss:
  - Terrain inspect card stays open while held; auto-dismisses **3.0s** after release.
  - Potion inspect card stays open while held; auto-dismisses **5.0s** after release.
- **Merged overlap card**: long-pressing a potion sitting on a special terrain renders ONE `PotionLabNote` card containing a bottom `"MergedTerrainSection"` (`"所在地形 · <名称>"` + concise effect).

## 3. Compact Lawn Potion Danger Feedback
- Hover warning bars shortened to glanceable danger consequences (`100..190px` adaptive width, `24..26px` height, deep translucent purple bg, orange-red for `CATALYST`):
  - `RAGE`: `⚠ 持续掉血`
  - `GEL`: `⚠ 降速·无法移位`
  - `CLOAK`: `⚠ 射程大减`
  - `CATALYST`: `⚠ 5秒自爆·伤邻格`
- **Multi-cell footprint scan**: checks all coords returned by `MultiCellHelper.get_occupied_coords(anchor, pd)` in exact absorption order (`hits[0]` matches absorbed potion), highlights all hit cells, and draws one merged warning bar.
- **Mobile pre-highlight**: when a plant card is selected or a plant is picked up with the glove on mobile, all active potion/puddle cells (max 4) display a subtle purple danger outline prior to hover; hovered cells escalate to full warning frame + bar, and clearing selection removes all outlines.
- Post-absorption plant status visuals and hover info (`PlantBadgePresenter`) remain intact.

## 4. One-Time Save-Scoped Long-Press Guide (`InspectGuideHelper`)
- Key: `SaveService` `seen_hints` entry `"inspect_long_press_guide"` (does NOT touch `seen_terrains`).
- Desktop: `"按住鼠标左键，可查看特殊地板和魔药效果"`
- Mobile: `"长按特殊地板或魔药，可查看效果"`
- Fires once per save on the first battle containing special terrain or active lawn potions via non-blocking top-center `HudToastCapsule` (`3.0s`, no pause, after `2.2s` delay).

## 5. Unified Top-Right Single Reading Lane
- `BattleHintLaneHelper` remains the single top-right reading lane for `LeftHintToast` (zombie/weather/boss), manual `TerrainHintPanel` inspect cards, and manual `PotionLabNote` inspect cards with strict single-card mutual exclusion, tween pause/resume, circular `×` button, and `+N` waiting queue badge.
