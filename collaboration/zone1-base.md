# Zone 1 is the current build

On 2026-12-16 the owner said the remote Zone 1 build is the current model and to build on it.

- `zone1/` is the playable game. Do not replace it with the earlier root slice.
- Keep its sprites, street, four waves, lanes, and reinforcements.
- J/Space (pad A/X) chains the owner's Silver Combo: Straight Throw 1–8, Silver Slash 9–15, Overhead Slam 16–24. Hits land on 6, 13 and 21, once per target per stage. Three taps or hold; no BONK charges used.
- K (pad Y) is the separate purple BONK special from `street/panda_bonk.png`. Three charges per life. The unarmed strike sheet is not a replacement for either attack.
- Keep `street/panda_throw.png` for guard and HUD portrait and `street/panda_walk.png` for walking. Preserve the hand, cable, disc and painted effects in `SilverCombo/Combo.png`.
- Losing all health refills it and gives a short recovery. It does not move Enter2Credits or restart the wave. R still restarts the whole zone.
- Zone 2 is still not included. Clearing Zone 1 still emits `zone_two_requested`.