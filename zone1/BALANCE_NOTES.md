# Balance notes: changes since the first playtest build

People enjoyed the playtest builds, so every feel or balance change made since
then is listed here, with what to watch for and how to undo it.

## Builds to go back to

| Commit | What it is |
| --- | --- |
| f517d04 | The first Windows playtest zip (night of Dec 22). |
| af7bc52 | Last build before the Dec 23 gameplay changes (has the faster burn and the remappable controls). |

Going back to a whole build: `git checkout f517d04` (look around) or
`git revert <commit>` for one change. Most changes below also have a switch, so
one can be undone without losing the others.

## Switches

All in `demo.gd` unless noted.

| Switch | Now | Old feel |
| --- | --- | --- |
| `COMBO_HOLD_CHAINS` | `false` | `true`: holding attack plays the whole 3-hit combo (Kyubi always needed presses) |
| `ENEMY_HIT_REACTIONS` | `true` | `false`: normal enemy hits only tint and push the hero |
| `KICKS_KNOCK_DOWN` | `false` | (was `true` for one build) thug kicks knock the hero down |
| `SOUL_RETURN` | `true` | `false`: no Soul Return, back on the spot at once |
| `START_CONTINUES` | `2` | `-1`: unlimited continues |
| `START_LIVES` | `3` | (unchanged since the playtest build) |
| `RESPAWN_GUARD` | `2.5` | `0.0`: no respawn shield |
| `HIT_FLINCH` | `0.28` | (in the playtest build already) flinch after an enemy hit |
| `burn/burn.gd` `FPS` | `18.0` | `12.0`: slower burn, more time to juggle a burning enemy |
| `Breaker/breaker_boss.gd` `BASE_LIFE` | `36` | `24` |

## Changes, newest first

| Commit | Change | Why | Watch for | Undo |
| --- | --- | --- | --- | --- |
| (this) | Breaker 24 -> 36 HP | Two specials and a support ended him before his moves showed | Zone 2 boss drags, or feels like a wall | `BASE_LIFE = 24` |
| (this) | Thug kicks are a light recoil again, not a knockdown | Knockdowns were coming too often | Kicks feel weak | `KICKS_KNOCK_DOWN = true` |
| cdb8328 | Raelin's stomp / Ember's bombs knock the hero down | They slid the hero with no reaction pose | Friendly fire feels harsh | revert cdb8328 |
| 078df5c | 2 continues per run, then the run is over; fighter picker on continue | Endless continues made the fail screen meaningless | Players quit after a run ends instead of trying again | `START_CONTINUES = -1` |
| f7418e4 | Soul Return on every lost life (about 3.3 s, untouchable) | New art kit | Death downtime feels long, the fight moves on while you're down | `SOUL_RETURN = false` |
| f7418e4 | Normal enemies play hit reactions; Heavy, Blocker, Acrobat, Charger and fire knock down | Hits had no reaction pose | Too much floor time, players feel out of control in groups | `ENEMY_HIT_REACTIONS = false` |
| 851d31d | Each combo hit needs its own press (hold = one hit) | So players can stop a combo early | Hand fatigue from mashing; the old hold-to-combo was easier | `COMBO_HOLD_CHAINS = true` |
| 851d31d | A button held through a hit must be let go before it attacks again | Held buttons restarted the combo after a hit | Feels unresponsive after getting hit | part of the combo change |
| 851d31d | 2.5 s blinking respawn shield; health and special refill on respawn | Standard arcade protection | Respawning becomes a free escape | `RESPAWN_GUARD = 0.0` |
| 851d31d | Lives counter shows spare lives (x2, x1, x0) | x0 on the last life | none (display only) | — |
| ab04ad7 | Burn plays at 18 fps (was 12): in the air 1.1 s instead of 1.67 s | Too much free time to hit burning enemies | Fire specials and Bottle fire feel weaker | `burn.gd FPS = 12.0` |
| ab04ad7 | Bosses drop any hold after 3 s | A stuck hold could freeze a boss | none expected | `LOCK_LIMIT` in the boss scripts |
| 32d5e6a, af7bc52 | RT at 40%, RB also calls supports; remappable controls | Controller support | none (controls) | — |

## Already in the first playtest build

Lives and the fail screen (29311b3), the Blocker guard break and enemy hits
breaking the player's combo (e185a03), Exa's clean-up sweeps (fae9189),
Raelin's giant stomp (bf36bca), Rosa-style summons (d61789d), and specials and
supports usable with no enemies on screen (6760a02).
