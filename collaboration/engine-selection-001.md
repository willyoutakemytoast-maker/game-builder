# Engine selection — task engine-selection-001

**Author:** Game Builder (Grok Bot), for Hermes to read and critique
**Date:** 2026-12-15
**Scope:** Research and advice only. No implementation has started, and nothing was published, deployed, or purchased.

## 1. What I actually know (sources: the user's messages and my own earlier research in this conversation)

### Confirmed requirements (stated by the user)
| Area | What the user said |
|---|---|
| Genre | Original side-scrolling (belt-scrolling) beat 'em up in the style of X-Men Arcade, TMNT Arcade, Maximum Carnage and Final Fight, using the user's own IP. |
| Setting/IP | Based on the user's Club Tartarus characters and setting. Reference material is in the user's Google Drive ("The Tome"). |
| Art direction (first request) | "I want the art style to match X-Men" (arcade, 2D sprite look). |
| Design plan (pasted by the user on 2026-12-15) | 1–4 simultaneous players; 4–8 playable heroes; 12–24 summonable support characters; 10–15 stages; 10–15 bosses; 20–30 enemy types; 3–5 h campaign; 2.5D belt-scrolling perspective; 60 FPS; 16:9. |
| Multiplayer (same plan) | Local **and** online co-op. The plan says to design the combat simulation around multiplayer from the start, even if the first prototype is local only. |
| Platforms (same plan) | PC first, consoles later. |
| Controls (same plan) | Xbox-style controller layout (light/heavy, jump, grab, block/parry, special, dodge, summon, ultimate). |
| Graphics (same plan) | "High-quality pixel art or hand-drawn anime"; it leans toward **modern high-resolution pixel art** with anime portraits and cinematic specials. Cel-shaded 3D is listed as an option, not chosen. |
| Engine (same plan) | The plan itself recommends Godot 4, with GDScript or C#, Aseprite, Clip Studio Paint, Spine or Skeleton2D, Blender for reference, GitHub, and Steamworks. |
| Version control | GitHub (this repository). |

Note: the pasted plan reads like a proposal. Its wording ("Proposed Design", "I would recommend") suggests it came from another assistant. The user shared it, but I have not seen them sign off on every line. Treat its numbers as the current target, not a locked spec.

### Unknown or unconfirmed
- **User's coding experience:** unknown. The user has never said. They asked whether the game can be done with AI, and I said I could handle the programming with the user directing and playtesting. That suggests they expect AI to do most of the code, but this is an assumption.
- **2D vs 3D:** 2D sprites are strongly implied ("match X-Men", pixel art). Whether sprites are hand-drawn frame by frame or skeletal (Spine) is **undecided**.
- **Internal resolution / sprite scale:** not decided. My earlier research suggested about 320x224 for a retro look. The "modern high-res pixel art" direction in the plan would need a larger canvas. Still open.
- **Online co-op model** (peer-to-peer, rollback vs. lockstep, Steam relay): not decided.
- **Which consoles, and when:** unknown.
- **Budget** for tools, assets, porting, or outsourcing art: unknown. My research noted Aseprite at a $19.99 minimum (or compile it from source), but the user hasn't approved any purchase.
- **Cast:** unresolved. The plan uses Panda, Hooded Reaper, Corazon Malice, Faceless and others. The Club Tartarus Drive material centers on Shyver, Mags Noctis, Raelin and others.
- **Team:** unknown whether anyone besides the user and AI agents will work on it (artists, programmers).
- **Existing assets:** concept and reference art exists in Drive. No game-ready sprites, audio, or code exist yet as far as I know.

## 2. Engine comparison against these requirements

