# ab01-grok: Zone 1 combat challenge 01

Task ID: **ab01-grok**
Branch: `ab01-grok`, based on `cc2bf38ca52d0cb716d83eb55b76fcc958cf6ec9`.
Changes are only in `zone1/` plus this file.

## What changed
- `zone1/demo.gd`
  - **Three-hit yo-yo combo.** Holding attack chains. Timed taps chain too, and a tap during a swing is held for 0.3 s and then fires. `combo_step` is an int: 0 when idle, 1-3 for the stage of the last strike that connected. A swing that hits nothing sets it back to 0, so misses never build a chain. After the finisher (3) the next hit is 1 again. The chain ends 0.85 s after the last hit. The HUD shows `HIT 1`, `HIT 2` and `FINISHER!`, each in its own colour.
  - **Finisher.** The third swing is longer (0.36 s instead of 0.29 s) and has a bigger gold yo-yo, a thicker string and a bigger lunge and lean. It also does more to the thug: 46 px knockback instead of 16, 0.6 s stun instead of 0.36, and a blinking flash. Every hit still does 1 damage. Each swing has an id, and each thug remembers the last swing id that hit it, so a thug takes at most one damage per swing.
  - **Knockback.** Thugs are pushed in the direction of the throw over 0.14 s (0.22 s for the finisher), inside the current encounter bounds.
  - **Unchanged.** The target window (`|dy| < 30`, `-10 <= dx*facing < 99`), `hand_point()` and turning only by movement are all the same as before.
  - **Damage on both sides.**
    - A hit thug flashes and leans away for 0.3 s (0.5 s after the finisher), then goes back to its normal tint.
    - When the player is hit, they recoil and flash salmon for a 0.24 s stagger with no attacking, and the combo is cancelled. Then they blink, invulnerable, for the rest of the 0.88 s and go back to normal (`hero` position, rotation and modulate reset).
  - **Input.** WASD/arrows, J/Space and R still work. Gamepad support:
    - left stick with a 0.25 radial dead zone (`apply_dead_zone`)
    - D-pad
    - south face button (A/Cross) to attack
    - Start to reset
    Input is read with `Input.is_key_pressed` / `Input.is_joy_button_pressed`. There are no plugins and no project.godot changes.
  - **Reset.** `reset_wave()` now also clears all combo, swing, buffer, hurt and hero visual state. A new `reset_zone()` (used by R, Start and zero health) calls it and then puts the player back at the start.
  - **Kept as they were:** `fight(dt, attack)`, `refresh()`, `add_thug(...)`, `reset_wave()`, waves, lanes, reinforcements, camera and `zone_two_requested`.
- `zone1/combo_check.gd`: new regression script with 42 checks. It exits with code 1 if any check fails.
- `zone1/README.txt`: added notes on controls and the combo.
- `zone1/check.gd`: not modified.

## Tests run (Godot 4.8.stable.official.6b1d9928d, Linux headless, on the build box)
`godot --headless --path zone1 --script check.gd`, unmodified. Exit code 0:
```
Godot Engine v4.8.stable.official.6b1d9928d - https://godotengine.org
wave 1 cleared in 467 kills 6 behind true sides false
wave 2 cleared in 534 kills 8 behind true sides true
wave 3 cleared in 510 kills 9 behind true sides true
wave 4 cleared in 1191 kills 7 behind false sides false
Street and reinforcement checks passed
```

`godot --headless --path zone1 --script combo_check.gd`. Exit code 0:
```
Godot Engine v4.8.stable.official.6b1d9928d - https://godotengine.org
PASS  hold-to-chain connects 1 -> 2 -> 3 (seen [1, 2, 3])
PASS  after the finisher the chain cycles back to 1 (seen [1, 2, 3, 1, 2])
PASS  timed taps chain 1 -> 2 -> 3 (seen [1, 2, 3])
PASS  a slightly early tap is buffered into hit 2 (combo_step 2)
PASS  whiffing 7 swings never raises combo_step
PASS  first tap connects (combo_step 1)
PASS  a missed swing drops the chain to 0 (combo_step 0)
PASS  the next connect after a miss restarts at 1 (combo_step 1)
PASS  chain is still alive 0.5 s after a hit
PASS  interrupted chain expires within 1 s (0.87 s)
PASS  one swing = exactly one damage per enemy (lives 9, 9)
PASS  hitting two thugs in one swing still counts as one combo step
PASS  stationary player lands 1-2-3 on a tough thug 60 px ahead (seen [1, 2, 3])
PASS  tough thug took exactly three damage (life 3)
PASS  player never moved and was not hit during the combo
PASS  no cross-lane or backwards hits (lives [3, 3, 3])
PASS  those whiffs leave combo_step at 0
PASS  attacking never turns the player (turning is movement only)
PASS  knockback pushes away in the throw direction (right 16.0, left 16.0 px)
PASS  knockback is applied over time, not in one frame (1.9 of 16.0 px)
PASS  third hit knocks back harder (hit1 16.0, hit3 46.0 px)
PASS  finisher swing is longer than hits 1-2
PASS  finisher stuns longer
PASS  hit thug flashes and leans (flinch visible)
PASS  flinch flash is sustained, still showing 12 frames after the finisher
PASS  thug recovers its normal look after flinch
PASS  thug in reach damages the player once
PASS  player shows a hit reaction (flash + recoil away from thug)
PASS  player cannot attack during the short stagger
PASS  invulnerable while hurt: no extra damage for 50 frames
PASS  player recovers cleanly after invulnerability
PASS  player can attack again after recovering
PASS  zero health resets the zone with full health and no hurt state
PASS  reset_wave() clears combo, swing, hurt, enemies and visuals
PASS  reset_zone() (R / Start) also returns the player to the start
PASS  stick inside the dead zone is ignored
PASS  full stick still gives full speed
PASS  stick outside the dead zone moves in its direction
PASS  fight / refresh / add_thug / reset_wave still exist
PASS  combo_step is an int and 0 when idle
PASS  zone_two_requested signal still exists
PASS  combo_step only takes values 0..3 (seen [0, 1, 2, 3])
combo_check: 42 passed, 0 failed
```

`godot --headless --path zone1 --quit-after 300` ran the main scene for 300 frames. Exit code 0, no script errors.

## Limitations
- Everything was run headless on Linux. I did not test on Windows, and nobody looked at the game in a window, so the feel, the visuals and the HUD text have not been seen by a person.
- I did not test a real gamepad. The stick, D-pad, A/Cross and Start code is written to the Godot 4 joypad API. Only the dead-zone function is unit tested.
- The original target window lets a thug overlapping up to 10 px behind the player be hit, and I kept it because the brief says to keep the window. Thugs further behind, or in another lane, are never hit (tested at 60 px behind and in the lanes above and below).
- The finisher does the same 1 damage as other hits. It stands out through knockback, stun, visuals and the HUD. Wave pacing in `check.gd` is about the same as before.
- The sprites are still static. Flinch and recoil are done with offsets, rotation and colour, not animation frames.

## Outside help
None. No new assets or dependencies. For testing, the official Godot 4.8 Linux binary that was already on the box was used from `/workspace/tools` (not committed).
