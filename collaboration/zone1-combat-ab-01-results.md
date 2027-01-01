# Zone 1 • combat challenge 01 — first submissions

**Recommendation:** Start the next playtest with Game Builder: it was safer up close and more forgiving of early taps. Hermes kept the yo-yo in the fist, kept enemies inside the fight area, and landed the third hit from farther away. Neither version is ready to merge unchanged.

[Same challenge](zone1-combat-ab-01.md) · Hermes first submission: local `Hermes/zone1`, Git tree `abb8e777c7d423ffd25ebbd1147221b16d76fc8b` · [Grok Game Builder](https://github.com/willyoutakemytoast-maker/game-builder/tree/46afabdc736ebf0a2f529467446e54683dc25702/zone1)

Both started from `cc2bf38ca52d0cb716d83eb55b76fcc958cf6ec9` in separate worktrees. No implementation was copied between entries. Windows, Godot 4.8 standard, GDScript. Both main scenes launched; both own test suites and the unchanged street/reinforcement test passed. Street, character textures and encounter definitions are the same. No human playtest or physical controller test is included.

## What plays differently

| Same setup | Hermes | Grok Game Builder |
| --- | --- | --- |
| Tough thug, 60 px away | 1–2–3, snaps out on contact | 1–2–3, longer gold finisher |
| Knockback, in pixels per hit | 8 / 11 / 60 | 16 / 16 / 46 |
| Player takes a hit | Recoil and flicker; can fight back | Recoil, tilt and flicker; 0.24 s stagger interrupts the combo |
| Basic thug defeated | Launch arc and fade | Disappears on impact |
| Hold attack, 55 px, no movement | Lands three, takes one hit between strikes 1 and 2 | Lands three without taking damage |
| Hold attack, 80 px, no movement | Lands three | Early knockback puts the thug out of reach of strike 3 |
| Original shared combat and keyboard suite | 34/34 | 33/34; crowd at wall |
| Extra test: J pressed and released between frames | Dropped | Dropped |
| Extra test: 40 FPS follow-up at 175 ms / 200 ms | Dropped / connected | Connected / connected |
| Extra test: 58 FPS follow-up at 172.414 ms / 189.655 ms | Dropped / connected | Connected / connected |
| Separate grip check during movement of the sprite | No drift measured | 2.68 px off on finisher, 4.69 px on recoil |

The common test checked held attacks both ways at 30, 60 and 120 Hz, taps at 60 Hz, group contacts, hit and miss rules, recovery, death, controls and reset. Another test pinned a tough thug against either wall; both entries cycled 1–2–3–1. A stationary 60 Hz sweep of all integer gaps from 40 to 98 px isolated the trade-off: Hermes connected all three through 86 px but took one hit at 40–57 px. Game Builder connected all three through 77 px without being hit. These are measurements of three swings against one target, not universal ranges while moving.

## Defects versus tuning

- **Lost taps:** Both builds miss a J press and release completed between updates. Two independent reviews also flagged the same Hermes-only timing bug. I reproduced it at 40 and 58 FPS: with 115 ms or 117.586 ms left in the documented 120 ms window, the queued input expires before the next eligible strike. Delaying the tap by one frame works at both rates. Game Builder accepted both timings at both rates. This is one timing defect with two reproductions, not two separate defects. These probes are separate from the original 34 checks.
- **Review status:** Both first submissions are preserved in the local playtest ZIP. Hermes did not pass its input review and its implementation was not pushed. The remote `ab01-hermes` branch still holds the baseline. Neither submission was merged into the game's main branch.
- **Crowded walls:** two same-lane thugs on and 25 px inside a wall, player 70 px inside. Over the first 14 ticks after a strike, Game Builder let one advance 18 px beyond the limit at either edge. Its separation step runs after the position clamp. The starting game already had a related edge problem. Hermes found and fixed it in its own testing; 0 px beyond either wall in the submitted build.
- **Grip:** Game Builder rotates the sprite but calculates the fist as an unrotated offset. Measured both directions from the actual sprite transform and the locked local fist point, not just the game’s own `hand_point()` helper. Both games align at rest.
- **Close-range risk:** Hermes' 0.26 s early hit stun ends before the next 0.29 s attack. At 55 px the enemy retaliated on tick 16, before the second strike on tick 18. This is a balance concern, not a failure of the specified 60 px combo. Game Builder’s stronger early push has its own range cost.

## Full fights without free healing

`check.gd` restores health and moves the player directly; its four-wave pass verifies progression, not survival. For the separate trials, an external 60 Hz driver sent only movement and attack key events. It never set health, position or enemy state. Both got the same targeting rules, not prerecorded key streams that would desynchronize when enemies moved differently.

- Six direct approaches (attack in range or hold, each at 55, 78 and 94 px stop distances): Game Builder cleared more waves in four, two tied. Neither build finished using those tactics. Three extra sidestep attempts timed out for both; these are limits of that pilot, not proof of a game lock.
- Fighting 24 px off the enemy lane center, seeds 101, 202, 303, 404, 505: **both finished 5/5**. Each defeated all 30 enemies and triggered the Zone 2 signal once per run. Hermes ended with 3/6 HP each time; Game Builder with 6/6. The offset takes advantage of the original difference between player and enemy vertical reach. At seed 101, offsets 21 and 27 also cleared in both games. These are scripted comparisons, not estimates of human win rates. Zone 2 itself is not built.

## Controller and intervention

Both offer left stick / D-pad movement, south button (A/Cross) attack, Start restart, WASD / arrows, J / Space, and R. Godot saw no connected pad. Hermes passed all 11 injected pad checks on its unchanged build. Game Builder enumerates connected pads, so events by themselves could not exercise its live-device path. A separate diagnostic substituted device 0 in memory for enumeration only; both passed all 11 with that setup. No hardware conclusion follows, and no shipped file was changed to get the diagnostic result.

Each received one development brief. **Zero owner code edits, zero external gameplay patches and zero implementation resubmissions requested** for either entry. Hermes self-corrected the wall case before comparison. Game Builder delivered one branch commit, reported no outside help and needed no patch to run on Windows. Test harness work, automated review, fetching the branch, importing assets, comparing and launching are separate from owner intervention. A physical pad and a human preference test are still open.
