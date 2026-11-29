# Sasuke eyes controls

Implemented 2026-11-07 for the five-button loadout.

- Main 4 toggles the strongest learned eye mode. Ranks I/II use Sharingan; III uses Mangekyo; IV uses Eternal Mangekyo. The label and icon change automatically. Learning an upgrade while eyes are active upgrades the mode without toggling it again.
- Main 5 opens the shared techniques deck. Opening 1, 2 or 5 replaces the previous deck. Letters only act inside an open deck. Main 3 remains Aoda.
- Ctrl+4 or the plus on slot 4 learns the eye tree. Slot 5 has no separate learning action. The existing adapted hero-level thresholds are 1, 7, 13, 19. The map explicitly supplies a six-level learning interval; its first required level is inherited, not independently confirmed here.
- Rank I: no submenu techniques. Rank II: Q Genjutsu. Rank III: E Amaterasu and T Extinguish are added. Rank IV: R Kagutsuchi, F Ribs, G Susanoo, C Complete Susanoo are added. B Magatama appears with Susanoo; H Susanoo Chidori appears with Complete Susanoo.
- Active eyes are required for eye techniques. Drain remains 10 chakra/s for Sharingan and 12 for Mangekyo/Eternal; ribs add 4. The attack proc remains 18/21/24/27 percent, with 1.5 agility bonus damage. Genjutsu lasts 3 seconds with Sharingan, 4 with Mangekyo/Eternal.
- Turning eyes off removes Susanoo and stops drain. Technique cooldowns survive off/on. Chakra depletion shuts eyes down. Rank V and Rinnegan actions are unavailable through both the live kit and the Sasuke service.

Source evidence: `map-reference/war3map.w3a`, A08G describes the rank progression and learning interval. Spellbook A01J contains A0H4/A0GV (Amaterasu/extinguish). A01N contains A0GU/A0H4/A00Q/A02G/A045/A0GV (Enton, Amaterasu, ribs, Susanoo, Complete Susanoo, extinguish). `war3map.j` lines 108956–109040 select these spellbooks. Key placement and automatic mode replacement are the requested adaptation.

Validation: targeted pure/Roblox checks; temporary Studio fixture `tests/sasuke-eyes-runtime.server.luau` passed 38 checks, including learning, automatic upgrade, genjutsu duration, active-mode gates, form cleanup, retained cooldowns and chakra depletion. Real keyboard checks confirmed 4/5, rank-II/III/IV menu contents, mutual exclusion with fire/lightning and G revealing B.

Follow-up: Amaterasu Wall was removed from the live kit. Amaterasu now spreads to nearby units including allies and its caster; see `AMATERASU-SPREAD.md`.

Complete Susanoo follow-up: it now hides Sasuke and replaces the entire main command card with 1 Chidori, 2 Kirin, 5 End Form. Ordinary menus return on exit/death/respawn. See `COMPLETE-SUSANOO-KIT.md`; the earlier H entry describes the superseded menu arrangement.
