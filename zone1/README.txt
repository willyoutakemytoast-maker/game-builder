ENTER2CREDITS / ZONE 01
Import project.godot in Godot 4 and press F5. Move with arrows or WASD.
Hold Space/J (pad A/X) to throw the yo-yo. Tap K (pad Y) during a fight to use BONK.
Three BONKs per life. Each gold emblem is one charge. It dims when used, even on a miss. Release and press again after the animation finishes. Waiting, reinforcements and new waves never refill charges.
Each health segment is 1 HP: player 6 (red at 2 or less), regular thugs 3 (coral), tough thugs 6 (gold). Defeat restores health and all three charges in place. R restarts the zone with full health and charges.
F2 pauses to tune damage: up/down choose an attack, left/right change its damage (1–6), Backspace restores defaults, F2 or Esc resumes. Defaults: yo-yo 1, BONK 2, thug hit 1. Changes survive R, not closing the game.
Four waves lock scrolling until each group is cleared: 3 thugs by the cafe, 2 after the fire escape, 3 by the tattoo shop (one tougher, tinted red), then 4 by the bookstore and garage (one tougher). Continue right for zone_two_requested.
Connect this signal to your next scene loader. Zone 2 is not included.
Enter2Credits uses street/panda_throw.png (3 columns, 4 rows; cells 256 x 112).
The first pose is also the ready stance. Fighter, string and disc mirror together.
street/panda_walk.png is the 8-frame walk (4 columns, 2 rows, same cell size).
It plays only while moving. A throw or a full stop returns to the ready pose.
The supplied walk has no yo-yo. One 0.29 s throw plays per attack. Maximum extension starts at 0.12 s.
BONK uses street/panda_strike.png (4 columns, 2 rows; cells 256 x 148). The punch plays first. The hit lands on the downward strike.
Checks: run godot --headless -s <script> from zone1 for check.gd, walk_check.gd, throw_check.gd, special_check.gd, hud_check.gd and thug_check.gd.

Copy street/ into a Godot 4 project for the background only. Instance street.tscn
at the world origin. Call set_view(camera_left) with a left edge from 0 to 1280,
viewport 960 x 540, zoom 1, camera centered vertically at y=270.
Sky 0.24x at y44, shops 0.95x at y76, ground 1x at y360. Reserve top 44 for HUD.
Player feet range from x54 to 2186 and y373 to 520, so all three lanes are reachable from the start of the street.
Run godot --headless -s check.gd after import for the automated checks.

Normal and tough thugs use the supplied walk and punch animations (street/thug_walk.png and street/thug_punch.png, 4 x 2 cells of 112 x 104 pixels). Their feet share a baseline; their left-facing artwork is mirrored to face right.
Thugs enter from offscreen on different lanes, then follow the player horizontally and in depth. The closest on each side moves in while the rest stagger behind. A normal punch locks facing, then checks range on pose 5. Dodge by stepping away or changing depth, or interrupt with a hit. Already overlapping bodies can still make immediate contact.
In wave 4, when the special thug dies, three new special thugs come in from off screen on random lanes.
