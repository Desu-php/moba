# Naruto clone forms and LMB shuriken release

Source: extracted Naruto Legend 1.7A FIX20.3, SHA256 `8c5750f178a7f1d66a4f04e8d0c585168e51f93c924149858fbb8d731193a5c8`. Static JASS and object-data comparison; no Warcraft runtime certification.

## Input

A ready Rasenshuriken no longer adds a Q throw entry. LMB throws only with an active Sage-technique or matching KCM grant. Ordinary Naruto's LMB remains the melee Rasenshuriken hit, including its existing self-damage. The server now rejects the old ordinary-form ranged bypass. Source grants A057 to KCM at `war3map.j:46828`; Sage's A0HT book contains A057. Ordinary A013 does not grant it.

## Clone behavior

The server captures the form in NpcBody. Clients reuse a local R15 view for that skin. See [NPC lifetime and profiling](PERFORMANCE.md).

`Clones_Handler` (`war3map.j:123022`) samples the owner on each illusion spawn: B00T gives a small Rasengan, B00L gives a large Rasengan. Actual ordinary/Sage/KCM/paired shuriken buffs are B00L, so their copies hold a **large melee Rasengan**, not another throwable shuriken. Stable KCM and Sage book states have no buff; KCM's initial one-second B00L window is preserved. Each clone can spend its own orb once, independently of later owner charge changes.

`Rasen_attack_klon` (`war3map.j:45479`) damages an enemy nonstructure for `4 × owner level + .3 × owner STR`, consumes the orb, and pushes 600 Warcraft units over .5 seconds. The port uses confirmed contact instead of an attack-intent exploit, credits the owner for spell damage, and pushes away from the clone. Large art does not invent extra damage or Sage AoE. The alternate formula behind YReal[88] has no demonstrated writer in this map, so no mode is assigned that bonus.

| Identity at spawn | Base attack | Base armor | Movement WC | Base attack interval | Native reach WC |
| --- | ---: | ---: | ---: | ---: | ---: |
| Ordinary / Sage Hpal | 10 | 0 | 270 | 2 s | 50 |
| KCM I N01H | 35 | 5 | 320 | 1.8 s | 0 |
| KCM II N00E | 60 | 10 | 370 | 1.8 s | 0 |
| Full Kurama Ewar | 100 | 20 | 375 | 2 s | 150 |

Sage retains its appearance/aura and current stat snapshot. Unit-form base movement, Sage's 105 movement bonus and agility attack-speed adjustment now affect the copies. Full Kurama has larger spacing, navigation footprint and reach, plus animated paws/tails. KCM zero-range native melee is adapted to the Roblox path solver's 2.5-stud contact slot. Clones have armor mitigation and copy current/max HP once.

A03B explicitly specifies 20 seconds, .30 outgoing attack damage, and ×20 incoming damage. `NarutoKageBunshinAct` (`45153`) spawns every .01 seconds; overdue spawns now catch up rather than stretching a burst by frame rate. Rank counts 3/4/5/7 and optional 30 remain. B03V full Kurama retains exactly four (`45239`). Form/aura snapshots persist through owner form exit until clone disappearance. Copies do not inherit resource values, spell grants, cooldowns or cast locks. `agr_nar` (`40494`) excludes illusions: no owner-only 4%-HP shockwave, regeneration aura or Bijudama casting.

## Explicit port boundaries

Native illusion copying of temporary/item bonuses and morph timers is not fully encoded in JASS. Current-game HP/armor/additive Sage bonuses are snapshotted; ordinary attack snapshots the actual hero attack ledger and then applies .30 once. The 8 November [native stat audit](NARUTO-STATS-SOURCE-AUDIT.md) resolved weapon dice to 2d3, agility attack speed to 2%, base armor to −2 and armor reduction coefficient to .06; copies now use these same values as Naruto. Navigation, commands, collision safety, owner-death payload invalidation and life/round safeguards remain adaptations. These are not claimed bit-for-bit Warcraft engine parity.

Ground-target A04N helper-shuriken and paired full-Kurama combinations are distinct manual techniques (`45268–45467`), not autonomous clone behavior; this change does not silently trigger them from ordinary summon commands. Six Paths remains excluded.

## Verification

`CloneForms.spec.luau` covers unit profiles, every supported held-charge marker (including KCM's transient marker), attack intervals, .01-second burst catch-up and illusion factors. `NarutoMenu.spec.luau` covers removal of Q release. `clone-forms-runtime.server.luau` passes 172 production-ingress assertions across normal, Sage, KCM I/II and full Kurama: counts, appearance, snapshot isolation, payload art/one-shot damage, clone-relative push, form exits and expiry. `clone-contact-runtime.server.luau` additionally checks actual KCM/giant navigation-to-contact, normal damage, no inherited AoE and Hold behavior.

Final contact fixture: 17 PASS (189 runtime assertions total), including KCM zero-range contact and giant reach. Pure/type/targeted build checks PASS. Real keyboard Q leaves the held shuriken unchanged and selects no throw; real LMB produces ordinary melee/self-damage, Sage throw and KCM II throw. Input QA extends only its held-charge expiry to allow tool interaction; production duration remains unchanged. Visual checks observed three Sage/Rasengan copies, four full-Kurama copies, and animated clone shoulder/elbow transforms. Both release places rebuilt; Play restarted to remove fixtures and camera overrides.
