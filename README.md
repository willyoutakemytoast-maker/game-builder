# game-builder

Game project with Grok and Hermes.

## Zone 1

The current playable project is **Zone 1**, built with **Godot 4.8 standard (GDScript, not .NET)** for Windows PC. Open **`zone1/project.godot`**, not the earlier project at the repository root, then press F5.

- Move: WASD or arrow keys. The character turns to face the way they move.
- Silver yo-yo: tap Space or J (gamepad A/X) three times or hold for Straight Throw → Silver Slash → Overhead Slam.
- BONK special: press K (gamepad Y) for the purple burst. Three uses per life, shown by the three gold emblems. Charges carry between waves and refill on defeat or reset.
- Reset: R. Defeat otherwise restores health in place without restarting the fight.
- Damage tuner: F2 pauses; Up/Down selects an attack, Left/Right adjusts damage, Backspace restores defaults, and F2/Escape resumes. Changes last until the game closes.

### Current progress

- Four enemy waves, with three tough reinforcements after the special thug dies in wave 4.
- Owner-supplied player and enemy animation sheets; thugs track the player horizontally and in depth, with punches that can be dodged or interrupted.
- Segmented health bars, overhead enemy HP, and gold BONK charge indicators.
- Perspective scaling for the player and enemies. Ground movement is 15% slower. Silver Combo uses the supplied frame timing.
- Single-player playtest. Zone 2 and four-player co-op are not included. Physical gamepad testing is still needed.

### Work on another computer

Download or clone the branch containing this progress, install Godot 4.8 standard, and import `zone1/project.godot`. The first import rebuilds Godot's local cache; no export templates are required just to edit or play in the editor. Keep project source for editing; an exported executable is only a playable build.

Six regression scripts are included in `zone1`: `check.gd`, `walk_check.gd`, `throw_check.gd`, `special_check.gd`, `hud_check.gd`, and `thug_check.gd`. Run from that project with `godot --headless --path . --quit-after 10 -s res://<script>.gd` after import (substitute your Godot executable).

Details are in `zone1/README.txt`.

## Earlier slice

The first accepted slice is still at the repository root. Open this folder in Godot and press F5 to play `scenes/street.tscn`. That slice is a placeholder Enter2Credits who walks the lane and throws the yo-yo once.

## AI Manager

`ai-manager/` is a separate program that hands work to Claude, ChatGPT, Grok, Gemini and Hermes. See `ai-manager/README.md`.
