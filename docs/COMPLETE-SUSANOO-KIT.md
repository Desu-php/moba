# Complete Susanoo command card and visibility — 2026-11-07

Complete Susanoo remains a buff on Sasuke's existing character, with the same health/damage rules. While form 3 is active, the body and all Sasuke face/hair/sword cosmetics are hidden; only Susanoo geometry is rendered. The portrait frames Susanoo's face. Normal appearance is rebuilt on exit and on the next character after death.

The normal command card is replaced by:

- 1: Susanoo Chidori; M1 consumes its charge on a valid hit.
- 2: Kirin preparation, replaced by Kirin when ready. Existing fire learning, cost and cooldown rules remain.
- 3: Enton / Kagutsuchi arrow (existing form-aware Enton cast).
- 4: Enton Magatama (eight black-flame projectiles).
- 5: End Susanoo, retaining active eyes and technique cooldowns.

All five numeric slots are visible; skill-learning controls are hidden in this form. There are no lightning/fire/eye submenus or letter shortcuts while it is active. Rinnegan techniques and the rejected Bijuu upgrade/Indra/triple arrows remain excluded. Ordinary Susanoo (form 2) keeps Sasuke's regular command card.

Enton and Magatama require eye rank 4 and active Mangekyo (mode 2), with no Rinnegan or beast chakra. Each costs 120 mana; their existing shared Kagutsuchi cooldown is 80 seconds. They retain the same cooldown when changing form. The arrow deals 300 + 3 AGI on first contact, stuns/carries targets and applies the existing black-fire mechanic. Magatama uses the existing eight-projectile fan. Switching into/out of complete form cancels pending Enton preparation and its movement/attack lock; already launched projectiles follow their existing lifetime rules.

The shared kit drives client routing and the network permission gate. SasukeAbilityService independently checks its actual session form. Entering/exiting the complete form closes the previous submenu and cancels target selection. Leaving clears form charges and Kirin preparation/casting without resetting cooldowns. The UI derives the command card from the current living character, so an old character's form cannot carry over through death/respawn.

Validation:

- Targeted pure rules and Roblox source checks passed, including form action isolation and normal-kit restoration.
- `tests/sasuke-complete-kit-runtime.server.luau`: 86 checks passed using live services, covering body/cosmetic visibility, ordinary-action rejection, manual exit, cancellation during Kirin preparation, real 30-second expiry, real death and the normal delayed respawn.
- Original client observation after respawn confirmed normal slot identities, no complete-form panel and no stale target selection. In-form inspection found zero visible Sasuke parts and 40 visible Susanoo parts. The original 1/2/5 layout is superseded by the five-slot layout above.
- `complete-enton-runtime.server.luau` covers actual arrow/magatama casts in form 3/mode 2, costs, both directions of the shared cooldown, damage/carry, eight projectiles, cancellation before arrow launch, and normal death/respawn restoration.
