# Additional Rasengan branches

Source: Naruto Legend 1.7a FIX20.3, local `map-reference/war3map.j` and parsed `war3map.w3a`. No Six Paths grant is used.

| Action | Source and behavior |
|---|---|
| MiniRasenshuriken | A0NJ, JASS6417–6604. KCM I/II's A0HR book. Unit target,120mana/CD60/range2000WC. After.5s, heading is fixed to the target's current position. Spawn50WC at30degrees to heading; travel30WC/.04s, collide with any eligible enemy within100WC of the old position. A missed projectile disappears. On contact, next movement callback starts20 damage pulses/.1s in radius300WC: total200+2STR, snapshot at activation. A0NK explicitly has−40% movement/attack rate. Charge is retained. |
| RasenshurikenEnlarge | Esc branch45775–45925: one upgrade per ready normal shuriken,200mana. Ordinary snapshot base520; Sage-ready snapshot base600. Additional half-second self control. Preserves charge expiry and existing throwing controls. Enlarged charge and projectile are rendered. |
| PlanetaryRasenganAim | ACf3,45991–46034. Explicit map override: mana0/CD10/range600WC, enemy unit. Consumes prepared planetary Rasengan. Stun3.5s; push18WC/.03 for.7s; then350+4currentSTR. KCM I/II required. |

Enlargement changes the melee **self-damage** snapshot to `30*floor((520 or600+4STR)/87)`. The original common victim area still hardcodes `floor((600+4currentSTR)/87)`; this port does not invent stronger victim damage merely from the tooltip. Existing area radius, growth, pull, throw return behavior and ranged no-self-damage remain unchanged. The retained charge stays internally `Rasenshuriken`, with an owned optional `shurikenUpgradeBase` field.

Roblox boundaries: deterministic67 flight steps and20 damage pulses;3-second slow refresh/linger is a bounded aura adaptation (native refresh and linger callback ordering are not reproduced). Slow applies to damaged enemy nonstructures and refreshes at each area damage pulse; poison and other slows remain independent. Displacement respects solid walls. Life/round/KCM identity invalidates pending casts; copied source globals are never used. The source's victim damage types still go through the game's DamageService policy.

Integration: `NarutoExtraRasenganService.Start` takes session/spend/busy/cancelCharge/strength/kcmRank hooks. Forward its Visual event and `RasenshurikenFlight` events to `NarutoExtraRasenganVisual.Handle`; call `Update(now)`/`Reset()`. Pass `cast.shurikenUpgradeBase` as the new final argument of melee and throw `Begin`. The service publishes `MiniRasenshurikenSlowUntil`; locomotion and attack cadence apply a0.6 multiplier while it is live. Call Remove/Reset and StudioResetCooldowns with other Naruto services.

Validation:103 pure admission/form/boundary/damage assertions; targeted Roblox type checks for new service, visual, rules and modified charge/throw/melee modules. Live gameplay validation belongs to the integration pass.
