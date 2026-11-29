--!strict
-- Playable techniques from FIX20.3, excluding Hagoromo/Rikudo.
export type Technique={name:string,mana:number,chakra:number,cd:number,range:number,radius:number,target:string,key:string,line:string}
local spells:{[string]:Technique}={
 MiniRasenshuriken={name="Мини-Расенсюрикен",mana=120,chakra=0,cd=60,range=2000,radius=300,target="Unit",key="1 → T",line="Rasengan"},
 RasenshurikenEnlarge={name="Увеличить Расенсюрикен",mana=200,chakra=0,cd=0,range=0,radius=0,target="Self",key="1 → F",line="Rasengan"},
 PlanetaryRasenganAim={name="Направить планетарный Расенган",mana=0,chakra=0,cd=10,range=600,radius=0,target="Unit",key="1 → F",line="Rasengan"},
 CloneShuriken={name="Расенсюрикен через клона",mana=1000,chakra=0,cd=0,range=2000,radius=550,target="Point",key="2 → G",line="ShadowClones"},
 KuramaCloneCombo={name="Совместный залп Курамы",mana=200,chakra=0,cd=0,range=2000,radius=687,target="Point",key="2 → G",line="ShadowClones"},
 KuramaHead={name="Голова Курамы",mana=0,chakra=100,cd=52.5,range=0,radius=0,target="Self",key="5 → H",line="KCM"},
 KuramaHeadBomb={name="Биджудама головы Курамы",mana=0,chakra=200,cd=0,range=2500,radius=1000,target="Point",key="5 → H ещё раз",line="KCM"},
 ChakraCloak={name="Передать покров чакры",mana=0,chakra=0,cd=1,range=500,radius=200,target="Point",key="5 → F",line="KCM"},
 ChakraCloakCancel={name="Снять покров союзников",mana=0,chakra=0,cd=2,range=0,radius=0,target="Self",key="5 → G",line="KCM"},
 KuramaThreeHead={name="Трёхголовая Курама",mana=0,chakra=0,cd=600,range=0,radius=0,target="Self",key="5 → E",line="SageMode"},
}
return table.freeze(spells)
