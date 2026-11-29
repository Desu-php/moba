# Remaining Naruto clone combinations and KCM head

Source: Naruto Legend 1.7A FIX20.3 `map-reference/war3map.j` plus binary `.w3a/.w3u` records. No Six Paths branch is enabled. The new runtime lives in `NarutoComboService`, with pure `NarutoComboRules` and cosmetic `NarutoComboVisual`.

## Head → Bijudama

JASS45781–45823 checks living KCM, rank>1, private chakra100, flag412=0. Entry45927–45953 spends100, creates nlds with A011, stuns Naruto via A0JT rank5 (binary duration2.5s), leaves flag412=1 for .5s, removes the head after another2s, then waits50s before flag reset. Thus reuse52.5s, continuation window .5s, head lifetime2.5s.

The continuation45956–45967 spends another200 private chakra and orders dummy A011. It does not spend Naruto's ordinary mana: nlds has1000 mana and pays its own A011 cost300. The dummy is replaced on each head summon, so the full-form A011 cooldown100 is not applied to the separate head button.

A01129041–29048 redirects the dummy caster to Naruto. Its damage is therefore200 + .1×Naruto's current maximum HP, not the head's1HP. The runtime reuses the existing pure A011 flight rules:2.02s preparation,40WC/.02s,2500 travel budget, contact500, radius1000. Head form identity is captured using the private KCM cast grant; death, round/life change or KCM exit cancels its pending work. A server-owned cast lock prevents movement/M1 while permitting only the head-bomb continuation through its own lock.

UI adaptation: the existing submenu exposes head and immediate cursor followup, instead of the original Escape event. It retains the .5s continuation window.

## Point-target clone Rasenshuriken

A04N source45268–45349 requires an actual eligible shuriken buff, YReal303 (Sage-technique readiness), no full Kurama, and800 mana after the ordinary200 A04N debit. The same cast also starts ordinary rank3/4/5/7 illusion spawning and uses the shared50/46/42/38 cooldown. It does not consume the owner's held shuriken. Book-only states do not qualify.

Helper choreography .5+.5+.3=1.3s; flight40WC/.03s, ending within80WC of target or after1s. After .5s, the area damages87 ticks at .04s. `Trig_pereodic_0_04_Func058Func008A`33119–33127 applies `(450+4×currentSTR)/87` and pulls each enemy3WC per tick. Radius starts550 and increases5 for40ticks to750 (34476–34497). The helper is a noncombat visual duplicate; ordinary illusions remain independently controllable.

## Full-Kurama clone combination

The same A04N creates four ordinary Kurama illusions for200 mana. Source45351–45467 then selects two existing living Ewar illusions within500WC; the newly scheduled .01s burst does not supply these synchronous selections. Two available clones are consumed after .25s, granting `(800+5×STR)/130` per damage tick; otherwise the cast uses `(700+4×STR)/130`. The port chooses only this player's current-life/round Kurama clones and falls back if a reserved clone dies before consumption.

Projectiles launch at1.5s and travel35WC/.03s; first valid enemy within500 triggers the combined area. A flight with no contact ends3.25s after launch. The caster's preparation lock lasts2.75s. The blast lasts130 ticks at.03s; radius687+10×tick, alternating radial displacement follows YReal433. Source STR is captured at cast admission. Damage coefficients and growth are shared by strong/weak versions; visual sphere sizes distinguish the pair-enhanced cast.

The source's final `cripple` order comes from n00A, whose binary ability list is only A0JT/Aloc/Avul/A0JQ; A0JQ is inventory, not Cripple. No damage/speed debuff was invented from an order with no demonstrated ability provider.

## Oiroke / Sexy Jutsu seam

A04N45200–45226 returns early for an enemy unit with clone rankII+:200mana, shared clone cooldown/range2000, no ordinary illusion burst, five decorative figures within120WC for3s. A0IC binary records specify3s ordinary/hero sleep, mana0 on the dummy. Existing `NarutoSleepService.Apply` already creates five noncombat silhouettes and applies3s wakeable sleep. Main integration enables the dedicated ShadowSleep menu/cast route and its shared cooldown; no sexualized character assets are introduced.

## Safety and adaptations

All debit/admission is server-owned; points are finite, in range and over terrain. Only enemy nonstructures take damage. Native attack/universal-damage scripts use the project's existing DamageService policy. Wall-safe displacement replaces Warcraft teleport-through-terrain. No global JASS state is shared between players; each cast captures life, round and form identity. Owner resource/stat mutation and cooldown readiness use the same ordinary clone session as existing summons. Hero appearances, input and distance scaling are Roblox adaptations.

Verification:20 pure contract checks PASS; focused Roblox source types PASS. Live Studio ingress, interactions and visuals are verified by the integrating task rather than claimed from static analysis.
