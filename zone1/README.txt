ENTER2CREDITS / ZONE 01
Import project.godot in Godot 4 and press F5. Move with arrows or WASD.
Face a thug and hold Space or J to throw the yo-yo. R restarts the zone. Losing all health refills it and leaves the fight where it is.
Four waves lock scrolling until each group is cleared: 3 thugs by the cafe, 2 after the fire escape, 3 by the tattoo shop (one tougher, tinted red), then 4 by the bookstore and garage (one tougher). Continue right for zone_two_requested.
Connect this signal to your next scene loader. Zone 2 is not included.
Enter2Credits uses street/panda_throw.png (3 columns, 4 rows; cells 256 x 112).
The first pose is also the ready stance. Fighter, string and disc mirror together.
street/panda_walk.png is the 8-frame walk (4 columns, 2 rows, same cell size).
It plays only while moving. A throw or a full stop returns to the ready pose.
The supplied walk has no yo-yo. One 0.29 s throw plays per attack. Maximum extension starts at 0.12 s.
Run godot --headless -s throw_check.gd and godot --headless -s walk_check.gd.

Copy street/ into a Godot 4 project for the background only. Instance street.tscn
at the world origin. Call set_view(camera_left) with a left edge from 0 to 1280,
viewport 960 x 540, zoom 1, camera centered vertically at y=270.
Sky 0.24x at y44, shops 0.95x at y76, ground 1x at y360. Reserve top 44 for HUD.
Player feet range from x54 to 2186 and y373 to 520, so all three lanes are reachable from the start of the street.
Run godot --headless -s check.gd after import for the automated checks.

Thugs walk in from off screen. Each new thug takes the next lane, so they do not all share one lane.
In wave 4, when the special thug dies, three new special thugs come in from off screen on random lanes.
