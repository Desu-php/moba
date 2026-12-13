# Match pacing: 20–30 minute target

Balance pass: 2026-11-15. This is an initial tuning profile, not a measured 5v5
duration distribution or a hard 30-minute timeout. Victory still requires core
destruction. A sufficiently even or passive match can run longer.

## Findings in the existing game

- Every core required all nine towers to die, making a successful lane push
  insufficient to finish a match. Lane AI also diverted toward remaining side
  towers after clearing its route.
- Level 30 requires 23,200 XP. A three-unit wave previously gave 100 XP every
  20 seconds: over 77 minutes at perfect lane exposure, excluding travel and
  other XP sources. Nearby allies each receive full XP; it is not divided.
- Hero respawn was four seconds at every stage. Winning a late fight left very
  little time to damage the base before defenders returned.
- Minion combat stats never grew. Waves became progressively less relevant
  against leveled heroes, and there was no late-game siege pressure.
- The current shop has three permanent items costing 550 gold total. It is not
  a full late-game item economy; multiplying all gold rewards would saturate it
  immediately. This pass doubles passive income only.

## Implemented profile

| Mechanic | Previous | Current |
| --- | --- | --- |
| Core shield | All nine enemy towers | Clear one lane (three towers in Classic, one in SingleLane) |
| Inner tower shield | Earlier towers in its lane | Preserved |
| XP per full lane wave | 100 | 325 / 400 / 500 / 575 / 650 |
| Jungle kill XP | 50 | 250 |
| Hero kill / assist XP | 150 / 50 | 450 / 200 |
| Passive gold | 30/minute | 60/minute |
| Hero respawn | 4 seconds | 6 + completed match minutes, capped at 35 seconds |
| Melee / ranged movement | 10 / 9 studs per second | 12 / 12 |
| Minion growth | None | Melee units have 360 HP and ranged units have 330 HP. Base damage grows by 15% every three minutes for up to ten steps |
| Waves on a breached lane | Ordinary units | New attacking units keep their HP and gain ×1.5 base damage |
| Incoming core damage | ×1 throughout | ×1.25 at 15m, ×1.5 at 20m, ×2 at 25m, ×3 from 30m |

The siege multiplier applies only to damage received by the core after normal target validation.
Lane minions use their original damage against towers. Each tower limits concurrent
attackers to the starting wave composition. Every team sends three melee units and
one ranged unit per active lane throughout the match. At 0/6/12/18/24 minutes
the wave pays 85/105/130/150/170 gold. Rewards are fixed at spawn. The active
cap stays at 108 and both teams wait for space for a complete wave.
Against another lane minion, melee attacks add 32 damage and ranged attacks add 48
after growth and breach scaling. Opening hits deal 40 and 60 respectively. This bonus
never applies to heroes, summons, jungle units or buildings.
Towers deal 60, 90 and 120 damage to lane minions, killing a full-health unit
in six, four and three hits respectively.

The HUD shows respawn seconds and the current siege multiplier. Core protection
replication uses the same authoritative decision as damage validation. Match
completion logs `[MatchPacing] duration=... waves=... winner=...` for later tuning.

## Deterministic progression checks

`tests/MatchPacing.spec.luau` uses the actual reward allocator, wave composition,
and level thresholds. Missed waves are distributed evenly. These scenarios assume
35 seconds between spawn and XP, no kills, no jungle, and no other XP sources.

| Lane XP received | Level 30 reached |
| --- | --- |
| 60% | 27:40 |
| 70% | 24:40 |
| 80% | 22:40 |
| 100% | 19:00 |

These numbers measure progression, **not match length**. Player decisions, wave
survival, skills, travel and objective pressure determine when the core falls.
Hero damage and individual ability cooldowns were not globally accelerated.

## Verification and remaining playtest

- 51 pure Luau test suites passed; the pacing suite has 41 checks covering clock
  boundaries, lane shields, growth caps, respawn caps, shared XP and terminal state.
- `scripts/check.ps1 -Mode Full` passed syntax, domain tests, Roblox source and
  existing fixture type checks, and fixture builds. Final pacing tests also ran
  independently. Existing lint warnings remain; there were no type errors.
- `match-pacing-qa.project.json` builds a separate one-player Studio fixture.
  It advances the test match clock to 25 minutes and checks real service wiring:
  structure-only siege damage, lane shield removal, replicated protection,
  spawned elite stats, unchanged shared templates, late respawn and terminal win.
  The fixture is excluded from both release projects.
- No Studio instance was connected during this pass. The new runtime fixture,
  physical minion push and HUD have not been executed/visually reviewed here.
  No completed 5v5 games or measured duration claims are recorded.

Open `build/match-pacing-qa.rbxlx` and use solo Play for the service fixture;
success is `Workspace.MatchPacingStatus = "PASS"`. The tier/physical lane scenario
is `build/tower-tiers-qa.rbxlx` with solo Play. Use a fresh session for each.
For normal local play, open `releases/Naruto-Legend.rbxlx`.

Before calling the duration target validated, play balanced, snowball and defensive
5v5 matches. Record match duration, first tower/core exposure times, hero levels at
10/20 minutes, time from won teamfight to objective, and stalls at the NPC cap.
Tune `MatchPacingConfig` from those observations. Start with 20–30 minutes as the
normal-match target and explicitly track early stomps and games exceeding 30.
