# Club Tartarus · Level 2

Each zone contains one 2560 × 496 backdrop.png. Use lossless import, nearest filtering and no mipmaps. Align the upper left at (0, 44) before camera movement. In a 960 × 540 viewport the camera's left edge travels from x = 0 to 1600. The last view spans x = 1600–2559.

The floor starts at local y = 330 and screen y = 374. The bottom 166 pixels are open across the entire map. Suggested foot positions are local y = 357, 412 and 467. Add breakable tables and bottles as separate actors.

## Zone 1 · Dance floor

The end wave gathers in front of the DJ booth. The VIP door leads to Zone 2. The balcony silhouettes are scenery.

The optional shock_tile.png is a transparent 640 × 55 strip with eight 80 × 55 frames. Place the upper left at (80 × column, 330 + 55 × lane) in backdrop coordinates. Columns run 0–31 and lanes run 0–2. The last pixel row is floor trim.

Suggested timing at 8 fps, using zero-based frame numbers

- 0–2 warn with a bolt. Hold frame 2 for another 0.25 seconds if needed.
- 3–6 show the active discharge. Test the ground position of each player and enemy against this tile. Apply the shock once per victim per discharge.
- 7 fades out. Hide the overlay until the next warning.

## Zone 2 · VIP lounge and bar

Mini-boss pitch — Jack of Spades, head bouncer. He steps through the spade doors, stretches a velvet rope between his hands, then rushes one lane. Sidestepping leaves him open. His throw knocks down other bouncers in the path. The small service door on the right leads backstage.

## Zone 3 · Service stairs and boiler room

The stairway behind the lane suggests the descent while the combat path stays level. Red chevrons mark the basement freight lift. The final arena is open for a future encounter.

This is an art pack. The encounter ideas, level transitions and tile damage are gameplay notes.
