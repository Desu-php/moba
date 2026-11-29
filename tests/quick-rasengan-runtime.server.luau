--!nocheck
assert(game:GetService("RunService"):IsStudio())
local p=game.Players:GetPlayers()[1];local S=game.ServerScriptService.Server.Services
local N=require(S.NarutoAbilityService);local D=require(S.DeveloperCommandService)
repeat task.wait(.1) until p.Character and N.Get(p) and require(S.MatchService).GetState().phase=="InProgress"
D.Execute(p,"level 20");D.Execute(p,"nocd off")
local P=require(S.HeroProgressionService);local L=require(game.ReplicatedStorage.Shared.Abilities.SkillLearning);local profile=P.Get(p)
for _,id in {"Rasengan","SageMode"} do for _=1,3 do if (profile.Learned[id] or 0)<3 then L.learn(profile,id) end end end
P.Publish(p);p:SetAttribute("HeroSelectionOpen",false)
local r=Instance.new("RemoteFunction");r.Name="QuickRasenganQA";r.Parent=game.ReplicatedStorage
local serial=0
r.OnServerInvoke=function(player,mode,mana,cooldown)
 assert(player==p)
 local s=N.Get(p);s.q.active=nil;s.variants.choice=nil;D.Execute(p,"refresh")
 if mode=="Ordinary" and s.sage.active then s.sage.active.expiresAt=workspace:GetServerTimeNow();task.wait(.15) end
 if mode=="Sage" and not s.sage.active then serial+=1;assert(N.TryCast(p,"SageMode",serial,workspace:GetServerTimeNow(),nil));task.wait(4.3) end
 if s.sage.active then s.sage.active.expiresAt=workspace:GetServerTimeNow()+60 end
 if mana then s.pool.mana=mana end
 if cooldown then s.variants.cooldowns.Rasenshuriken=workspace:GetServerTimeNow()+60 end
 s.nextPublish=0;task.wait(.2)
 return s.q.serial
end
workspace:SetAttribute("QuickRasenganServerReady",true)
