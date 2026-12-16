# Zone 1 • combat challenge 01

Owner request: compare two independent playable copies, bugs and manual intervention. No game changes on main; no merge until the owner chooses. Both contestants receive exactly this brief, starting from `cc2bf38ca52d0cb716d83eb55b76fcc958cf6ec9` in separate branches.

## Identical brief

Implement in your assigned branch's `zone1/` only, Godot 4.8 standard, GDScript, Windows, single player. Work independently; don't inspect the other solution. Treat this as a playable prototype, not a plan.

- Give Enter2Credits a readable three-hit yo-yo combo. Holding attack must chain; timed taps should work too. Show the hit stage, make the third a distinct finisher, cycle back to one and expire an interrupted chain within a second. One damage event per enemy per swing. A miss must not build a hit chain.
- Apply directional enemy knockback over time with a stronger third hit. A stationary player should be able to land all three against one same-lane tough thug initially 60 px ahead. No cross-lane or backwards hits. Keep the existing target window, hand anchor, turning by movement only, and encounter bounds.
- Make damage visible on both sides: sustained enemy flinch/flash and player reaction, temporary player invulnerability, then clean recovery. Preserve health, death and reset. No stale state on reset.
- Keep WASD/arrows, J/Space attack, R reset. Support left stick with dead zone, D-pad, south face button (A/Cross) attack, Start reset. No plugins, paid assets or new dependencies.
- Keep the street, sprites, four waves, lanes, reinforcements, camera and `zone_two_requested`. Leave existing `zone1/check.gd` intact. Preserve `fight(dt, attack)`, `refresh()`, `add_thug(...)` and `reset_wave()` for common tests. Expose a readable integer `combo_step` (0 idle, 1–3 on connected strikes) for comparison. Add focused regression tests and short controls notes. Test what you can; report limitations honestly.

## Delivery and judging

Push to your assigned branch only. Include a short report with task ID, tests actually run, limitations and any outside help in `collaboration/<task_id>.md` there (the only non-zone1 change). No merge, releases, deployment, spending, secrets, webhooks or follow-ups. Do not change the original project. One initial request each. Compare first submissions using the same Godot build, scripted inputs, rendering and unmodified wave checks. Record external corrections, retries requested from the implementer and human steps separately from routine imports, self-testing and shared setup. Hardware testing is distinct from injected controller events.
