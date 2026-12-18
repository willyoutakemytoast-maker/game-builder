ENTER2CREDITS / ZONE 01
Import project.godot in Godot 4 and press F5. Move with arrows or WASD.
Tap Space/J (pad A/X) three times or hold to chain the Silver yo-yo attacks. Tap K (pad Y) for the separate purple BONK special during combat.
Three BONKs per life. Each gold emblem is one charge. It dims when used, even on a miss. Release and press again after the animation finishes. Waiting and new waves never refill charges.
Each health segment is 1 HP: player 6 (red at 2 or less), regular thugs 3 (coral), tough thugs 6 (gold). Defeat restores health and all three charges in place. R restarts the zone with full health and charges.
F2 pauses to tune damage: up/down choose an attack, left/right change its damage (1–6), Backspace restores defaults, F2 or Esc resumes. Defaults: yo-yo 1, BONK 2, thug hit 1. Changes survive R, not closing the game.
Six waves lock scrolling until each group is cleared. Each wave has exactly four thugs and there are no reinforcements.
  Wave  Trigger  Camera  Walls (min_x..max_x)  Entries (lane)                     Tough thugs
  1     360      0       54..900               right(0), left(2), bottom(1), right(1)   0
  2     940      256     310..1156             right(2), bottom(0), left(1), right(0)   0
  3     1196     512     566..1412             left(0), right(1), bottom(2), right(2)   1
  4     1452     768     822..1668             right(0), left(1), bottom(2), left(2)    1
  5     1708     1024    1078..1924            right(1), bottom(0), left(2), bottom(1)  2
  6     1964     1280    1334..2186            left(0), right(2), bottom(1), bottom(2)  2
The HUD reads WAVE 1/6 through WAVE 6/6 and counts the thugs left. Continue right for zone_two_requested.
Entries: "left" and "right" thugs start off the sides of the locked view. "bottom" thugs start below the
540 px viewport (feet at y 600..630, x inside the view) and walk up onto the street (y 373..520).
Thugs still walking in are never snapped onto the street; once a thug has entered it stays inside the wave walls.
While Enter2Credits is attacking (yo-yo combo or BONK), thugs that have entered circle to the side behind
the player: they arc diagonally toward a line about 62 px above or below the player (the other way if that
runs off the street edge), pass behind, then line up and punch from behind. When the player is not
attacking, thugs approach from the front as before.
Connect this signal to your next scene loader. Zone 2 is not included.
Silver Combo: SilverCombo/Combo.png (4 x 6, 320 x 192 cells) and Combo.tres supply the poses and timing.
  1-8   Straight Throw: launch forward, contact on 6.
  9-15  Silver Slash: a wide sweep, contact on 13.
  16-24 Overhead Slam: ground burst on 21, then return to guard.
