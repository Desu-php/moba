# Naruto stat source audit

Read-only source inspection completed 2026-11-08. This document records source values and bounded reconstruction claims; it is not an observation of Warcraft gameplay. No Six Paths form is included.

## Evidence identity and extraction

- Map: `C:/Users/dev/Downloads/Naruto_Legend_1_7a_FIX20_3.w3x`, SHA-256 `8c5750f178a7f1d66a4f04e8d0c585168e51f93c924149858fbb8d731193a5c8`.
- Extracted source: workspace `map-reference/war3map.j`, `war3map.w3u`, `war3map.w3a`, `war3mapMisc.txt`.
- Installed Warcraft: `C:/Games/Warcraft III/game.dll`, file version `1,26,0,6401`.
- Native defaults: `C:/Games/Warcraft III/War3Patch.mpq`, SHA-256 `8A12B06367F52B9834246D623D1BD1774BD7DC0B4E43ECE175F5D99B8BC655B2`.
- Native members read with the existing `map-reference/inspect-mpq.cjs` extractor, with its final write loop omitted: `Units/AbilityData.slk` (archive position 10911825), `Units/UnitBalance.slk` (14221820), `Units/UnitData.slk` (14311316), `Units/UnitWeapons.slk` (14430901), `Units/MiscGame.txt` (27155486).
- `Patch_NL_2_0.mix` did not contain these named members in the lookup performed. This is not an exhaustive addon inventory.

## Native constants and map overrides

Native `Units/MiscGame.txt`: `StrAttackBonus=1`, `StrRegenBonus=.05`, `IntManaBonus=15`, `IntRegenBonus=.05`, `AgiDefenseBase=-2`, `AgiDefenseBonus=.30`, `AgiAttackSpeedBonus=.02`, `AgiMoveBonus=0`, `StrHitPointBonus=25`, `DefenseArmor=.06`.

Map `war3mapMisc.txt` overrides agility armor to `.2` (line 2), HP per strength to `20` (line 20), maximum hero level to 30 (line 15), and unit movement limits to 0–600 (lines 16–17). The map does not override the other listed constants. Hero attack damage against hero armor is multiplier 1; spell damage against hero armor is native .70. Damage-type adaptation is outside this stat audit.

All four unit forms use strength as their primary attribute. Attribute progression is STR `floor(16 + 1.4*(level-1))`, AGI `floor(15 + 1.1*(level-1))`, INT `14 + level-1`: level 1 is 16/15/14; level 30 is 56/46/43. Stored growth floats are approximately 1.399999976 and 1.100000024.

Native `UnitWeapons.slk` Hpal, Nrob and Ewar each have `dice1=2`; every mapped Naruto form overrides `ua1s=3`. Therefore ordinary attack damage uses **2d3**, not 1d3 or a fixed +3. Expected mean is +4; range is +2 through +6.

## Unit object rows

Numbers below are object fields before hero attribute contributions. Offsets identify records in extracted `war3map.w3u`. An inherited field means it is absent in the map record and resolved from the native base.

| Form | Object / base / byte offset | HP / mana | Attack base / dice / cooldown / range | Armor / move | Base HP / mana regen |
|---|---|---:|---|---|---|
| Normal | Hpal original / 314506 | 300 / 1300 | 10 / 2d3 / 2s / 50 | 0 / 270 inherited | 1 explicit / .01 inherited |
| KCM I | N01H custom Nrob / 529038 | 300 / 700 | 35 / 2d3 / 1.8s / 0 | 5 / 320 | 1 explicit / .01 inherited |
| KCM II | N00E custom Nrob / 530366 | 300 / 700 | 60 / 2d3 / 1.8s / 0 | 10 / 370 | 1 explicit / .01 inherited |
| Full Kurama | Ewar original / 344011 | 2800 / 1300 | 100 / 2d3 / 2s / 150 | 20 / 375 | 1 explicit / 0 explicit |

Relevant fields: `uhpm`, `umpm`, `ua1b`, `ua1s`, `ua1c`, `ua1r`, `udef`, `umvs`, `uhpr`, `umpr`; all forms set attack damage point `udp1=.5`. KCM Nrob inherits base AGI 15. All forms set STR 16, INT 14 and the listed growth values. Ewar explicitly sets `uhrt=always`, attack weapon `missile`, projectile speed `ua1z=1000`; other forms are melee. A zero KCM object attack range should not be silently represented as a verified source range of 100.

Derived level-30 totals, using each unit row directly, without items or other buffs:

