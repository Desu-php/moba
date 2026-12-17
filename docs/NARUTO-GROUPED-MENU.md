# Naruto ability bar

Slots 1, 4 and 5 toggle spellbooks. Selecting a different book switches to it. Keys 2 and 3 and their HUD icons summon clones and Gamakichi directly without closing the current book.

| Group | Playable keys |
| --- | --- |
| 1 — Rasengan | Q Rasengan, E Odama, R shuriken. Sage uses F strike, T Cho Odama, G paired shuriken. KCM uses T mini shuriken, F planetary with automatic targeting, G mini bomb, Z pull and X push. Combined Sage and KCM puts paired shuriken on C. Held shuriken uses F enlargement and G clone assist in Sage. |
| 2 — Clones | Direct summon. Clones choose their targets automatically. The helper shuriken and full Kurama volley remain on 1 → G. |
| 3 — Gamakichi | Direct summon. Gamakichi uses oil automatically and gains sword attacks as an adult. |
| 4 — Sage | Q direct activation, E meditation preparation, R return meditation-clone chakra. |
| 5 — Kurama chakra | Q KCM entry/exit or full-form Bijudama, E active KCM dash, R full Kurama, T chakra conversion. KCM II: F cloak area, H then LMB to aim the automatic fox-head bomb. G revokes owned cloaks. Full Kurama with two meditation clones: E three-headed form. |

KCM finishers prepare a missing base charge through the regular cast queue. G and T lock the selected enemy on confirmation. Z and X require an ordinary charge and share a cooldown. Press F once for Planetary in KCM or the Sage strike in Sage mode. Sage T prepares Rasengan and Odama for Cho Odama. Targeting opens automatically when the selected charge is ready. Confirm the enemy or point with LMB. RMB cancels aiming and keeps the charge. The fixed KCM rows are Q E R T and F G Z X.

Only rank/form/charge-compatible branches appear. A held shuriken keeps Q, E and R in place and shows compatible follow-ups. LMB throws in Sage or KCM. Ordinary melee shuriken retains LMB contact, without a false ranged button. Source preparation costs, server grants and cooldowns remain authoritative. Full Kurama hides handheld Rasengan actions. Existing clone rank/mass-count and summon mechanics are preserved.

KCM learning caps at rank II (levels 13/20). The server clamps legacy learned rank III to II for current morphs, disables Hagoromo progression, and rejects Six Paths actions through the production allowlist. The Studio `rikudo` shortcut cannot bypass this. Historical pure domain/source records remain available for reference, but do not grant live actions.

The main HUD and tooltips use the new numeric routing. Ability messages sit above either hero's open deck, and slot 2 summons clones directly. Death, hero change and respawn close the deck and clear target selection. Existing Sasuke ordinary/complete decks are retained.

The HUD uses 23 icons from Naruto Legend FIX20.3 for 34 actions. NarutoIconData records the Warcraft III ability IDs. Commands without separate artwork reuse the corresponding technique icon.

## Added source techniques

Mini Rasenshuriken A0NJ, Odama/Cho Odama shuriken enlargement, Kyubi head/Bijudama, cloak sharing, point-target clone combinations, directed ACf3 planetary continuation and three-headed Kurama are now playable. Three-headed Kurama uses full Kurama and two real meditation clones; it does not grant Rikudo. See NARUTO-EXTRA-RASENGAN.md, NARUTO-COMBO-TECHNIQUES.md and NARUTO-CLOAK-THREEHEAD.md for source-specific costs, timers and adaptations. Helper and full-form combinations share the ordinary clone cooldown. Enlarging a shuriken preserves its LMB release and source damage behavior.

## Verification

`NarutoMenu.spec.luau` covers all combinations of supported forms and charge variants, unique hotkeys, quick preparation stages, hero isolation and the KCM II learning cap. Updated existing routing/progression tests retain Sasuke regression coverage. `naruto-menu-runtime.server.luau` exercises production cast admission, commands, summon techniques, meditation, KCM, full Kurama, excluded actions and life cleanup in Studio. Real keyboard verification covers main/submenu switching, ordinary Rasengan, direct clone summoning, KCM II entry/exit, planetary selection and automatic paired shuriken preparation.

The original grouped-menu verification passed Targeted checks, 2,737 menu assertions and 29 production runtime assertions. The additional techniques have dedicated pure and Studio fixtures: NarutoExtraRasengan, NarutoCombo, NarutoCloakThreeHead, and matching naruto-*-runtime.server.luau files. Current integration results are recorded in NARUTO-EXTRAS-VERIFICATION.md.
