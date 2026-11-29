# Naruto five-group command card

This replaces the simplified five direct-cast buttons with five numeric groups, matching the Sasuke navigation model. Only one submenu can be open. Press its number again or Escape to close it. Ctrl+1–5 and the plus buttons learn the corresponding source lines.

| Group | Playable keys |
| --- | --- |
| 1 — Rasengan | Q normal, E Odama, R Rasenshuriken. Sage: F targeted Rasengan, T Cho Odama, G paired Rasenshuriken. KCM: H planetary, J clone attack (source A0HS Cho Mini Bijudama), Y Kyugan pull, U Rangan wave. Held eligible KCM charge: T mini shuriken; held planetary: F directed strike. Held ordinary/Sage shuriken: F enlargement once. |
| 2 — Clones | Q summon; E select an attack target; R follow; F hold. T Oiroke from clone rank II. G helper shuriken with Sage-ready held shuriken, or G paired volley in full Kurama. Commands also apply to Gamakichi. |
| 3 — Gamakichi | Q summon, E oil, R adult sword channel. |
| 4 — Sage | Q direct activation, E meditation preparation, R return meditation-clone chakra. |
| 5 — Kurama chakra | Q KCM entry/exit or full-form Bijudama, E active KCM dash, R full Kurama, T chakra conversion. KCM II: F cloak area, H fox head then H again within 0.5s fires at current aim. G revokes owned cloaks. Full Kurama with two meditation clones: E three-headed form. |

Only rank/form/charge-compatible branches appear. A held shuriken hides preparation buttons. Release uses LMB only in Sage/KCM; Q is never rebound to throw. Ordinary melee shuriken retains LMB contact, without a false ranged button. Source preparation costs, server grants and cooldowns remain authoritative. Full Kurama hides handheld Rasengan actions. Existing clone rank/mass-count and summon mechanics are preserved.

KCM learning caps at rank II (levels 13/20). The server clamps legacy learned rank III to II for current morphs, disables Hagoromo progression, and rejects Six Paths actions through the production allowlist. The Studio `rikudo` shortcut cannot bypass this. Historical pure domain/source records remain available for reference, but do not grant live actions.

The main HUD and tooltips use the new numeric routing. Ability messages sit above either hero's open deck, and command hints refer to the current clone menu. Death, hero change and respawn close the deck and clear target selection. Existing Sasuke ordinary/complete decks are retained.

## Added source techniques

The user approved the remaining non-Six-Paths list. Mini Rasenshuriken A0NJ, Odama/Cho Odama shuriken enlargement, Kyubi head/Bijudama, cloak sharing, point-target clone combinations, directed ACf3 planetary continuation, Oiroke and three-headed Kurama are now playable. Three-headed Kurama uses full Kurama and two real meditation clones; it does not grant Rikudo. See NARUTO-EXTRA-RASENGAN.md, NARUTO-COMBO-TECHNIQUES.md and NARUTO-CLOAK-THREEHEAD.md for source-specific costs, timers and adaptations. Oiroke/helper/full-form combinations share the ordinary clone cooldown. Enlarging a shuriken preserves its LMB release and source damage behavior.

## Verification

`NarutoMenu.spec.luau` covers all combinations of supported forms and charge variants, unique hotkeys, quick preparation stages, hero isolation and the KCM II learning cap. Updated existing routing/progression tests retain Sasuke regression coverage. `naruto-menu-runtime.server.luau` exercises production cast admission, commands, summon techniques, meditation, KCM, full Kurama, excluded actions and life cleanup in Studio. Real keyboard verification covers main/submenu switching, ordinary Rasengan, clone hold, KCM II entry/exit, planetary selection and automatic paired shuriken preparation.

The original grouped-menu verification passed Targeted checks, 2,737 menu assertions and 29 production runtime assertions. The additional techniques have dedicated pure and Studio fixtures: NarutoExtraRasengan, NarutoCombo, NarutoCloakThreeHead, and matching naruto-*-runtime.server.luau files. Current integration results are recorded in NARUTO-EXTRAS-VERIFICATION.md.
