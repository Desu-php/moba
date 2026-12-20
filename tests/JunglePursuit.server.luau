-- Run as a temporary server Script in a fresh solo Classic match.
-- Uses real camp members and the normal damage queue. No artificial NPC hits.
assert(game:GetService("RunService"):IsStudio() and game:GetService("RunService"):IsServer())
local player=assert(game.Players:GetPlayers()[1])
local S=game.ServerScriptService.Server.Services
local Jungle=require(S.JungleService)
local Damage=require(S.DamageService)
local Config=require(game.ReplicatedStorage.Shared.Config.JungleConfig)
assert(require(S.MatchService).GetState().phase=="InProgress")
local hero=assert(player.Character)
local root=hero.HumanoidRootPart
local camp=assert(Jungle.GetAll()[1],"Classic required")
local adult=assert(camp.members[1],"Wait for jungle spawn")
local juvenile=camp.members[2]
local old,anchored=root.CFrame,root.Anchored
local before=hero.Humanoid.Health
local hits,attackers=0,{}
local connection=Damage.Applied.Event:Connect(function(source,target)
	if target==hero and source:GetAttribute("NeutralCampId")==camp.id then
		hits+=1
		attackers[source]=true
	end
end)
local function move(z)
	root.CFrame=CFrame.new(camp.home+Vector3.new(0,0,z))
end
local function waitFor(fn,seconds,label)
	local untilAt=os.clock()+seconds
	repeat if fn() then return end;task.wait() until os.clock()>untilAt
	error("Jungle timeout: "..label.." ("..camp.logic.mode..")")
end
local ok,result=xpcall(function()
	root.Anchored=true
	move(4)
	task.wait(.9)
	assert(camp.logic.mode=="Idle" and not camp.target and hits==0,"ambient aggro")
	assert(Damage.Apply(hero,juvenile.hp,12)>0,"juvenile pull")
	waitFor(function() return adult.model:GetAttribute("CampWindupUntil") end,2,"adult windup")
	assert(camp.target==hero and hits==0,"damage before contact")
	for _,m in camp.members do
		assert(m.model:GetAttribute("CampPatience")==100,"pack did not engage")
	end
	move(17)
	task.wait(Config.Windup+.06)
	assert(hits==0 and not adult.model:GetAttribute("StrikeAt"),"hit after dodge")
	waitFor(function() return hits>=3 end,5,"pack chase")
	local count=0
	for _ in attackers do count+=1 end
	assert(count>=2,"juvenile failed to pursue")
	assert(Damage.Apply(hero,adult.hp,60)>0,"wound before reset")
	local wounded=adult.hp.Health
	move(40)
	waitFor(function() return camp.logic.patience<.85 end,1,"warning")
	assert(camp.logic.mode=="Chasing","instant reset")
	move(17)
	waitFor(function() return camp.target==hero and camp.logic.patience==1 end,2,"recovery")
	move(40)
	waitFor(function() return camp.logic.mode=="Returning" end,Config.Patience+.5,"patience spent")
	move(6)
	assert(Damage.Apply(hero,adult.hp,1)==0 and not camp.target,"re-aggro on return")
	assert(adult.hp.Health>wounded,"no early return healing")
	waitFor(function() return camp.logic.mode=="Idle" end,Config.ReturnTimeout+1,"home")
	task.wait(.35)
	assert(not camp.target and not next(camp.threats),"stale threat")
	for _,m in camp.members do
		assert(m.hp.Health==m.hp.MaxHealth and not m.model:GetAttribute("CampWindupUntil")
			and not m.model:GetAttribute("CombatDisabled") and m.model:GetAttribute("CampPatience")==nil,"incomplete reset")
	end
	return count
end,debug.traceback)
connection:Disconnect()
root.CFrame=old
root.Anchored=anchored
hero.Humanoid.Health=before
assert(ok,result)
script:SetAttribute("Hits",hits)
script:SetAttribute("Attackers",result)
script:SetAttribute("Completed",true)
print("PASS Jungle pursuit",hits,"hits by",result,"members")
