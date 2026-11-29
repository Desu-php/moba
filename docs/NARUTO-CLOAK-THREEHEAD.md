# Chakra cloak and three-headed Kurama

Implemented server adapters: `NarutoCloakService`, `NarutoThreeHeadService`; pure rules `NarutoCloakRules`, `NarutoThreeHeadRules`. Client visuals: `NarutoCloakVisual`, `NarutoThreeHeadVisual`. These branches do not require Six Paths.

## Source evidence

Map/hash and installed native1.26 archive identity are recorded in `NARUTO-STATS-SOURCE-AUDIT.md`. This pass read `map-reference/war3map.j`, `war3map.w3a`, and `Units/AbilityData.slk` from that native archive. Neither map nor Warcraft process was modified or executed.

| Ability | Object record byte offset | Native/explicit values |
|---|---:|---|
| A0JW chakra handover, custom ANcl | 578877 | No mana/range overrides; native ANcl Cost1=0, Rng1=500. Map cooldown1, Ncl2=2 point target. JASS radius200. |
| A0FT, custom AIsr | 800559 | isr2=.35:35% spell resistance. Native AIsr is the spell-resistance item ability. |
| A092, custom Aasl | 1222826 | Slo1=.10, area10, target=self. Native DataB1=0: no attack-speed bonus. |
| Asp5, original | 9465 | Native code Asph, sphere cosmetic. Map artwork ChakraBiju.mdx; no invented extra resistance. |
| A0KP, custom ANcl | 548354 | Native mana0, explicit range0, cooldown600. |
| A0KR, custom AId5 | 547695 | Idef10. |
| A0KQ, custom AItx | 547978 | Iatt80; attached three-headed visual model. |

JASS44565–44642: cloak is cast while the KCM sharing trigger is enabled. It refreshes the group timer to100 seconds; applies abilities to eligible allies except the caster, plus15STR and15AGI only to heroes. Each recipient costs4 private Kurama chakra per resource second. Current source filters (4209–4231) exclude dead units, structures, illusions, Hpb2/Huth, special identities and Susanoo units.

Self-use is different: immediate350HP, another350 at each of the next two one-second ticks, with61-second self lockout. The tooltip's150HP is stale; executable JASS44569–44580 and44608 uses350. Self-use does not add a cloak grant or its chakra drain. It calls `RemoveAmaterasu(caster,25)`, whose narrow implementation at10763–10781 removes black-fire buffs and black-fire helper units in that radius; no generic debuff cleanse is implied.

JASS44690–44714 manually cancels owned cloaks, with2-second input throttle. Resource logic at66621–66638 and66864–66879 bills on the existing one-second phase, and skips that enclosing phase when private chakra is at/above `900 +100*level`. The adapter delegates count and billing to KCM; it has no second independent timer charging chakra.

JASS44720–44725 kills the two stored Kurama meditation clones, removes A0KP and adds A0KR/A0KQ. Clones are created by meditation while full Kurama is active (44774–44785), have35-second lifetime, and return their accumulated ordinary mana through the existing clone-death settlement. The activation grants80attack and10armor until full Kurama ends (44672–44673 remove both). It does not extend the30-second form, generate a new health bonus, or require Six Paths.

## Runtime ownership and adaptation

- IDs: `ChakraCloak`, `ChakraCloakCancel`, `KuramaThreeHead`. All services implement Start, IsAbility, TryCast, Update, Ready, Busy, Remove, Reset, StudioResetCooldowns and a Visual BindableEvent. Visual modules implement Event/Update/Clear.
- Cloak hooks: `busy`, `kcmRank`, `spend`, `applyCloakStats(model,grantId,str,agi,speedMultiplier)`, `removeCloakStats(model,grantId)`, `setSharingCount(player,count)`, `cleanseAmaterasu(model,radiusStuds)`. Mana cost is zero. `ModifyIncoming` is an additive DamageService callback:35% resistance for spell kinds, excluding explicit Attack and Pure kinds. Parent integration owns the native stat layer and resource-phase plumbing.
- Cloak ownership is per player/life/round, and each recipient grant has a unique ID. Removal releases exactly that grant. Multiple Naruto owners are an adaptation absent from the map's singleton globals: attribute/speed layers and resistance do not stack. Separate owners still pay for their own recipient grants.
- Grant duration uses one owner timer refreshed to100seconds; it avoids duplicate timer acceleration in the original shared-global implementation. Death, round changes, removal and insufficient resource revoke owned grants. KCM exit alone does not imply a source group wipe; the source's sharing timer can continue outside KCM.
- The unit filter maps actual Roblox structures/illusions and SusanooForm>=2 to supported game identities. Original special units absent from this game are not invented.
- ThreeHead hooks only require `busy(player)`. `MeditationCloneService.ThreeHeadPair` validates two current owner/life/round nmbg-equivalent clones. A synchronous preflight/claim/consume prevents reuse; the normal settlement credits their mana once. Expired/dead clones do not qualify. It is not a combat-clone conversion.
- The bridge retains two distinct life identities: Meditation's private session generation and the captured character `CombatLifeService` LifeId. Both are checked; the exported Kurama pair uses the latter. Comparing those independent counters directly was caught by the public-ingress Studio fixture and corrected.
- Three-head cooldown uses the native600-second field, retained across death, reset with the round; the source tooltip says once per form. Native ability remove/re-add cooldown behavior was not runtime-observed. The600-second retention is the explicit existing domain policy.
- Replication: `ChakraCloakCount`, recipient `ChakraCloakActive`, `KuramaThreeHeadActive`, `KuramaThreeHeadAvailable`, and Ready timestamps. Visuals add a red chakra cloak and duplicate the existing curated Kurama head/eyes/markings into two animated side heads. They do not change hitboxes or collision.

## Verification

New pure suite `NarutoCloakThreeHead.spec.luau`:28 passing checks (native admission, range/replay/form rejection, resistance kinds, self grants, two-clone admission, zero cost, mana settlement plan,80/10 bonus, cooldown/death/round behavior). Existing Kurama64 and sharing52 pure checks also pass. Six affected server/client modules compile and pass Roblox LSP analysis. Studio animation/gameplay verification remains the parent integration's responsibility; this subtask did not operate Studio.
