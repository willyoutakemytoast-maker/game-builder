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
| `BONUS_ROUND` | `true` | `false`: no bonus round, straight through the doors after Menoga |
| `bonus/balloon_bonus.gd` rival `"pace"` | Axel 4.6, Menoga 5.2 presses/s | (new) raise to make the bonus round harder |

## Changes, newest first

| Commit | Change | Why | Watch for | Undo |
| --- | --- | --- | --- | --- |
| (newest) | Sprite outlines: 435 enemy and hero sheets given Level 1's black outline (tools/fix_outline.py): pale fringes turned black, an outline added outside pale parts, soft see-through edges made solid; Speed and Heavy thugs outlined all round; glows left alone; Enter2Credits keeps his exact bounds (yo-yo reach is measured from his art) and E-Va's walk sheet is untouched (null rift guard); originals in art_originals/ | White fringes and missing outlines (Lemon Head, E-Va, Speed, Heavy; soft edges on Comet, Mags, E-Va, Enter2Credits) didn't match Level 1 | A sprite one pixel wider in places; check hitboxes feel the same | Restore: copy art_originals/<path> back |
| 001be66 | Art cleanup: Level 7 backdrops un-stretched (they were 1672 px art blown up 1.53x, so pixels were 1 and 2 wide) and rebuilt in even 2x2 pixels; Level 6 backdrops and animated sky layers given flat colours, a shared palette per zone and dark edges; studio lights snapped to the 2x2 grid; originals kept in art_originals/ (not exported) | Levels 6-8 didn't match Level 1's pixel-art finish; a filter narrows the gap until remade art arrives (see the background art brief doc); tools/pixel_clean.py and tools/check_backdrop.py | Level 7 is chunkier than Level 1 (2x2 pixels); Level 6 still has few outlines and big shapes; Level 8 unchanged (its gap is scale and composition) | Restore: copy art_originals/LevelN/... back over LevelN/... |
| e2ed374 | Level 8 "The Last Batch" (Level 8 kit) and the final boss Fox U: groups 4 / 4 / 6 of 34 returning enemy kinds (each with its own HP); Fox U summons 3 Overbaked (2 HP, slam 1 or chocolate spit 1, untargetable for 0.98 s while rising), jumps and lands (ring radius 330 px: inside = 0.72 s lock, no damage; outside = free), each Overbaked drops a muffin, support button throws it while he rests (2.65 s, shorter each form), 3 muffins a form, 9 to win | The kit's numbers; our heroes can't jump, so his landing is dodged by standing outside a marked ring (your choice) instead of jumping; the throw uses the support button, as the kit asks | The ring covers most of the arena's right side: easy to read, but players need to back off each jump; the kit's 24-HP zone health reset isn't used (our lives and continues apply) | LAND_R / LOCK in Level8/fox_u.gd, L8_GROUPS in demo.gd |
| bcd2683 | Level 6 gets the Boneyard cast (Level 6 Combat kit) in place of the remix: Pearl 4 HP (parry early in her 0.54 s wind-up, uppercut 2), Pip 3 (flank approach, hop 1), the Collector 4 (hook to 278 px, 1 + reeled in), Lockjaw 6 (front guard while bracing, bash 2), Brimstone 5 (0.96 s rear + lane chevrons, 707 px/s gallop, 2 + knockdown); groups 3/2/3; the random Boneyard gallop hazard is off | Kit numbers; damage capped at 2 for our 6 HP (the kit's Brimstone did 3 of 30); freeze strips generated from the startled pose | Pearl's parry and Lockjaw's guard punish button-mashing; elements still go through | BONE_SPECS (enemy_archetypes.gd), TMN_STRIKE/KIND (enemies/rival.gd), BRIM_HAZARD (demo.gd) |
| c151643 | Level 7 "Tartarus Media Network" (TMN kit): Snap 3 HP (flash, 1 + 0.57 s stun), Feedback 4 (cable to 248 px, 1 + reeled in), Dead Air 4 (738 px/s dash, 2), Big Rig 6 (526 px/s ram, 2 + knockdown), Cut 4 (close slate, 2); wind-ups 0.52–0.88 s; groups 3/2/3 per room | HP, reach, wind-up and speeds from the kit prototype; its damage (built for 30 HP) scaled to our 6 HP; freeze strips generated from the startled pose (the kit has none) | A stun followed by another enemy's hit can chain; Big Rig's ram at 2 damage hurts | TMN_STRIKE / KIND in enemies/rival.gd, FLASH_STUN / CABLE_* in demo.gd, TMN_SPECS in enemy_archetypes.gd |
| 28e3521 | Brimstone (Boneyard cast) is a Level 6 Zone 1 hazard: every 6.5 s of fighting the hero's lane is marked for 1.2 s, then he gallops through at 760 px/s: 1 damage + knockdown to the hero, 1 + knockdown to grounded enemies in the lane | The pack's "clears one lane" role, and the only cast member with animation; Pearl, Pip, the Collector and Lockjaw wait for full sheets | Can catch a hero who's stuck in a combo; it also helps by flattening enemies | BRIM_EVERY / BRIM_WARN / BRIM_SPEED in demo.gd |
| e62a419 | Level 6 "The Open Inferno" (Serpent kit, scenery only): three animated zones, placeholder waves remixing enemies from Levels 1–5 (3 groups per zone), no props or hazards yet, exit through the rift at x 2080 | The kit has no enemies, hazards or props; placeholders keep the level playable until that art arrives | No health pickups in Level 6 yet; the remix mixes mechanics (Sour, cream blind) out of their home levels | `L6_ZONE*_WAVES` in demo.gd; `InfernoSky.motion_on` (Level6/inferno_sky.gd) switches the animation off |
| 0ba7236 | Level 5 "Butter Believe It!" (Butter kit): 7 dairy enemies (stick 2 HP, toast 3, spreader 4, whip 3, Hell Belle 5, bruiser 7, croissant 2), butter slicks (skid 0.64 s; attack while skidding or mid-combo = 1 s slip, no damage, safe from hits), Holy Light freezes slicks into ice (blocks 4.1 s), blades/pours/hot spots every 4.35–5 s, cream blinds 1.28 s | Numbers taken straight from the kit's preview so it plays as designed; boss slots left open as in Levels 2–4 | Slips may feel punishing with 3 enemies around; Belle's charge plus a slick could chain | SKID_TIME / SLIP_TIME in demo.gd, L5_EVERY in level2/street.gd, BUTTER_SPECS in enemy_archetypes.gd |
| e906865 | CONTINUE now gets you back up on the spot: same level, zone and wave, remaining enemies and boss damage kept, full lives/health/specials, respawn shield, and a burst that knocks nearby enemies down (no damage), shoves a boss back and clears thrown things and hazards | With four harder levels, sending a player back to Zone 1 of the level was too punishing; the 2 continues are the challenge | Bosses may be beaten by spending continues | `CONTINUE_FROM` in demo.gd: "spot" (now), "zone" (start of the zone you fell in, bosses fresh) or "level" (the old rule) |
| 27fe1ae | Effects pass (fx/juice.gd): hit-stop (0.04 s on the hero's hits, 0.07 s on kills, 0.05-0.09 s when the hero is hit or a boss is hit; never twice within 0.1 s, never on damage that ticks by itself), sparks on hits, dust on landings, knockdowns and broken props, droplets on surf and acid, embers on fire, afterimages on dashing enemies (charger, ghost, rolling citrus, lemon head, blue shell), an additive glow on burning fire, hazard art fading instead of popping | Smoother, weightier hits without new art | Hit-stop may feel sticky in big fights; glow may wash out fire on bright backdrops | `hit_stop_on`, `particles_on`, `afterimages_on`, `glow` at the top of fx/juice.gd (each `false` restores the old look); stop lengths in `fx_enemy_hit` / `fx_hero_hit` in demo.gd |
| 1b4590a | Level 4, When Life Gives You Lemons (Lemon kit): the Sour Grove, the Juice Works, the Citric Palace. Seven citrus enemies (lemon head lunge; punk lemon lob, Sour; zester grater for 2; pucker juice stream, Sour; rolling citrus lane roll; big squeeze grab-throw for 2; lemon drop hover-dive, Sour). Sour = 1 damage, 55% speed for 2 s, each hero's Sour strip; knockdowns end it. Falling fruit (4.4 s), press for 2 + conveyors 59 px/s (5.7 s), acid pipe pool 1.64 s (4.8 s), all with a 1.05 s warning, hitting both sides. Crate / stand / sugar heal 2, statue 3, dispenser and barrel leave acid. Boss slots open; ends at the gilded doors. Also: review fixes (latched snapper freed by freezes/shocks, Sour ends on a lost life, bosses no longer run thug logic when a hold ends) | The next level, from a complete kit | Sour slow plus belts may feel sluggish; the press's 2 damage is the hardest hazard yet | Waves: `L4_ZONE*_WAVES`; Sour: `SOUR_TIME` / `SOUR_SLOW`; citrus numbers: `KIND` in enemies/rival.gd; hazards: `L4_EVERY`, `BELT_SPEED` in level2/street.gd; `LAST_LEVEL = 3` hides Level 4 |
| eab8350 | Level 3, The Crimson Coast (Crimson Coast kit): Devil's Boardwalk, Shipwreck Beach, the Boiling Lagoon. Six crabs (red snapper ankle latch: 37% speed, 3 taps or 1.85 s; blue shell guard + bash; sand creeper digs, can't be hit underground; coconut throw / slam; fiddler grab-throw for 2; ghost fade-dash). Surf (Zone 2, every 5.3 s) and steam (Zone 3, every 3.6 s), 1 s warning, knock down heroes and crabs. Coolers heal 2. Boss slots open; ends by the whirlpool | The next level, from a complete art and enemy kit | Snapper latch may feel sticky; surf and steam on top of two attacking crabs may be busy | Waves: `L3_ZONE*_WAVES`; crab numbers: `KIND` in enemies/rival.gd; latch: `LATCH_*`; hazards: `SURF_EVERY` / `STEAM_EVERY` in level2/street.gd; `LAST_LEVEL = 2` hides Level 3 |
| bbd549b | Level 2: Club Tartarus inside (dance floor, VIP lounge, boiler room) on the Level-2-Backdrops kit. Results lead on to Level 2 with lives, continues and the support kept. Shock floor on the dance floor (1 damage, heroes and enemies). Waves are placeholders (Level 1 enemies, Axel Graves as stand-in mini-boss); Zone 3's arena is empty and the level ends at the freight lift; no bonus round | The next level, and a way to feel its pacing before its cast is drawn | Two rivals at once from the start; shock floor every 3.2 s may be too busy | Waves: `L2_ZONE*_WAVES` in demo.gd; floor: `SHOCK_EVERY` / `SHOCK_DAMAGE`; `LAST_LEVEL = 1` hides Level 2 |
| 9636cc1 | Bonus round at the club doors after each level's boss (before going in): a balloon pump race against the level's mini-boss and boss, art from the Club-Tartarus-Bonus kit; winning gives +1 life, one race per level | A reward between levels (idea from classic arcade bonus stages) | Too easy or too hard to win; button mashing tiring on phones | `BONUS_ROUND = false`, or change the rivals' `"pace"` |
| (this) | Nodoka & Sayoko hold their spot on the street during the cast (they followed the camera) | They slid along when the player walked | Walking right brings new enemies into the fire | revert this change in `nodoka/support.gd` |
| (this) | Lil Reaper appears and reappears at least 170 px from the hero (was about 57) and stays put on the street | He overlapped the hero and slid along when the camera scrolled | He lands on top of enemies more often | `HERO_CLEAR` in `lilreaper/support.gd` |
| (this) | Mags' BONK Rain: always 8 rocks (4 aimed at the nearest enemies, 4 random), 2 damage each, up to 4 per enemy; rocks 43 -> 60 px, hit radius 52 -> 64 | It did 1 damage per enemy while the other specials do 2 to 4 | Too strong against one or two enemies; a 5th enemy on screen only gets hit by luck | `BONK_RAIN_*` in `demo.gd`, `RADIUS` in `BonkRain/rain.gd`, `ROCK_SCALE` / `ROCK_SIZE` in `BonkRain/bonk_rain_fx.gd` |
| (this) | Credits' BONK blast fans out into the lanes above and below (art only; reach and damage unchanged) | The blast already hit those lanes but looked like one lane | Blast hides too much of the fight | `BONK_FAN_SCALE = {}` |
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
