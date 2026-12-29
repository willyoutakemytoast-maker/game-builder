# Club Tartarus code map

Where to find things. Search for a function name (`func name`) instead of using line numbers, which drift.

## Top level (zone1/)

| File | What it does |
|---|---|
| `demo.gd` | The fight scene. It runs players, enemies, waves, specials, supports, hazards, bosses and the level flow (see its index below). It is being split into smaller files after draft 2. |
| `characters.gd` | Registry of playable heroes: names, sheets and stats. |
| `controls.gd` | Player 1's remappable keys and gamepad, saved to `user://controls.cfg`. |
| `player_input.gd` | Per-player input for single-player and local co-op. |
| `game_state.gd` | Choices carried from the menus into the game; settings and audio buses. |
| `combat_hud.gd` | The 960 x 44 arcade strip at the top. It reads live values and keeps no HP of its own. |
| `enemy_archetypes.gd` | Core street enemy types and their stats. |
| `thug.gd` | One street enemy: movement, attack turns, reactions. |
| `silver_combo.gd` | Hero combo timing, driven by the SpriteFrames. |
| `idle_anim_fx.gd` | Idle animations for the fighters. |
| `support_gacha.gd` | Which support a drop gives. |
| `BALANCE_NOTES.md` | Every build and every balance change. The newest row is marked "(newest)". |
| `CODE_MAP.md` | This file. |

## Folders

**Heroes' specials**
- `BonkRain/` Mags (BONK Rain)
- `Bowman/` Holy Light
- `Comet/` Eclipse Beast
- `EVa/` Null Rift
- `Kyubi/` Lisandro Legion
- `SilverCombo/`
- `fx/bonk_volley.gd`: Enter2credits' BONK V2 barrage. Art is in `street/fx/bonk_barrage/`.

**Supports.** One folder per kit, usually `<name>_support.gd` plus a renderer:
- `bones/`, `cora/`, `embershade/`, `exa/`, `jc/`, `jes/`, `mango/`, `nachtnova/`, `nodoka/`, `raelin/`, `rayn/`, `reaper/`, `lilreaper/`, `rosa/`, `saber/`, `shyver/`, `sylas/`, `tulcavaryar/`
- `summon/`: the shared summon sigil
- `coin/`: support coin toss

**Enemies and bosses**
- `enemies/` rivals (`rival.gd`)
- `reactions/` shared hit reactions
- `burn/` afterburn
- `Breaker/` Level 1 mini-boss
- `Menoga/` Level 1 boss
- `Level8/` Fox U final boss
- `Level3/`–`Level7/` each level's enemy sheets and scenery scripts

**Stages**
- `stage/levelN/zoneM.json`: each zone's backdrop, props and optional `sky`
- `zone2/`, `zone3/`, `level2/street.gd` (backdrop and sky parallax), `street/`, `props/`

**Screens**
- `menu/` (title, select, options, licenses)
- `intro/`, `attract/` (demo mode), `bonus/` (bonus rounds), `soul_return/`, `hero_reactions/`, `hud/`

**Shared**
- `fx/` (hit-stop, particles, afterimages, glow, SFX pool)
- `sfx/`

**Not in the game**
- `art_originals/` Kane's untouched source files
- `tests/` the 87 automatic checks; run them with `runchecks.sh`
- `tools/` the bot playtest

## demo.gd index (in file order)

| Area | Start at |
|---|---|
| Level and wave tables | `zone_waves`, `start_level`, `debug_goto` |
| Setup | `_ready`, `select_character`, `configure_multiplayer_inputs` |
| Supports: toss, drops, charges, HUD, summon gates | `activate_support` … `step_support` |
| Main loop and input | `_input`, `_process` |
| Zones and props | `load_zone`, `_spawn_zone2_props`, `_prop_surprise`, `_on_zone2_prop_broken` |
| Hero drawing and poses | `refresh`, `update_bonk_pose`, `update_pose` |
| Lives, continue, game over | `reset_wave`, `defeat`, `enter_game_over`, `start_life` |
| Spawning and depth | `lane_y`, `spawn_thug`, `add_thug` |
| Debug and tuner hooks | `debug_*`, `_apply_menu_choice` |
| Rival turn-taking | `rival_turn_limit` … `rival_blocks` |
| Smash, dizzy and status effects | `start_smash`, `step_status_fx` |
| Waves, doors, "caught at work" | `start_wave`, `_door_entry`, `step_caught` |
| Hitting enemies and FX | `hit_enemy`, `apply_reaction_strike`, `fx_*` |
| Specials | `cast_comet_beast`, `cast_mags_bonk_rain`, `cast_eva_null_rift`, `cast_kyubi_legion`, `cast_bowman_holy_light`, `_on_bonk_volley_hit` |
| Basic hero hits | `silver_hit`, `mags_hit`, `comet_hit`, `eva_hit`, `kyubi_strike`, `bowman_fire` |
| Floor hazards | `_apply_floor_shock`, `_apply_coast_hazards`, `_apply_citrus_hazards`, `_apply_belts`, `_apply_butter`, `start_brimstone`, `start_ankle_latch` |
| Player fight step | `fight` |
| Last Call, idle, targeting | `step_last_call`, `flank_spot`, `approach_spot` |
| Boss flow, results, bonus, exit | `spawn_menoga`, `_step_results`, `start_bonus_round`, `on_boss_defeated` |
| Boss attacks on the player | `boss_hit_player`, `boss_try_grab`, `boss_throw_player` |
| Breaker | `spawn_breaker`, `breaker_*` |
| Burns | `fire_strike`, `start_burn`, `step_burns` |
