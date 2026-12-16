# Zone 1 is the current build

On 2026-12-16 the owner said the remote Zone 1 build is the current model and to build on it.

- `zone1/` is the playable game. Do not replace it with the earlier root slice.
- Keep its sprites, street, four waves, lanes, and reinforcements.
- Enter2Credits uses the owner's 12-pose yo-yo throw in `street/panda_throw.png`. The first pose doubles as the ready stance. The hand, cord and disc share a single sprite. Walking uses the owner's 8-pose sheet in `street/panda_walk.png` and plays only while the fighter is moving. The walk art has no yo-yo. Combat timing and wave rules are unchanged.
- Losing all health refills it and gives a short recovery. It does not move Enter2Credits or restart the wave. R still restarts the whole zone.
- Zone 2 is still not included. Clearing Zone 1 still emits `zone_two_requested`.
