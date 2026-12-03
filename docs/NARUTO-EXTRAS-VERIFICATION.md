# Remaining Naruto techniques — integration verification

2026-11-08. Source: Naruto_Legend_1_7a_FIX20_3.w3x. Scope is the user-approved remaining techniques, without Six Paths. The three-headed Kurama branch uses full Kurama plus two meditation clones, not a Rikudo grant.

## Delivered

- Group 1: Mini Rasenshuriken, one-time Odama/Cho Odama shuriken enlargement, directed planetary Rasengan continuation.
- Group 2: rank-II Oiroke sleep, Sage-ready held-shuriken helper, full-Kurama paired clone volley.
- Group 5: KCM-II fox head and its immediate Bijudama continuation, allied chakra cloak/revoke and self-healing branch, three-headed Kurama.
- Production request validation, learning gates, costs, shared cooldowns, target previews, contextual keys, tooltips and distinct icon families are connected. Group 3/4 retain their existing techniques. Only one submenu is open.

## Verification results

- `scripts/check.ps1 -Mode Targeted`: PASS, including compilation, Roblox type analysis and domain suites. Menu coverage: 3,652 assertions. Dedicated added rules: 103 extra-Rasengan, 20 combo, 28 cloak/three-head checks.
- `tests/naruto-extra-rasengan-runtime.server.luau`: **58 PASS**, via public AbilityService admission. Invalid targets, actual damage pulses, interception, slows, expenses, cooldowns, charge preservation/consumption, ordinary/Sage enlargement, KCM exit and death cancellation.
- `tests/naruto-cloak-threehead-runtime.server.luau`: **65 PASS**, via public admission. Healing ticks, ally protection/movement, nonstacking hero attribute layer, revoke/death cleanup, full-form pair consumption, chakra settlement, +80 attack/+10 armor, expiry and respawn restoration.
- `tests/naruto-combo-runtime.server.luau`: **44 PASS**, via public admission. Oiroke rank gate, 200 mana/shared clone cooldown/wake/expiry, helper 1,000 mana and retained held charge, KCM head followup, full-form pair consumption, projectile damage and death cleanup.
- Real keyboard: group 5 → Q enters KCM II; H then H after 180 ms successfully emits `KuramaHeadBomb`. Ordinary mana is separate from the private Kurama resource. Menu displays 100 Kurama chakra for the head.
- Visual inspection: the three-headed costume displays two additional fox heads using the existing model geometry. Expiry returns the ordinary costume; the lifecycle fixture checks death/respawn as well. New menu labels fit their cards. Clean final session has Naruto level 30, 1,420 HP and 1,945 mana with all supported lines learned; no QA actors, floors or camera overrides survive the Play restart.

## Bugs found and corrected during integration

- Public ability boundary needed the new target shapes and learning-line mapping.
- Unix server timestamps exceed 1e9; extra-Rasengan finiteness validation must reject NaN/infinity, not valid contemporary timestamps.
- Meditation has its own life counter; the Kurama pair bridge now separately captures and validates CombatLifeService LifeId.
- The test sleep record is intentionally removed on wake; fixture assertions were corrected to treat nil as awake.

## Build outputs

- `releases/archive/Naruto-Legend-Development.rbxlx`: SHA256 `FF6E5572D8DB749527BC1CB5F2E727A17D9BFB90ED9759C5D4B794F0A1F2016B`.
- `releases/archive/Naruto-Legend-Game.rbxlx`: SHA256 `E0F0BF763CBB4696430CB99DC42DEB4E0E29EDF1F0C7B5B3D5293FADC838E7F9`.

These are Roblox adaptations of the inspected map's mechanics, not certification of every Warcraft engine interaction. Native inheritance and branch-specific adaptations are documented in the three source audit files. Existing external Roblox asset warnings are separate from these passing gameplay checks.
