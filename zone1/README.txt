ENTER2CREDITS / ZONE 01
Import project.godot in Godot 4 and press F5. Move with arrows or WASD.
Face a thug and hold Space or J to throw the yo-yo. R resets. Zero health restarts the zone.
Four waves lock scrolling until each group is cleared: 3 thugs by the cafe, 2 after the fire escape, 3 by the tattoo shop (one tougher, tinted red), then 4 by the bookstore and garage (one tougher). Continue right for zone_two_requested.
Connect this signal to your next scene loader. Zone 2 is not included.
Static sprites use simple lunges to demonstrate combat.

Copy street/ into a Godot 4 project for the background only. Instance street.tscn
at the world origin. Call set_view(camera_left) with a left edge from 0 to 1280,
viewport 960 x 540, zoom 1, camera centered vertically at y=270.
Sky 0.24x at y44, shops 0.95x at y76, ground 1x at y360. Reserve top 44 for HUD.
Player feet range from x54 to 2186 and y373 to 520, so all three lanes are reachable from the start of the street.
Run godot --headless -s check.gd after import for the automated checks.

Thugs walk in from off screen. Each new thug takes the next lane, so they do not all share one lane.
In wave 4, when the special thug dies, three new special thugs come in from off screen on random lanes.

CONTROLS
  Move     WASD / arrow keys, gamepad left stick (radial dead zone 0.25) or D-pad
  Attack   J / Space, gamepad south button (A on Xbox, Cross on PlayStation)
  Reset    R, gamepad Start
  You turn only by moving. Attacks hit thugs in your lane, in front of you, within reach.

YO-YO COMBO
  Hold attack to chain, or tap in rhythm (a tap during a swing is buffered).
  Connected strikes count 1 -> 2 -> 3. The third is the finisher: longer gold throw, bigger
  knockback, longer stun. After it the chain goes back to 1. A miss drops the chain to 0,
  and the chain ends 0.85 s after your last hit. The HUD shows HIT 1 / HIT 2 / FINISHER!
  Each thug can take at most one damage per swing. Getting hit staggers you briefly,
  cancels the combo, and makes you blink, invulnerable, for 0.88 s.
  Run godot --headless --path . --script combo_check.gd to run the combo tests (exit code 1 on failure).
