--!strict
-- Arena-only selection. All attributes, effects and artwork come from ItemConfig.
local Loot={
 First=15, Interval=30, Lifetime=60, DropLifetime=45, Reach=6, Warning=10,
 Events={300,480},
 Colors={"E0E6EE","72E897","56B6FF","CA89FF","FFCB54"},
 Names={"Обычный","Необычный","Редкий","Эпический","Легендарный"},
 Pools={
  {"JoninVest","AkatsukiCloak","AnbuMask","CourierSash","SageScroll","WireGauntlet","StormTabi","FumaShuriken"},
  {"Kusanagi","TigerClaw","Cinder","Thorn","RainBeads","EmberSeal","ReedLining","StoneWraps","ThreadRing","RedFang","Falcon","DeepWell","Chase"},
  {"SageBeads","HarvestCrystal","EconomySeal","Fort","MistMantle","MistTabi","LeechBlade","Will","Bastion","Dawn","Thunder","Mountain","Duel","Crescent","Breaker","VoidInk","SunScript","Hourglass","FirstPendant","Mirror","Tempest","Pulse","Barrier","Eclipse","ReleaseBand","SparkTanto","ReturnKnot","DispelScroll","SuppressionSeal","RiverShell","SamuraiArmor","WatchBell"},
  {"Indra","Yata","BlinkBlade","Byakugo","FiveSeal","KageStaff","EnergyCloak","GateGloves","FoxFang","MuteClaws","GeneralArmor","BlackReceiver","HermitCloak"},
  {"SixPaths","RikudoArmor","AsuraBlade"},
 },
 Tier={} :: {[string]:number},
}
for tier,ids in Loot.Pools do
 for _,id in ids do
  assert(not Loot.Tier[id],id)
  Loot.Tier[id]=tier
 end
end
local thresholds={{50,85,100},{20,55,90},{5,25,70},{0,10,50}}
function Loot.tier(elapsed:number,roll:number):number
 local limits=thresholds[math.clamp(1+math.floor(elapsed/180),1,4)]
 for i,limit in limits do if roll<=limit then return i end end
 return 4
end
function Loot.wave(players:number,waiting:number):number
 local count=if players<=3 then 1 elseif players<=6 then 2 else 3
 return math.clamp(count*2+1-waiting,0,count)
end
function Loot.expiry(id:string,now:number,wave:boolean):number
 return if Loot.Tier[id]==5 then math.huge else now+(if wave then Loot.Lifetime else Loot.DropLifetime)
end
function Loot.change(profile:any,old:string?,new:string?,ready:number?):number?
 local previous=nil
 if old then
  previous=profile.ReadyAt[old]
  profile.ReadyAt[old]=nil
  profile.Owned[old]=nil
  profile.RefundUntil[old]=nil
 end
 if new then
  profile.Owned[new]=true
  profile.ReadyAt[new]=ready
 end
 return previous
end
function Loot.canTake(model:any):boolean
 return model:GetAttribute("Arena")==true and not (model:GetAttribute("ObitoPhase")
  or model:GetAttribute("ObitoRealm") or model:GetAttribute("KakashiDimension")
  or model:GetAttribute("CombatDisabled") or model:GetAttribute("KakashiBuried"))
end
return table.freeze(Loot)
