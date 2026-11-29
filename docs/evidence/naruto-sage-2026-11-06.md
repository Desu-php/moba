# Naruto Sage branches — 2026-11-06

Reference: extracted `../map-reference/war3map.j` and `war3map.w3a` from Naruto Legend 1.7A FIX20.3, map SHA256 `8c5750f178a7f1d66a4f04e8d0c585168e51f93c924149858fbb8d731193a5c8`. Selected object fields were re-extracted to ignored `build/sage-objects.json`.

## Implemented

| Branch | Source | Port behavior / controls |
|---|---|---|
| A0I2 targeted Sage Rasengan | JASS 45077–45114; grant 46410–46426; w3a CD10/range400 | Prepared ordinary Sage Q → Q C → enemy → LMB. Closes distance, stun3.5, caster lock1, damage `150 + STR + 10 × level` at1.5. Consumes charge. |
| A0HO Cho Odama | Grant 46634–46648, requires303 and level16 (46552–46560); 46037–46105, 46218–46320, 49208–49225, 49349–49396 | Sage Q Z → ready → Q N → point → LMB. Grant lasts9 after Odama readiness. Range600, CD40. Forward25 per.03 for at most.7; when old position is within100 of point, impact at100 forward, radius450, `90+.8STR`, stun4. Eight pulses at.5 intervals, each `45+.4STR`. Source busy at most5.2. |
| A013 → A0HT selection | 46763–46790 | Sage-ready X opens a59-second selection state instead of directly preparing a projectile. No melee payload or visible ball in selection state. Opening retains A013 cost200/CD60. |
| A0I3 normal shuriken | 46908–47026; w3a cost200/CD60 | Q J from selection. Separate200 cost/CD60,1.3 preparation,15 charge lifetime, radius250→450. Uses existing targeted throw; no caster damage on throw. |
| A0HU paired shuriken | 47077–47200; w3a cost500/CD60; throw47975–48026; shared area48282–48308 | Q K from selection.500 cost/CD60,1.3 preparation,15 lifetime. Four preparation helpers outside KCM, two hand discs, paired flight, **one** common area. Initial radius300, scale140 gives30 growth ticks →450. Common area formula stays `floor((600+4*floor(STR))/87)` per.04 pulse,3.5 duration, pull4. No artificial doubled damage. |

Pair trajectory uses original primary old-position collision query against selected target; secondary is visual, not a second hit source. Initial discs are120 at±60°, then run along100-forward origin with accumulator1+45/tick and lateral±50. Miss detonates after1 outbound second. Unlike ordinary KCM A013, this branch does not return. Melee fallback keeps the original pair self-damage snapshot base600; normal A0I3 uses250 initial radius.

Mode already had rank preparation10/7/4, stat layers,51-second cleanup,47-second aura,200/350/500 instant mana restoration for non-meditation casts, meditation clones and independent KCM interactions. These remain intact. A selected charge is distinct from the Sage stat layer; branch grants are checked server-side. KCM cancellation still revokes charges owned by its cast identity.

Presentation: two held spheres for ordinary Sage Rasengan, paired wind discs for A0HU, two/four formation helpers, growing Cho sphere, two supporting clones, expanding impact rings, held/strike arm poses. Menu labels and descriptions explain the extra selection and costs. Existing family layout fits ten Q choices in its twelve slots.

## Explicit adaptation boundaries

- A0I2/A0HO omit native `amcs`. Extra cost0 is a **Roblox policy**, not proven Warcraft inheritance. A013/A0I3/A0HU explicit costs are preserved independently.
- A0I2 stops3 studs before the victim and requires an unobstructed character-volume path instead of overlapping the victim with pathing disabled. Cho uses collision-safe ground movement and terrain-height checks; it does not disable Roblox collision or fly through walls. A blocked/unreached Cho endpoint does not invent an impact.
- Existing expanded base Q upgrade window is retained. Original Odama has a one-second upgrade slot; the Q shortcuts remain the established Roblox interface.
- Deterministic per-cast timers and ownership replace shared Warcraft globals. Scheduled damage cancels on death, respawn or round invalidation. The existing explicit88-pulse convention for3.5/.04 is retained.
- Sage rankIII HP300 / provisional armor and meditation initial mana policy remain documented in `NARUTO-MODE-PARITY.md` and `MeditationState`. This change does not certify native morph inheritance.
- Hagoromo-dependent A0HV and other Rikudo extensions are outside this ordinary Sage branch implementation. No claim that every Naruto ability has reached complete parity.

## Validation

- Production source and domain checks: `scripts/check.ps1 -Mode Targeted`, including existing Sage, Meditation, KCM, Rasengan and input suites.
- `tests/sage-branches-runtime.server.luau` exercises the actual production ingress/services, not an isolated MCP module cache. RankIII activation takes its real4seconds; subsequent branch cases extend the Sage deadline only to avoid timing dependencies. Covers charge ownership, invalid target, expenditure, action locks, eight Cho pulses, ally/tower exclusion, level/window gates, selection lifetime, insufficient mana, mutually exclusive branches, paired single-area throw, ordinary route preservation, expiration and death cancellation.
- **61 runtime assertions PASS**. Real client controller/remote sequence Sage → Q → X → paired selection: **PASS**. Client error log empty. Failed intermediate fixtures were corrected to respect the ingress rate limit and wait out the ordinary shuriken's preparation stun; production checks were not bypassed.
- Visual inspection caught and fixed an omitted variant whitelist entry: Cho and paired charges now render their actual geometry rather than the base orb. Final paired screenshot shows two separated wind discs and a clear face/hand silhouette. Cho visual check: two support clones, core diameter14.75 studs after.8seconds. Ten Q menu labels all report `TextFits=true`; menu inspected on screen.
- Final source checks PASS after the visual fixes; `git diff --check` clean. Action facing was also aligned to the cast direction. This final orientation-only adjustment does not alter the tested damage/timing rules.
- Both local Rojo release files rebuilt. Runtime fixtures are excluded from both projects.