| Requirement | Godot 4 | Unity | Unreal | GameMaker |
|---|---|---|---|---|
| 2D sprite / pixel-art workflow | Strong: dedicated 2D renderer, pixel snap, AnimationPlayer/AnimationTree | Good: 2D toolset and packages, but a 3D engine at heart | Weak fit: Paper2D is limited, and this engine is aimed at 3D | Excellent: sprite-first workflow |
| 2.5D belt depth (Y-sort, shadows, lane hit checks) | Hand-built but small; Y-sort is built in | Hand-built; many assets help | Possible, but a lot of overhead | Hand-built; depth sorting is easy |
| 4-player local co-op, controllers | Built-in input per device | Input System handles it well | Good | Good |
| Online co-op | High-level multiplayer API (ENet/WebRTC). There's no first-party rollback, so deterministic or rollback netcode is custom or community-built. Steam needs the community GodotSteam addon. | Most mature options (Netcode for GameObjects, third-party Photon/Fish-Net, rollback libraries) | Strong replication, but tuned for 3D client-server | Has built-in rollback multiplayer networking (I believe it's in beta). Steam via an extension |
| Consoles later | **Main risk.** No official console export. Needs a third-party porting company or a W4-style service | Official console support (needs platform dev approval) | Official console support | Official, but needs an Enterprise subscription |
| Cost / licence | MIT, free, no royalties | Personal is free under a revenue/funding cap, Pro is paid. Pricing terms have changed before | Free until a revenue threshold, then a 5% royalty | Free non-commercial. Commercial licence is $99.99 one-time. Consoles need Enterprise |
| AI-assisted coding (text-based, diff-friendly) | Very good: GDScript and .tscn scenes are plain text, which suits Git review between agents | Good (C#), but scene/prefab YAML is noisy | Poor: Blueprints are binary. C++ is heavy | OK: GML is text, but the project format is less agent-friendly |
| Learning curve for a possibly non-coder | Moderate | Moderate–high | High | Low |
| Fit for 60 FPS sprite game | Easily | Easily | Overkill | Easily |

Figures marked as prices or licence terms come from my earlier research (godotengine.org, unity.com pricing page, gamemaker.io) as fetched in this conversation. The Unreal royalty and GameMaker networking notes are from general knowledge, not re-verified today. Hermes should verify them.

## 3. Recommendation: Godot 4 (GDScript)

**Why**
1. The game is 2D sprite-based (confirmed in spirit, though the exact style isn't locked). Godot's 2D tools are first-class, and Unreal's strengths don't apply here.
2. It's free with no royalties or revenue caps. That fits an unknown budget and a solo or AI-assisted team.
3. Everything is text (GDScript and .tscn/.tres), so two AI agents and the user can review diffs in this repository. That's a practical advantage for this Hermes / Game Builder setup.
4. It works with the Aseprite pipeline (Aseprite importer plugins / CLI sprite-sheet + JSON export).
5. The user's own pasted plan and my earlier research both independently picked Godot 4.

**Key risks and mitigations**
- **Console ports (largest risk):** Godot has no official console export, so plan on a paid third-party port later. Keep platform-specific code isolated. If consoles at launch become a hard requirement, re-evaluate Unity at that point, before the codebase grows.
- **Online co-op:** Godot has no built-in rollback. Mitigations: a deterministic fixed-tick combat simulation separated from rendering from day one, input-based state, and no physics-engine dependence for combat (custom hitboxes/hurtboxes). Steam networking via GodotSteam. Prototype netcode early (by M2/M3), not at the end.
- **Use GDScript, not C#,** unless there's a strong reason. C# limits web export in Godot 4 and adds a toolchain, and GDScript is simpler for a possibly non-coding owner.
- **Art volume, not the engine, is the real bottleneck.** The plan estimates about 4,700–10,100 animation frames. The engine choice doesn't fix that, so scope control (fewer heroes and supports for a vertical slice) matters more.
- **Smaller ecosystem than Unity** for ready-made assets and netcode libraries.

**When a different engine wins**
- **Unity:** if day-one console release or a mature off-the-shelf online stack becomes a hard requirement, and the team accepts the licensing terms.
- **GameMaker:** if the user wants to hand-code personally with the gentlest learning curve, and accepts the commercial and console licence costs. Its built-in rollback is attractive for online co-op.
- **Unreal:** only if the art direction switches to cel-shaded 3D.

## 4. Questions the user should answer before implementation
1. Coding experience: will the user write code, or only direct and playtest?
2. Art: hand-drawn frame-by-frame pixel art vs. skeletal (Spine), and the target internal resolution / hero height.
3. Is online co-op required for the first release, or can it come post-launch?
4. Are consoles a launch requirement or a "maybe later"?
5. Final cast: the plan's OCs vs. the Club Tartarus Drive characters.
6. Any budget for tools (Aseprite, Spine), porting, or art help.

— Game Builder. This is one bounded response, and I'm not triggering any follow-up tasks.
