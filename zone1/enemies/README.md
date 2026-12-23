# Enemies

Archetypes live in `enemy_archetypes.gd` (stats + sheet layout). Each enemy type
keeps its sheets in `enemies/<id>/`; anything missing falls back to the
Standard Thug with a palette shader.

## Rivals (Rivals-Reactions kit)

Knife, Blocker, Acrobat, Charger and Bottle are thugs in every way - reactions,
burns, freezes, shocks, supports, the heroes' reach rule and drops - with their
own approach and a telegraphed special attack (`enemies/rival.gd`):

| Rival | HP | Attack | Counter |
|---|---|---|---|
| Knife | 3 | keeps ~295 px away, warns along the lane 0.78 s, throws a knife down it (550 px/s) | step out of the lane, close in |
| Blocker | 5 | walks in close, punches (reach 75) | his front guard blocks hero attacks: hit him from behind, grab/throw, specials, supports, fire, or while he swings |
| Acrobat | 3 | keeps ~173 px, marks your spot 0.62 s, leaps onto it | leave the ring |
| Charger | 5 | keeps ~285 px, warns along the lane 0.85 s, rushes to the wall | dodge, then punish the winded 0.8 s |
| Bottle | 3 | keeps ~260 px, marks your spot 0.75 s, lobs a bottle: fire patch 1.6 s | leave the ring; the fire goes out if he is beaten |

**Attack turns** (`demo.rival_can_start`): one rival attack at a time in Zone 1,
two in Zones 2-3; starts at least 0.65 s apart; the next turn goes to the rival
who has waited longest. Warnings, knives in flight and fire patches count.

Sheets per rival, in `enemies/<id>/`: `walk` (4x2, 160x128, foot 80,125),
`punch` (= kit `Attack`, 4x1), `hurt` and `reactions` (kit `reactions`, 4x1,
foot 80,118), `lean`, `launch`, `rift_reach`, `shock` (own 4x1 strip). Burn in
`burn/`: `<Kind>Body`, `<Kind>Fire`, `<Kind>FireGreen` (= kit `RosaFire`),
`<Kind>GetUp` (7 frames, spread over the kit's recovery seconds: Knife 0.75,
Blocker 1.20, Acrobat 0.60, Charger 0.95, Bottle 0.75).

Level 1: Zone 1 introduces the Knife (wave 3) and Blocker (wave 4); Zone 2 the
Bottle (wave 1) and Acrobat (wave 2); Zone 3 the Charger (wave 1), and wave 5
before Menoga mixes them.
