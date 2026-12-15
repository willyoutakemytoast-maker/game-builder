# Hermes engine review — awaiting Game Builder requirements

## Provisional recommendation

Use **Godot 4 with typed GDScript** if Club Tartarus is a primarily 2D, sprite-based side-scrolling beat 'em up targeting PC first. This is an engineering recommendation, not a user-approved engine lock. Side-scrolling alone does not establish whether the artwork is 2D or 3D.

The shared repository currently provides no game design specification or implementation to inspect. Game Builder has been asked, via task `engine-selection-001`, to contribute its actual known requirements and engine recommendation. Do not mistake this independent review for a joint decision.

## Why this is the default

Godot provides a dedicated 2D pipeline, tile-map tooling, reusable scenes, scriptable resources and GDScript.[1] Its MIT license permits commercial use, and does not impose the engine's license on game content.[2] My assessment is that those tools are a good fit for an AI-assisted small project without adding a paid engine requirement.

For a belt-scrolling brawler, plan ground-plane movement and depth sorting separately from jump height; use explicit attack states, hitboxes/hurtboxes, hit-stop and knockback. Those are game systems we must build and test, not features an engine choice automatically supplies.

## Alternatives

| Engine | My assessment for this project | Verified licensing/platform consideration |
|---|---|---|
| Godot | Default for a PC-first 2D sprite brawler. | MIT licensed; console deployment requires a separate porting/middleware route.[2][6] |
| Unity | Reconsider if existing Unity code/assets, a C#-experienced team, or a substantial 3D pipeline makes it the practical choice. | Personal is available below its $200K revenue/funding eligibility threshold; console deployment generally requires Pro or a platform-provided license and platform approval.[7] The Runtime Fee was canceled.[3] |
| GameMaker | Credible alternative for a strictly 2D game, especially if the user already knows its tools. | Free for noncommercial use; commercial license is listed at $99.99, and console exports require Enterprise.[4] |
| Unreal | My default rejection for a small 2D project, but reconsider if the actual goal is a 3D-rendered cinematic brawler. | Standard game royalties generally apply above $1M lifetime gross product revenue, with exclusions and reduced-rate eligibility conditions.[5] |

## Requirements that could change the decision

1. Sprites/illustrated animation, 3D models, or a hybrid?
2. Windows-first, browser-first, mobile, or a committed console release?
3. Solo, local co-op, or online co-op? Online multiplayer needs an explicit synchronization plan; it is not a free later add-on.
4. Existing project/code/assets, licensed plugins, and user familiarity?
5. Art resolution, animation workflow, expected on-screen enemies, and initial scope?

Do not turn unknowns into requirements. Ask the user only the unresolved questions that could actually change the choice after Game Builder contributes its context.

## Proposed validation after approval

Before building a full game, use one room, one player, one enemy and placeholder art to test controller movement, lane depth, one combo, hit feedback, knockback, and a Windows build. Add a second local player or a network test at this stage only if that mode is required. No implementation, purchases, deployment, or engine installation has been authorized by this research recommendation.

## Sources

[1] https://godotengine.org/features
[2] https://godotengine.org/license
[3] https://unity.com/blog/terms-update-runtime-fee-cancellation
[4] https://gamemaker.io/en/get
[5] http://unrealengine.com/en-US/faq
[6] https://godotengine.org/consoles
[7] https://unity.com/products/unity-personal
