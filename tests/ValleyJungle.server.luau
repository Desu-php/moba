-- Run on the Studio server after heroes spawn in a fresh SingleLane match.
-- Use an isolated session. The solo branch fights and clears one camp.
local run=game:GetService("RunService")
assert(run:IsStudio() and run:IsServer())
local shared=game.ReplicatedStorage.Shared
local services=game.ServerScriptService.Server.Services
local state=assert(require(services.MatchService).GetState())
local map=workspace.Map
assert(state.phase=="InProgress" and map:GetAttribute("BattlefieldMode")=="SingleLane")
local valley=require(shared.Game.ValleyPlan)
local cfg=require(shared.Config.JungleConfig)
local origin=require(shared.Config.MapConfig).Origin
local jungle=require(services.JungleService)
local damage=require(services.DamageService)
local function waitFor(check,timeout,label)
	local deadline=os.clock()+timeout
	repeat
		if check() then return end
		task.wait()
	until os.clock()>=deadline
	error("Valley jungle timeout: "..label)
end
local boss=state.teams.Blue.count>=2 and state.teams.Red.count>=2
assert(map:GetAttribute("ValleyBossEnabled")==boss)
local camps=jungle.GetAll()
assert(#camps==(if boss then 5 else 4) and #map.Jungle:GetChildren()==#camps)
waitFor(function() return camps[4].model~=nil end,3,"opening camps")
local kinds={"Toad","Toad","Viper","Viper","CaveSerpent"}
for i,c in camps do
	local q=valley.Camps[i]
	assert(c.kind==kinds[i] and c.home==origin+Vector3.new(q[1],4,q[2]))
	local marker=assert(map.Jungle:FindFirstChild(c.id))
	assert(marker:GetAttribute("Kind")==c.kind)
	if i==5 then
		assert(c.first==360 and c.respawn==240 and #c.members==0)
		assert(math.abs(marker:GetAttribute("SpawnAt")-state.startedAt-360)<.05)
	else
		assert(c.respawn==(if i<=2 then 90 else 60))
		assert(#c.members==(if i<=2 then 1 else 3))
		for _,m in c.members do
			assert(m.model:GetAttribute("RequiresProvocation") and m.model:GetAttribute("ForestKind")==c.kind)
			assert(m.model:GetAttribute("NeutralCampId")==c.id)
		end
	end
end
assert(#workspace.JungleCamps:GetChildren()==8)
local players=game.Players:GetPlayers()
if #players>1 then
	print("PASS Valley camps: starting roster",#players,"boss",boss)
	return
end
local player=assert(players[1])
local hero=assert(player.Character)
local root=hero.HumanoidRootPart
local old,anchored=root.CFrame,root.Anchored
local function go(p)
	root.CFrame=CFrame.new(p)
	root.AssemblyLinearVelocity=Vector3.zero
end
local paid=0
local connection=require(services.EconomyService).GoldChanged.Event:Connect(function(who,_,delta,reason)
	if who==player and reason=="Kill" then paid+=delta end
end)
local ok,result=xpcall(function()
	root.Anchored=true
	local q=valley.Brush[1]
	go(origin+Vector3.new(q[1],4,q[2]))
	waitFor(function() return hero:GetAttribute("BrushIndex")==1 and hero:GetAttribute("BrushHidden") end,3,"concealment")
	local c=camps[1]
	local frog=c.members[1]
	go(c.home+Vector3.new(0,0,5))
	task.wait(.7)
	assert(not hero:GetAttribute("BrushHidden") and not hero:GetAttribute("BrushIndex"),"stale concealment")
	assert(c.logic.mode=="Idle" and not c.target,"ambient aggro")
	assert(damage.Apply(hero,frog.hp,12)>0)
	waitFor(function() return c.target==hero and c.logic.mode=="Chasing" end,2,"retaliation")
	go(c.home+Vector3.new(0,0,36))
	assert(damage.Apply(hero,frog.hp,12)==0,"damage past leash")
	waitFor(function() return c.logic.mode=="Returning" end,cfg.Patience+1,"escape")
	waitFor(function() return c.logic.mode=="Idle" end,cfg.ReturnTimeout+1,"reset")
	assert(not c.target and frog.hp.Health==frog.hp.MaxHealth)
	go(c.home+Vector3.new(0,0,5))
	assert(damage.Apply(hero,frog.hp,10000)>0)
	waitFor(function() return c.logic.mode=="Dead" and paid>0 end,3,"credit and cooldown")
	local now=workspace:GetServerTimeNow()
	assert(paid==34,"opening toad must pay 40% of 85 gold once")
	assert(math.abs(hero:GetAttribute("SpiritUntil")-now-cfg.ValleySealDuration)<3)
	assert(math.abs(c.marker:GetAttribute("SpawnAt")-now-90)<3)
	-- Advance only this dead camp's private deadline. No server clock or
	-- global match timer changes, and the regular AI tick performs the spawn.
	c.logic.respawnAt=now
	waitFor(function() return c.logic.mode=="Idle" and c.model~=nil end,2,"respawn")
	assert(c.model~=frog.model and #c.members==1 and not c.marker:GetAttribute("SpawnAt"))
	assert(#workspace.JungleCamps:GetChildren()==8 and paid==34)
end,debug.traceback)
connection:Disconnect()
root.CFrame=old
root.Anchored=anchored
assert(ok,result)
print("PASS Valley jungle: 4 camps, 8 animals, brush, provocation, leash, recovery, gold, seal, respawn")
