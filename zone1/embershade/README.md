# Ember Shade • Tea Service (support 16)

From the Ember-Shade-Kit. `ember.gd` is the kit script with three small additions for Zone 1:
`figure_scale` (Ember, her trolley, the bombs and the summon circle follow the street depth
scale like the heroes), `last_blast` (the blast centre, used for knockback direction),
`cancel()`, and an explosion that scales with the blast radius. Everything else, including the random throws at 0.68 s, the 1.25 s warning
rings, the 86 x 35 blast ellipse and friendly fire, is the kit's original behaviour.

`support.gd` wires it into the game like the other supports:
- Pickup coin, HUD icon, F2 tuner index 16, debug key 6.
- Starts at the silver-coin apex. The bomb area is the visible street inside the wave bounds.
- Bombs deal 2 to enemies (kit default 35 of 100 HP) and 1 to the player (kit default 12 of 100).
  The player is protected from enemy contact during the volley but not from the bombs.
- Per-cast caps: mini-boss 15%, boss 5%. Knockdown for normal enemies, armor-breaking lean for bosses.

Balance: the kit's 6 throws with an 86 x 35 blast hit only 1.6 of 6 enemies per volley in the
support power test, so the support uses 8 throws and a 150 x 61 blast (1.75x). The explosion
animation scales with the blast radius. Tuning: `enemy_damage`, `friendly_damage`, `throws` and
`blast_radius` on the support node.
