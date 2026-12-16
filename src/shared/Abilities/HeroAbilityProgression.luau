--!strict
-- Match progression. A technique's level is independent of its casting conditions
-- (active form, charge, target, mana and cooldown).
local Learning = {}
local ranks: {[string]: {[string]: {number}}} = {
    Itachi = {ItachiFire={1,4,7,10,13},ItachiGen={2,5,8,11,16,25},ItachiEye={2,7,13,19},ItachiWater={3,6,9,12,15},ItachiCrow={6,10,14,18}},
    Zabuza = {ZabuzaClones={1,3,5,7,9},ZabuzaSword={1,3,5,7,9},ZabuzaPrison={2,5,8,11,14},ZabuzaMist={4,7,10,13,16},ZabuzaDragon={4,8,12,16,20},ZabuzaDemon={25}},
    Neji = {NejiSpin={1,2,3,4,5},NejiEye={1,7,13,19},NejiPalm={2,5,8,11,14},Neji64={8,11,14},NejiBurst={16,19,22},Neji128={19}},
    Guy = {GuySenpu={1,4,7,10},GuyTaijutsu={1,4,7},GuyNingame={2,5,8,11,14,17,20,23,26,29},GuyNunchaku={3,6,9,12,15},GuyGate={4,7,10,13,16,19,22,25}},
    Madara = {MadaraFire={1,4,8,13,18},MadaraEye={2,5,9,15,22},MadaraFan={3,7,12,17},MadaraWood={10,12,14,16,20}},
    Obito = {ObitoFire={1,4,8,13,18}, ObitoEye={2,5,8,15,21}, ObitoWood={7,11,16,22}, ObitoBarrier={14,17,20,23,27}},
    OrangeNinja = {
        ShadowClones = {1, 4, 9, 15}, Gamakichi = {3, 5, 7, 10, 13, 20, 22, 24, 27, 30},
        Rasengan = {6, 8, 11}, SageMode = {13, 17, 23}, KCM = {18, 22},
    },
    Sasuke = {
        SasukeFire = {1, 3, 7, 10, 13}, SasukeEyes = {2, 8, 15, 21},
        SasukeLightning = {5, 9, 11, 12}, SasukeSummon = {19, 20, 21, 22, 23, 24, 25, 26, 28, 30},
    },
    Kakashi = {
        KakashiTechniques = {1, 9, 17, 24}, KakashiEarthDive = {2, 6, 11, 18, 26},
        KakashiPack = {5, 8, 16}, KakashiEye = {3, 10, 14, 22},
    },
    Nagato = {
        DevaPath = {1, 4, 7, 14, 22}, NagatoRinnegan = {1, 8, 12, 16},
        HumanPath = {6, 10, 15, 19, 25}, NarakaPath = {11, 15, 19, 24, 30},
        PlanetaryDevastation = {26},
    },
}
local techniques: {[string]: {[string]: number}} = {
    Itachi = {
        ItachiFire=1,ItachiPhoenix=4,ItachiJump=13,ItachiBlackFire=19,
        ItachiBind=2,ItachiPaper=5,ItachiDark=8,ItachiUtakata=11,ItachiMirror=16,ItachiLoop=25,
        ItachiEye=2,ItachiWater=3,ItachiCrow=6,ItachiFlame=13,ItachiExtinguish=13,ItachiTsuki=19,
        ItachiRibs=19,ItachiSusanoo=19,ItachiYasaka=19,ItachiYata=19,ItachiSeal=23,
    },
    Zabuza = {ZabuzaClones=1,ZabuzaPrison=2,ZabuzaMist=4,ZabuzaVanish=4,ZabuzaDragon=4,ZabuzaWave=12,ZabuzaDemon=25},
    Neji = {NejiSpin=1,NejiEye=1,NejiSight=1,NejiPalm=2,NejiTwin=14,Neji64=8,NejiBurst=16,Neji128=19},
    Guy = {GuySenpu=1,GuyNingame=2,GuyNunchaku=3,GuyGate=4,GuyOmote=4,GuyUra=10,GuyAsa=19,GuySix=25,GuyTiger=22,GuySekizo=25,GuyNight=25,GuyJump=25},
    Madara = {
        DragonFlames=1, MadaraEye=2, GunbaiGuard=3, GreatFireLine=4, MadaraIllusion=5, UchihaReturn=12,
        GreatFireFront=8, SusanooBones=9, YasakaVolley=9, ForestAdvance=10, CellRecovery=10,
        FlowerForest=12, AshConceal=13, MadaraSusanoo=15, SwordWaves=15, WoodClones=16,
        PerfectSusanoo=18, SwordCleave=18, WoodDragon=20, LimboPush=22, LimboBind=22,
        ReceiverStance=22, ReceiverThrow=22, KyuinShield=22, KyuinDrain=22, KyuinCancel=22, RinneStatue=24, TengaiShinsei=26,
    },
    Obito = {
        ObitoFire=1, ObitoEye=2, ObitoIllusion=5, ObitoWood=7, ObitoWoodSpear=7, ObitoPhase=8, ObitoMangekyo=8,
        ObitoVortex=9, ObitoDimension=9, ObitoTravel=9, ObitoCapture=15, ObitoShuriken=12,
        ObitoBarrier=14, ObitoGuardSelf=14, ReceiverStance=21, ObitoChains=23, RinneStatue=26,
    },
    OrangeNinja = {
        ShadowClones=1, Gamakichi=3, ShadowSleep=4, Rasengan=6, Odama=8,
        Rasenshuriken=11, RasenshurikenEnlarge=11, SageMode=13, MeditationCast=13,
        MeditationRecall=13, RasenshurikenThrow=13, SageRasenganStrike=13,
        SageRasenshuriken=13, RasenRenShuriken=13, CloneShuriken=13, ChoOdama=16,
        KCM=18, KcmDash=18, KcmCancel=18, KuramaConvert=18, PlanetaryRasengan=18,
        PlanetaryRasenganAim=18, MiniRasenshuriken=18, RasenRangan=18, RasenKyugan=18,
        RasenRampage=18, KuramaForm=22, KuramaBomb=22, KuramaCloneCombo=22,
        ChakraCloak=22, ChakraCloakCancel=22, KuramaHead=22, KuramaHeadBomb=22, KuramaThreeHead=28,
    },
    Sasuke = {
        SasukeFireball=1, Sharingan=2, SasukeModeOff=2, PhoenixFlowers=3, Chidori=5,
        SasukeGenjutsu=8, ChidoriNagashi=9, ChidoriSenbon=9, ChidoriKatana=11,
        ChidoriEiso=12, KirinPrepare=13, Kirin=13, Mangekyo=15, Amaterasu=15,
        Extinguish=15, Enton=16, SusanooRibs=17, Susanoo=18, Aoda=19,
        EntonMagatama=23, CompleteSusanoo=26, SusanooChidori=26, SusanooEnd=26,
    },
    Kakashi = {
        KakashiRaikiri=1, KakashiKunai=1, KakashiEarthWall=2, KakashiSharingan=3,
        KakashiPakkun=5, KakashiDive=6, KakashiEmerge=6, KakashiNinken=8,
        KakashiWaterWall=9, KakashiGenjutsu=10, KakashiMangekyo=14, KakashiKamui=14,
        KakashiClone=17, KakashiWolf=17, KakashiRescue=22, KakashiRaiden=24, KakashiShelter=28,
    },
    Nagato = {
        ShinraTensei=1, KyuinShield=3, KyuinDrain=3, KyuinCancel=3, BanshoTenin=4,
        RinneBird=5, SoulExtraction=6, StrongShinra=7, RinneStatue=8, ShuraCannon=9,
        SoulMode=10, KingOfHell=11, ReceiverThrow=12, ReceiverStance=12, RainTiger=12,
        RinneRhino=12, RinnePanda=12, RinneOx=14, RinneCrab=14, RinneCentipede=14,
        RinneHound=16, RinneChameleon=16, GreatShinra=22, NagatoChibaku=26, RinneRebirth=30,
    },
}

function Learning.levelFor(hero: string, id: string): number?
    local kit = techniques[hero]
    return if kit then kit[id] else nil
end

function Learning.unlocked(hero: string, id: string, level: number): boolean
    local minimum = Learning.levelFor(hero, id)
    return minimum ~= nil and level >= minimum
end

function Learning.apply(learned: {[string]: number}, hero: string, level: number)
    table.clear(learned)
    for line, thresholds in ranks[hero] or {} do
        local rank = 0
        for _, required in thresholds do
            if level < required then break end
            rank += 1
        end
        learned[line] = rank
    end
end
return table.freeze(Learning)
