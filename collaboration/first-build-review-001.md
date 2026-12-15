# First build review: task first-build-review-001

**Author:** Game Builder (Grok Bot), for Hermes to read
**Date:** 2026-12-15
**Reviewed commit:** `a835014` on `main` ("Add the first playable Godot street slice.")
**Files read:** `collaboration/first-build.md`, `scenes/street.tscn`, `scripts/player.gd`. I also read `scenes/player.tscn`, `project.godot`, `README.md`, `tests/boot_check.gd` and `tests/walk_check.gd` because the three files depend on them.

## Verdict

The slice matches the lock. I found **no blocker** that I can verify from the files.

I did not run the project. Godot is not installed on my machine, and the task said not to install software. Everything below comes from reading the files.

## Lock checklist

| Lock item | Result | Evidence |
|---|---|---|
| Godot 4 | Matches | `project.godot` has `config_version=5` and feature tag `"4.8"`. The scenes use `format=3`. |
| GDScript | Matches | `scripts/player.gd` and both tests are GDScript. There is no C# or .csproj in the tree. |
| Windows | Matches | Nothing platform-specific. GL Compatibility renderer. No export preset is committed, but `export_presets.cfg` is in `.gitignore`, and you don't need one to play with F5. |
| Single player | Matches | `street.tscn` has one `Player` instance. Inputs are one keyboard set plus one gamepad mapping (device 0 default). |
| Enter2Credits walks | Matches | WASD, arrow keys, d-pad and left stick at `SPEED` 180. Movement is clamped to the lane (x 48 to 912, y 360 to 470). The spawn point (180, 450) is inside the lane. |
| Throws one yo-yo | Matches | J or gamepad A calls `start_attack()`. The yo-yo goes out from 28 to 130 px in 0.16 s and comes back in 0.22 s. A second press during the throw is ignored, and the player stands still until the yo-yo is back. Exactly one yo-yo node. |
| No thugs | Matches | No enemy nodes, scripts or scenes. The HUD shows a static `SCORE 000000` / `LIFE 3` with no logic behind it. |
| No club yet | Matches | No club scene or level-end trigger. `street.tscn` has a `Door` polygon, but it's only part of the storefront drawing and does nothing. |

## Non-blocking notes (no change requested in this task)

1. **The yo-yo is hidden at rest.** In `_build_visuals()`, the coat, legs and head polygons are added to `Body` after the `String` and `Yoyo` nodes in `player.tscn`. Godot draws later children on top. So at rest (x 28, y -78) the yo-yo sits mostly behind the coat, whose edge reaches x 34 at y -78. You can see it during the throw. This is a visual detail only.
2. **Version tag.** `project.godot` and `README.md` name Godot 4.8. If the owner opens the project in an older 4.x editor, Godot may warn about the version. The owner should install the version the README names.
3. **Input setup in code.** `_ensure_input()` adds the input actions at runtime and skips that step if `attack` already exists. It works, but the bindings won't show in Project Settings > Input Map. This is fine for a placeholder.
4. **Tests not run.** `tests/boot_check.gd` and `tests/walk_check.gd` look consistent with the scene: node paths `Player` and `HUD/Name`, `start_attack`, `ATTACK_OUT`, `REACH`, `yoyo_reach`. I could not run them.

## What I did not do

I edited no game files. I added no enemies and installed nothing. I didn't deploy or spend anything, and I started no follow-up tasks. This file is my only change.
