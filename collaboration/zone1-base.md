# Zone 1 is the current build

On 2026-12-16 the owner said the remote Zone 1 build is the current model and to build on it.

- `zone1/` is the playable game. Do not replace it with the earlier root slice.
- Keep its sprites, street, four waves, lanes, and reinforcements.
- The attack on that build is the yo-yo. At rest the disc sits in the pale fist on `street/panda.png`. The throw starts from that hand. The old hit window is unchanged, so the wave checks still apply.
- Zone 2 is still not included. Clearing Zone 1 still emits `zone_two_requested`.
