# Five direct abilities — 2026-11-06

The live client uses SimpleAbilityKit instead of the legacy family menus. Q/E/R/F/C and 1/2/3/4/5 are equivalent. Shift and Alt do not cast keyboard abilities; Ctrl+1–5 learns the line associated with the visible slot. Clickable + buttons use the same mapping. Text entry, menus, death and hero selection block input.

| Slot | Naruto | Sasuke |
|---|---|---|
| Q / 1 | Rasengan (Odama automatically at rank II+) | Chidori |
| E / 2 | Rasenshuriken | Gokakyu |
| R / 3 | Shadow clones; repeat recalls combat summons while clones live | Aoda; repeat asks adult Aoda to guard self |
| F / 4 | Gamakichi | Genjutsu |
| C / 5 | Sage mode | Susanoo |

Naruto slots 1 and 2 improve the same Rasengan line. Sasuke slots 4 and 5 improve the same eyes line. Existing unlock levels, preparation stages, cooldowns and costs remain. Rasengan and Rasenshuriken share their existing charge/preparation resources; these are not five independent cooldown systems. No alternate loadout selector is included in this first fixed-kit version.

The Naruto auto-preparation queue preserves server admission at each stage, full costs and cancellation. M1 cannot spend an intermediate charge while the queue runs. Base-form Rasenshuriken now permits a targeted throw using the existing projectile/area mechanics, rank III, live charge, cooldown and target checks; this is an intentional gameplay adaptation. It does not auto-fire. Gamakichi already has autonomous oil/chopping behavior.

Genjutsu and ordinary Susanoo no longer require eye toggles. Rank gates remain II and IV. Genjutsu duration, range and wake slow follow learned eye rank. No persistent eye mode is started, so there is no hidden eye-mode chakra drain or extra Sharingan attack proc. Susanoo retains its initial cost and per-hit defensive chakra expenditure. Other Sasuke forms and alternate ultimates are not in this kit.

AbilityService rejects removed player actions, including old mode toggles, advanced branches and manual summon spells. Naruto preparation stages and summon Follow are explicitly permitted; other CloneCommand payloads are rejected. Legacy families, domain implementations and historical fixtures remain as reference; their old runtime remote tests do not describe the current live loadout.

Validation: SimpleAbilityKit.spec.luau passed 110 assertions covering aliases, modifiers, removed keys/actions, slot learning, automatic preparation admission, direct eye abilities and charge gates. The Targeted domain suites, Roblox-aware source/fixture type checks and fixture build passed. Both local release places were rebuilt. No connected Roblox Studio was available: real keyboard/mouse, visual layout, two-client replication and combat balance were not runtime-tested for this change. No Roblox publication performed.

Manual follow-up: test both heroes at unlock levels and max rank; compare letter, numeric and mouse inputs; confirm Ctrl only learns and text/menu input never casts; verify E then LMB throws outside Sage, Q auto-Odama cannot spend an intermediate charge, repeats do not duplicate debits, R recalls clones/guards with adult Aoda, C activates directly, death cleans up, and old T/Z/X or Shift+Q never open a menu.
