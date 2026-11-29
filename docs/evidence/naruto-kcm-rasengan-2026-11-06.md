# KCM Rasengan and selected-unit Rasenshuriken

Source: local `Naruto_Legend_1_7a_FIX20_3.w3x`, SHA256
`8c5750f178a7f1d66a4f04e8d0c585168e51f93c924149858fbb8d731193a5c8`;
extracted `map-reference/war3map.j` and `war3map.w3a`. This supersedes the earlier
blanket KCM Rasengan/A057 runtime gate. It does not certify every Naruto branch.

## Implemented

- KCM I/II admission uses the private active morph identity, not client attributes.
  Held charges and flights cannot survive exit/re-entry, death or round invalidation.
- A014 preparation in KCM opens A0HR continuations. A0DK in KCM opens a book
  (`KcmRasenganBook`); it cannot deliver the ordinary Odama 250 + 3 STR strike.
  Sources: `Trig_Rasen_Actions` 46370–46525, `Trig_Odama_Actions` 46540–46675.
- A0HQ, planetary Rasengan: 1 s preparation, script cleanup after 14 s,
  CD100, single melee target, stun4, damage 350 + 4 current STR after .5 s,
  then 18 WC/.03 s displacement for .7 s. Three small orbs orbit the core.
  Sources: `Trig_RasenRikudo_Actions` 48360 onward and attack block 48800 onward.
- A0HS, Cho Rasen Rangan: unit target range600, CD100; clone prepares1 s,
  pursues at25 WC/.03 s, tests previous position within100 WC, deals
  350 + 4 STR, disappears, then pushes30 WC for23 ticks. No interception by others.
  Sources: 48450–48510, 49123–49140, 49394–49430.
- Aenw self and enemy alternatives are exposed as separate pull/wave buttons
  with one shared CD30. Pull: radius500,20 WC/.03 s inward for1 s,
  damage300 + 2 STR within200, then outward20 WC for.6 s. Wave starts radius200,
  expands10 WC per.03 s and pushes10 WC; damage300 + 2 STR at.8 s within480.
  Sources: `Trig_RanganKugan_Actions` 45590–45680 and `Trig_Rangan_Actions`
  44126–44162. Enemy selection in the original wave does not determine its centre.
- A057 release targets a fighter, range2000 WC, CD30, windup.2 s.
  At release, caster/target positions determine an integer-degree heading
  (R2I truncation), then spawn150 WC forward and move45 WC/.03 s.
  Collision tests the OLD projectile position against the selected unit's current
  XY position within180 WC. Other units and scenery do not detonate it.
- KCM I/II: outward1 s, then return along the same fixed line for1 s. Selected
  target can be hit on either leg. A miss causes no area damage. The golden tether
  follows the caster's hand without steering the projectile.
- Sage non-KCM throw: same selected-unit flight, with an endpoint explosion on
  miss after1 s. Its A0I3 preparation uses radius250; KCM A013 uses radius300.
- Hit: stun4.5 s, .5 s delay, then3.5 s area pulses every.04 s, radius+5 WC per
  pulse for40 pulses, floor((600+4 STR)/87) per victim and pull4 WC per pulse.
  Current STR is read each pulse. No ranged self damage. Area damage uses planar
  distance and does not acquire an invented line-of-sight gate.
  Sources: `Trig_SurikDal_Actions` 47830–48020, `Trig_Surik_DVIG_Actions`
  48150–48236, shared area trigger 48090 onward; A0I3 preparation46678–47010.

## Deliberate Roblox adaptations and unverified inheritance

- Existing Q → X shortcut is retained. The map's original Q → Odama → RS
  sequence remains available; after Odama the upgrade window is1 s. We do not
  claim the shortcut's total cost/availability is the native Warcraft UI sequence.
- Additional mana for A057/A0HQ/A0HS/Aenw is **0 by explicit Roblox policy** after
  paid preparation. Their complete native SLK inheritance was not available in
  the extracted map; absence of `amcs` is not evidence of native zero cost.
  Original parent-object edits are not assumed to be custom-object inheritance.
- KCM + Sage retains this KCM normal-RS route. Native advanced spellbook variants,
  Rikudo magnet/boil branches, large/double RS and Sasuke combination are separate
  work, not silently mapped to this normal projectile.
- Fixed per-cast timer phase means33 outward and33 return movement ticks, and
  88 area pulses; Warcraft global timer phase could differ by one tick.
- A returning miss removes its visual immediately at2 s, rather than leaving
  the original stationary dummy for4 extra seconds. Clone pursuit is capped15 s.
- Displacement respects Roblox solid walls and preserves character ground height.
  Native fly-height manipulation/destructible removal is not reproduced.
- No unverified late `stwp`/ANso item effect is invented. Existing melee RS
  self-damage behavior remains separate from the throw.
- Studio `refresh` now refills the separate Kurama resource as well as mana;
  `nocd` alone does not grant resource. These helpers stay Studio-only.

## Validation

Targeted domain suites and complete Roblox source type analysis pass. New pure
assertions cover the KCM book not being an Odama melee strike, branch consumption,
expiry, shared cooldown, heading truncation and outbound/return endpoints.

`tests/kcm-rasengan-runtime.server.luau` runs through the real AbilityService in a
normal server Script context. 63 checks passed in Studio, including learning,
KCM II, both preparation routes, planetary holding, mutually exclusive choice,
clone damage formula, pull damage, shared cooldown, rejecting a point throw
without losing charge, no interception, hit, miss, return hit, no self damage,
immediate exit cancellation (independent of KCM's deferred resource tick), rejection
of spoofed replicated mode attributes, exact planetary melee damage without extra
M1 damage, non-KCM endpoint detonation/radius250, and concurrent independent casters.
Client output contained no errors. Visual review confirmed three orbiting spheres,
a readable blue core and chakra currents without the previous white overexposure.
The fixture is not referenced by either release project.
