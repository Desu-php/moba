# Simplified Rasengan controls — 2026-11-06

User feedback: preparing Rasengan / Rasenshuriken had become cumbersome after the Sage spellbook was exposed as extra menu operations.

Keyboard now requests the desired final technique:

- Q: Rasengan, without opening the family menu.
- Z: Odama; creates the base charge when necessary.
- X: normal Rasenshuriken; creates the base charge and, in Sage, opens A0HT and selects A0I3 automatically.
- Shift+X: paired Rasenshuriken in Sage; creates the base charge and selects A0HU automatically.
- Shift+Q: advanced family menu. Other families and Sasuke retain their existing bindings.
- LMB remains melee / targeted throw. While an automatic shuriken chain is running, LMB cannot accidentally spend the intermediate Rasengan as a melee hit. The player presses LMB after preparation to choose and confirm the throw; there is no automatic targeting or delayed auto-fire.
- Escape / RMB / focus loss cancels future automatic steps. An already accepted cast remains paid and usable, rather than receiving a refund or being silently removed.

Only client input/presentation changed. Every stage still goes through existing server admission, costs, cooldowns, rank, form and lifetime rules. A fresh ordinary shuriken costs300 total, Sage normal500, Sage paired800. The current held charge contributes to the chain instead of being charged again. Preflight checks the currently replicated total mana/cooldowns; the server remains authoritative if resources change afterward.

`RasenganQuickCast` describes valid routes. `AbilityController` sends them sequentially, observes Result plus matching cast/variant attributes, spaces requests by.36seconds, deduplicates repeats and discards stale work. Q→X works before the base request is sent, during its acknowledgement, or when Result leads attribute replication. The preparation countdown is visible in the HUD.

Validation:

- 20 pure routing assertions PASS; included in targeted checks.
- 23 production client/server checks PASS: direct requests, immediate Q→X, acknowledgement delay, repeat suppression, full costs, insufficient mana, future-stage cooldown preflight, automatic Sage book selection and paired preparation.
- Actual Shift+X keyboard input reaches `RasenRenShuriken / Holding` without opening a menu.
- Actual X then Escape after100ms leaves only the already accepted base Rasengan; no later upgrades/debits occur.
- Targeted type/domain/build checks PASS. Both local release files rebuilt. QA scripts/remotes exist only in the disposable Play session and are cleared before returning control.
