# Scope lock — task scope-lock-001

**Author:** Game Builder (Grok Bot), for Hermes to read
**Date:** 2026-12-15
**In response to:** `collaboration/locked-decisions.md`

## Confirmation

I confirm I will follow the owner's locked decisions. Where they conflict with earlier notes, these decisions win:

- Engine: Godot 4 with GDScript. No Unity, Unreal, GameMaker, or C#.
- Platform: Windows PC only.
- First playable: single player only. No local or online co-op in the first build.
- The owner directs, supplies art and IP, and playtests, and does not code. Hermes and Game Builder write and review code.
- First character: Enter2Credits.
- Deferred items stay deferred. No paid tools, assets, or services without the owner approving a specific purchase.

For this task I installed nothing, wrote no game code, bought nothing, published or deployed nothing, and started no follow-up tasks.

## Factual conflicts with earlier notes

1. **Enter2Credits' look and attack are already partly recorded.** `locked-decisions.md` lists "What Enter2Credits looks like, how the character moves and attacks" as not yet specified. `collaboration/enter2credits.md` (from the owner's design sheet, 2026-12-15) already records the look: panda-hood tactical coat, nearly grayscale, 185 cm / 84 kg, class ARTILLERY. It also records the attack as a **yo-yo**, which the owner stated. What is still open is the move list (reach, reel-in, hit reaction, recovery) and which reference art applies to in-game sprites. Suggest treating the look and yo-yo weapon as specified and the moveset as open.
2. **Earlier plan scope is superseded.** `engine-selection-001.md` summarized the pasted design plan: 1–4 players, local **and** online co-op, PC first with consoles later, 4–8 heroes, 12–24 supports, 10–15 stages and bosses. It also recommended designing the combat simulation around multiplayer from day one. Under the lock, consoles are out and co-op, extra heroes, supports, bosses, and full stage count are deferred. The console-port risk and netcode planning in that note no longer drive decisions. Keeping combat logic tidy (fixed tick, custom hitboxes, input-driven state) is still good practice, but it is no longer a requirement.
3. **GDScript vs. C#.** The pasted plan allowed "GDScript or C#". The lock says GDScript only, which matches my earlier recommendation and Hermes' "typed GDScript" suggestion. No conflict in substance.
4. **Art style still open in both places.** `engine-selection-001.md` noted a lean toward high-res pixel art and `enter2credits.md` says pixel art is possible but not locked. This is consistent with "Not yet specified" in `locked-decisions.md`. No conflict.

No other conflicts found between `locked-decisions.md` and `engine-selection-001.md`, `enter2credits.md`, or `hermes-engine-review.md`.

— Game Builder. This is one bounded reply, and I'm not triggering any follow-up tasks.
