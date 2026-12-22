# Level 1 · Zone 3 · Gate of Tartarus

Five waves along the road, then the boss: **MENOGA, Gate Guardian of Tartarus**.
Beat her, the club doors slide open, walk inside (back lane, in front of the
doors) and the **Level 1 Complete** screen shows time, KOs and falls. J plays again.

Clearing IRON JAW in Zone 2 and walking right loads Zone 3. F12 cycles zones 1 → 2 → 3.

## Files

| Path | What |
| --- | --- |
| `zone3/street.gd` | Backdrop at (0,44), Club Tartarus doors at (1848,178) sliding 232 px per half over 1.3 s, foreground pillar / chain / brazier above actors (no collision, none in the arena) |
| `zone3/*.png` | Club-Tartarus-Zone3 art kit (props from the Tartarus-Zone3 pass) |
| `Menoga/` | Menoga handoff kit (art, `Menoga.tres`, `clips.json`, `rules.gd`, `rings.gd`) plus `menoga_boss.gd`, her brain |
| `hero_reactions/` | Menoga-Six kit (six hero reaction sheets, `reaction.gd`) plus `hero_reactor.gd`, which plays them |
| `menoga_check.gd` | Headless test of the whole zone, boss and reactions |

## Menoga on the game's scale

The player has 6 HP, so her numbers are scaled down from the 1,500-HP design:
60 HP (+65% per extra player), punches 1, hammer 2, Bull Rush 2, Earthbreaker 2
per ring band, Orc Toss 2 at floor contact, backhand 1. Phases at 70% (War Cry,
Earthbreaker, Orc Toss) and 35% (Berserk: 25% faster, double charge, three rings).
Support casts are capped at 5% of her max HP per cast by the game's existing boss cap.

Lanes stay at the game's 384 / 447 / 510 (the kit suggested 403 / 458 / 512).