| Form | Max HP | Raw-form max mana | Attack range (mean) | Armor | Move | Attack interval after AGI | Base HP / mana regen per second |
|---|---:|---:|---|---:|---:|---:|---:|
| Normal | 1420 | 1945 | 68–72 (70) | 7.2 | 270 | 2/1.92 = 1.041667s | 3.8 / 2.16 |
| KCM I | 1420 | 1345 | 93–97 (95) | 12.2 | 320 | 1.8/1.92 = .9375s | 3.8 / 2.16 |
| KCM II | 1420 | 1345 | 118–122 (120) | 17.2 | 370 | .9375s | 3.8 / 2.16 |
| Full Kurama | 3920 | 1945 | 158–162 (160) | 27.2 | 375 | 1.041667s | 3.8 / 2.15 |

Normal level-1 totals: 620 HP, 1510 mana, attack 28–32 (mean30), armor1, speed270, interval2/1.3=1.538462s, regen1.8HP/.71MP per second. Morph forms at level1 are only a mathematical projection, not an unlock claim.

## Sage additions

JASS `NarutoSenninModoCast`, lines44343–44362, adds these abilities without changing unit type or primary attributes:

| Rank | Damage | Armor | Max HP | Move | Ability IDs |
|---|---:|---:|---:|---:|---|
| I | +10 | +3 | +150 | +105 | A08O, AId3, A07S, A002 |
| II | +30 | +7 | +200 | +105 | A08T, AId7, A085, A002 |
| III | +50 | +15 | +300 | +105 | A08W, AId0, A07Y, A002 |

Map ability records: A08O offset1248611 `Iatt=10`; A08T1238079 `Iatt=30`; A08W1232122 `Iatt=50`; AId0 original182925 `Idef=15`; A07S1316535 `Ilif=150`; A0851296558 `Ilif=200`; A0021856114 `Imvb=105`. AId3 and AId7 have no damage/armor override, and native `AbilityData.slk` gives DataA1=3 and7 respectively.

A07Y offset1308317 is custom from AIl2, with no `Ilif` override; native AIl2 DataA1=300, matching A07Y's +300 name. The separately modified original AIl2 record has150. Custom records resolve against native base data independently of original-map modifications in the [Warsmash reference loader, MutableObjectData.java lines254–276](https://raw.githubusercontent.com/Retera/WarsmashModEngine/main/core/src/com/etheller/warsmash/units/manager/MutableObjectData.java). This corroborates +300; it is not direct execution proof from Blizzard's engine.

At level30, normal + Sage III gives1720HP,1945mana,118–122 attack,22.2armor,375move. Sage does not itself increase STR/AGI/INT, native HP/mana regeneration, or attack speed. KCM transition code reapplies active Sage at lines44418 and44489, so its additive bonuses survive form changes. The Sage timer removes the listed abilities at lines44314–44323; its visual aura is removed before the actual bonuses expire (lines44309–44312).

## Morph and regeneration behavior

- A017 inherits AEme metamorph but sets `Eme5=0` for all ranks, overriding native AEme's500 health bonus. It supplies alternate unit rows N01H/N00E. Its tooltip also agrees on +25/+50 attack, +5/+10 armor, +50/+100 speed and1.8s attack cooldown versus2s. No extra 500HP is justified.
- A01F inherits ANcr Chemical Rage, but sets `Ncr5=0`, `Ncr6=0`; native attack/move percentages therefore must not be applied again. Its hero duration is30s; JASS44650–44678 spends2500 private Kurama chakra and begins checking buff end after25s.
- KCM entry spends200 private chakra; its timer drains40 per second (JASS44377–44425,44428–44495). These are distinct from mana.
- Full Kurama pulse: JASS66665–66680 adds20HP and20mana to allied nonstructures within400 Warcraft units, including Naruto. JASS66876–66877 requires B03V. Its enclosing condition at66634–66638 additionally requires private Kurama chakra **strictly below `900 + 100*level`**, i.e. below3900 at level30. It is not unconditional passive regeneration and does not add directly to the native unit regeneration stat.
- Native `MiscGame.txt` permits illusions to receive attack, attack-speed, movement and defense bonuses, and restore life/mana. This supports copying stat bonuses to clones; it does not prove every native buff's exact expiration semantics.

## Remaining limits

1. The raw KCM unit's700 base mana is certain; whether native metamorph preserves the original hero's max mana or substitutes that alternate-unit field was not observed in Warcraft. Do not present1345 actual transformed mana as runtime-proven. Current/max HP and mana preservation during entry/exit likewise require a controlled native-runtime observation. Keeping current HP is an adaptation policy, not a source statement.
2. Native attack-speed cap5 was not found in the inspected text/SLK files. It does not affect these unbuffed level1–30 totals (maximum multiplier1.92). Retain the existing shared cap only as an explicit engine/adaptation assumption unless independently verified.
3. This audit covers listed stat objects and form scripts, not every item, aura, attack damage reduction, collision/range interpretation, or undocumented morph/illusion engine quirk. Warcraft unit distances require the game's existing world-unit conversion.