The combo plays 10% faster than the authored timing (COMBO_SPEED := 1.10 in silver_combo.gd): a full 24-pose combo lasts about 1.452 s instead of 1.597 s, with the same poses, contacts, links and 150 px reach.
One tap plays one stage. Tap again during the move or within 0.25 s afterward to link. Hold to repeat.
Per hit, each enemy in reach takes the tuned yo-yo damage once. The slam pushes hardest.
Mid range: every yo-yo contact reaches two character spaces, 2 x 75 = 150 px from the feet pivot
(scaled with depth). The Silver art is shortened to the same 150 px. Frames 15-18 (0-based 14-17),
the upward swing into the overhead slam, are rotated 15 degrees further back behind the head.
Attacks mirror about the feet at (80, 180); street/panda_throw.png still supplies the guard and HUD portrait.
street/panda_walk.png is the 8-frame walk (4 columns, 2 rows, same cell size).
Walking has no yo-yo. An attack plants the fighter: no stepping or turning until it finishes. Then stop for guard, or keep holding a direction to walk.
BONK uses street/panda_bonk.png (3 x 4). It cancels queued yo-yo attacks and spends one charge.
Support uses E, RT or clicking the Support button after collecting a support pickup. The sidewalk pickup before Wave 1 is gone: every defeated enemy (yo-yo, BONK or Rosa's burn) has a 10% chance (SUPPORT_DROP_CHANCE in demo.gd) to drop a support pickup where it fell, clamped inside the walkable street and the active wave's walls. Dropped supports are picked from support_drop_pool (currently Rosa), so future support characters can be added there. One support slot: picking up a different support's icon replaces the equipped support, clears the old support's unused charges and gives the new support 1 charge (a summon already playing still finishes). Picking up the same support again adds a charge. Drops are only collected when no coin toss is running, so a drop under the player is picked up right after the toss. R clears uncollected drops. Panda flicks a silver coin (coin/panda_toss.png + coin/toss.gd); the equipped support triggers at the exact apex (0.60 s, 156 px above feet), and Rosa's 3-second summon, green seal, and persistent green flames (rosa/support.gd) run unchanged.
Checks: run godot --headless -s <script> from zone1 for check.gd, walk_check.gd, throw_check.gd, special_check.gd, hud_check.gd, thug_check.gd, yoyo_range_check.gd, support_check.gd, mags_check.gd and comet_check.gd.

Copy street/ into a Godot 4 project for the background only. Instance street.tscn
at the world origin. Call set_view(camera_left) with a left edge from 0 to 1280,
viewport 960 x 540, zoom 1, camera centered vertically at y=270.
Sky 0.24x at y44, shops 0.95x at y76, ground 1x at y360. Reserve top 44 for HUD.
Player feet range from x54 to 2186 and y373 to 520, so all three lanes are reachable from the start of the street.
Run godot --headless -s check.gd after import for the automated checks.

Normal and tough thugs use the supplied walk and punch animations (street/thug_walk.png and street/thug_punch.png, 4 x 2 cells of 112 x 104 pixels). Their feet share a baseline; their left-facing artwork is mirrored to face right.
Thugs enter from offscreen on different lanes, then follow the player horizontally and in depth. The closest on each side moves in while the rest stagger behind. A normal punch locks facing, then checks range on pose 5. Dodge by stepping away or changing depth, or interrupt with a hit. Already overlapping bodies can still make immediate contact.
Waves never add extra thugs after they start: each of the six waves has exactly four thugs.
Playable Characters (characters.gd):
- Enter2Credits (default): Mid-range yo-yo combo (150 px reach) + BONK special.
- Mags Noctis (res://Mags/): Fast, controlled 3-hit Katana combo at 12 FPS (damage frames 2, 5, 9; 90 px reach; grounded upward finisher; resheathe; configurable damage/knockback/recovery), 8-frame walk, and built-in silver coin toss support summon activating at the 0.60 s peak (frame 9 at 15 FPS). Press F1 to open Character Select or Tab to quick-switch during gameplay.
- Comet Eclipse (res://Comet/): Close-to-mid-range brawler with four pale clawed back arms (two per side). 3-hit brawler combo at 12 FPS (damage frames 2, 5, 9: near twin back arms, far twin back arms, grounded human fist uppercut; 84 px reach; configurable damage/knockback/recovery), 8-frame walk, and silver coin toss support summon activating at the 0.60 s peak (frame 9 at 15 FPS).

Bowman (Playable Long-Range Fighter)
- Sprite sheets use the supplied Bowman artwork (walk, combo, summon, feather dagger).
- Folder: zone1/Bowman/ (Bowman-Walk.png, Bowman-Combo.png, Bowman-Summon.png, Bowman-Dagger.png, Bowman.tres, bowman.gd).
- Select with F1 -> 4 (or cycle with Tab).
- 3-hit feather-dagger combo at 12 FPS (fire frames 2, 5, 9): right wing sweeps forward and launches 1 feather dagger, then the left wing sweeps forward and launches 1 feather dagger, then both wings forward launch a 3-dagger spread. The opposite wing stays visible on his back during each single-wing strike.
- Non-piercing projectiles: each feather dagger stops immediately upon hitting its first enemy.
- Silver coin toss support summon triggers Rosa at the 0.60 s peak (frame 9).
- Verification: godot --headless --path zone1 --script res://bowman_check.gd
