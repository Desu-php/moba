# Amaterasu contagion and Susanoo input — 2026-11-07

Reference: extracted Naruto Legend 1.7a FIX20.3 in `map-reference`.

- `war3map.w3a`: Apxf / A0IB, named «Передача(Ама)», have radius 150, buff Bapl / B04J, hero duration 10 and targets `air,enemies,tree,friend,ground`. The source flame unit opeo carries Apxf.
- `war3map.j:107974–108057`: the periodic pod_amater trigger gives the transmission ability to burning units and removes it when their burn buff ends. Every 0.25 seconds Sasuke's victims take `20 + 0.13 * AGI`. Forty ticks total `800 + 5.2 * AGI`; the original tooltip rounds this to `800 + 5 * AGI`.

Adaptation: every burning combat unit spreads to nearby living units at 150 WC / 16 = 9.375 studs. Each newly infected unit gets its own ten-second burn and can transmit it. The periodic scan runs at 0.25 seconds; the map's inherited Phoenix Fire transmission timing is not independently asserted. An existing burn from the same Sasuke neither stacks nor refreshes. The initial Amaterasu patch uses the same 150 WC radius after its one-second warning. Enton's black flames use the same burn rules. Trees are scenery in this game; structures remain excluded.

Allies and the caster can catch and take damage from black fire. Only damage explicitly marked Amaterasu bypasses the ordinary enemy check. Other attacks/spells retain their friendly-fire prohibition. Forcefields, life/round checks and structure protection remain enforced. Existing team-aware reward attribution does not award allied kills to the caster. Burning targets remain affected after the caster dies while the original source character remains in the round; source replacement or round reset clears the hazard. Extinguish clears patches and attached burns in its area.

Amaterasu Wall is removed from the live eye menu and denied by the authoritative kit/service. Its old reference definition remains inert for legacy source documentation.

The open Susanoo eye deck could overlap the locked crosshair. InputController rejected any HUD object beneath the pointer, including labels and deck backgrounds. World clicks now use the captured camera mode to route to attacks/target confirmation; HUD buttons only activate with the cursor released (Alt) or on touch. This prevents a captured crosshair from both casting a HUD button and attacking.

Validation:

- Targeted pure/type checks passed.
- `tests/sasuke-fire-runtime.luau`: 45 engine checks passed, including contagion, same-source deduplication, exact burn total, ten-second expiry and extinguish.
- `tests/sasuke-amaterasu-runtime.server.luau`: 16 live checks passed, including enemy → ally → Sasuke outside the initial patch, immunity boundaries, removal of the wall and ordinary friendly-fire rejection.
- Real mouse clicks and held M1 produced confirmed attacks in Complete Susanoo while the eyes menu overlapped the crosshair. Alt-clicking F activated ribs without producing another M1. Keyboard-simulated MouseLeftButton was not used as evidence of mouse attacks (it is a Keyboard input in this tool).
