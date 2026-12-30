--!nocheck
-- Run with tests/run-arena-load.ps1. Real arena and loot services in one VM.
-- No engine, rendering, network, bot AI, physics, combat or effect simulation.
local A = require("../src/shared/Game/ArenaRules")
local L = require("../src/shared/Game/ArenaLoot")
local Items = require("../src/shared/Config/ItemConfig")
local combat = require("../src/server/Services/CombatMetrics")
combat.configure({},Items)
local Gear = require("../src/shared/Game/EquipmentRules")
local function require(module) return assert(module) end
local function noop() end
local now = 0
local V = {}
local function v(x,y,z) return setmetatable({X=x,Y=y,Z=z},V) end
function V.__add(a,b) return v(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end
function V.__sub(a,b) return v(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end
function V.__mul(a,b)
	if type(a)=="number" then return b*a end
	if type(b)=="number" then return v(a.X*b,a.Y*b,a.Z*b) end
	return v(a.X*b.X,a.Y*b.Y,a.Z*b.Z)
end
function V.__index(a,k)
	if k=="Unit" then return a*(1/a.Magnitude) end
	assert(k=="Magnitude")
	return math.sqrt(a.X*a.X+a.Y*a.Y+a.Z*a.Z)
end
local Vector3 = {new=v,zero=v(0,0,0),yAxis=v(0,1,0),xAxis=v(1,0,0)}
local CFrame = {new=function(pos) return pos end, Angles=function() return 1 end, lookAt=function(pos) return pos end}
local Enum, Color3 = {Material={Sand=1}}, {fromRGB=noop}
local Random = {new=function()
	return {NextNumber=function(_,lo,hi) return lo+(hi-lo)*math.random() end,
		NextInteger=function(_,lo,hi) return math.random(lo,hi) end}
end}
local objects, node = {}, {}
local function object(kind,parent)
	local obj=setmetatable({Name=kind,kind=kind,attrs={},Parent=parent},{__index=node})
	if kind=="RemoteEvent" then obj.OnServerEvent={Connect=function(self,fn) self.fire=fn end} end
	objects[obj]=true
	return obj
end
function node:GetServerTimeNow() return now end
function node:GetAttribute(k) return self.attrs[k] end
function node:GetAttributes() return table.clone(self.attrs) end
function node:SetAttribute(k,value) self.attrs[k]=value end
function node:IsA(kind) return self.kind==kind end
function node:GetChildren()
	local list={}
	for obj in objects do if obj.Parent==self then table.insert(list,obj) end end
	return list
end
function node:FindFirstChild(key)
	if key=="HumanoidRootPart" then return self.root end
	for obj in objects do if obj.Parent==self and obj.Name==key then return obj end end
end
function node:FindFirstChildOfClass(key) assert(key=="Humanoid"); return self.hp end
function node:PivotTo(pos) self.root.Position=pos end
function node:GetPivot() return self.root.Position end
function node:Destroy()
	for _,child in self:GetChildren() do child:Destroy() end
	objects[self]=nil
	self.Parent=nil
end
local Instance={new=object}
local workspace=object("Workspace")
local map,state=object("Map",workspace),object("State",workspace)
local ground=object("Ground",map)
local players={list={}}
function players:GetPlayers() return table.clone(self.list) end
function players:GetPlayerByUserId(uid) return self.list[uid] end
function players:GetPlayerFromCharacter(model) return model.player end
local game={Players=players,ServerStorage=object("ServerStorage"),HttpService={JSONEncode=function(_,rows) return rows end},
	ReplicatedStorage={Shared={Config={ItemConfig=Items,MapConfig={Origin=Vector3.zero}},
		Game={ArenaRules=A,ArenaLoot=L,EquipmentRules=Gear}}}}
function game:GetService(name) return assert(self[name]) end
local script={Parent={CombatMetrics=combat}}
script.Parent.ArenaLootService=(function()
local function typeof(value) return if objects[value] then "Instance" else type(value) end
-- MODULE ArenaLootService
end)()
local Arena=(function()
-- MODULE ArenaService
end)()

local function count()
	local n=0
	for _ in objects do n+=1 end
	return n
end
local initial=count()
local progress={Get=function(p) return p.profile end, Publish=noop}
local effects={restore=noop,attachArena=noop,detachArena=noop}
local origin=Vector3.yAxis
local function round(epoch,size,training)
	math.randomseed(701)
	local start=now
	local match={startedAt=start,roundId=epoch,phase="InProgress"}
	local totals={}
	combat.begin(epoch,"Arena",start,function(id,key,value)
		totals[key]=(totals[key] or 0)+value
	end)
	local models={}
	local idle=origin+Vector3.xAxis*(A.radius(size)*.97)
	workspace:SetAttribute("TrainingSize",if training then size else nil)
	for i=1,size do
		local m=object("Model",workspace)
		models[i]=m
		m:SetAttribute("Arena",true)
		m:SetAttribute("RoundId",epoch)
		m.root=object("BasePart",m)
		m.hp={Health=100,MaxHealth=100}
		m.profile={Owned={},ReadyAt={},RefundUntil={}}
		if training and i>1 then
			m:SetAttribute("TrainingBotId",-i)
		else
			local p=object("Player")
			p.UserId,p.DisplayName,p.Character,p.profile=i,tostring(i),m,m.profile
			m.player=p
			players.list[i]=p
		end
	end
	Arena.start(map,state,match,players:GetPlayers(),progress,{RecalculateStats=noop},effects,noop,noop)
	for i,m in models do
		if not m.player then Arena.addBot(-i,m,i,m.profile,noop) end
		m:PivotTo(idle)
	end
	assert(#Arena.standings()==size and map:GetAttribute("ArenaRadius")==A.radius(size))
	local folder=assert(state:FindFirstChild("ArenaLoot"))
	local function move(pos) for _,m in models do m:PivotTo(pos) end end
	local function uid(m) return if m.player then m.player.UserId else m:GetAttribute("TrainingBotId") end
	local function sole(pred)
		local found
		for _,m in models do
			if pred(m) then assert(not found,"duplicate pickup"); found=m end
		end
		return assert(found,"no pickup")
	end
	local drop, item, victim, killer, owner, replacement
	local ticks=A.Duration*8
	local samples=table.create(ticks)
	for tick=1,ticks do
		local elapsed=tick/8
		now=start+elapsed
		if elapsed==L.First+.125 then
			drop=assert(folder:FindFirstChild("1"))
			item=assert(drop:GetAttribute("Item"))
			move(drop.Value)
		elseif elapsed==16 then
			victim.profile.ReadyAt[item]=now+20
			victim.hp.Health=0
			killer=if victim==models[1] then models[2] else models[1]
			Arena.hit(killer,victim,100,0,now)
			Arena.death({kind="Hero",at=now,model=victim,victimUserId=uid(victim),position=drop.Value},
				{[uid(killer)]={Kills=1}},players.list)
			assert(not next(victim.profile.Owned) and not victim.profile.ReadyAt[item])
		elseif elapsed==17 then
			move(idle)
			victim.hp.Health=100
		elseif elapsed==40 then
			move(assert(state:GetAttribute("ScrollPosition")))
			for _,m in models do m.hp.Health=50; m:SetAttribute("ArenaCombat",now+2) end
		elseif elapsed==40.125 then
			move(idle)
		elseif not training and elapsed==300.125 then
			-- All players compete for #1. Only its new owner may exchange it.
			local legend
			for _,node in folder:GetChildren() do
				if L.Tier[node:GetAttribute("Item")]==5 then legend=node end
			end
			assert(legend)
			replacement=legend:GetAttribute("Item")
			owner:PivotTo(legend.Value)
			local exchange=folder:FindFirstChild("Exchange").OnServerEvent.fire
			exchange(owner.player,legend,item,epoch-1)
			assert(legend.Parent==folder and owner.profile.Owned[item])
			exchange(owner.player,legend,item,epoch)
			exchange(owner.player,legend,item,epoch)
			assert(not legend.Parent and owner.profile.Owned[replacement] and not owner.profile.Owned[item])
			local old=0
			for _,node in folder:GetChildren() do
				if node:GetAttribute("Item")==item and node:GetAttribute("Ready")==start+36 then old+=1 end
			end
			assert(old==1,"exchanged artifact lost or duplicated")
			owner:PivotTo(idle)
		elseif not training and elapsed==302 then
			-- A leave followed by another disconnect callback must release only
			-- the equipped item and must not award another death.
			for _=1,2 do Arena.leave(owner.player,idle) end
			assert(not next(owner.profile.Owned) and not owner:GetAttribute("ArenaGearToken"))
			players.list[uid(owner)]=nil
			local departed=Arena.standings()[size]
			assert(departed.id==uid(owner) and departed.departed and departed.d==0)
		elseif not training and elapsed==332 then
			players.list[uid(owner)]=owner.player
			Arena.restore(owner.player,owner.profile)
			assert(not next(owner.profile.Owned) and owner.profile.TotalDeaths==0)
			assert(owner.profile.TotalKills==(if owner==killer then 1 else 0))
		elseif elapsed==540 then
			move(origin+Vector3.xAxis*(A.radius(size)*.2))
		elseif elapsed==570 then
			models[1]:PivotTo(idle)
		end
		local before=os.clock()
		local done=Arena.step(now)
		samples[tick]=(os.clock()-before)*1000
		assert(done==(tick==ticks))
		if elapsed==L.First+.125 then
			victim=sole(function(m) return m.profile.Owned[item] end)
			assert(not drop.Parent and victim:GetAttribute("ArenaGearToken")=="1")
		elseif elapsed==16 then
			owner=sole(function(m) return m.profile.Owned[item] end)
			assert(owner~=victim and owner.profile.ReadyAt[item]==now+20)
		elseif not training and (elapsed==302 or elapsed==332) then
			assert(sole(function(m) return m.profile.Owned[replacement] end)~=owner)
		elseif elapsed==40 then
			assert(not state:GetAttribute("ScrollPosition"))
			sole(function(m)
				return m:GetAttribute("ArenaRefreshAt")==now or m:GetAttribute("ArenaBuff") or m.hp.Health>50
			end)
		elseif elapsed==571 then
			assert(models[1].hp.Health<100 and models[2].hp.Health==100,"final zone damage")
			models[1]:PivotTo(models[2].root.Position)
		end
	end
	Arena.finish(match)
	combat.finish(epoch,1)
	assert(totals.ZoneDamage>0)
	if not training then
		assert(totals.Scroll==1 and totals.Loot>=4 and totals.LootDrop==3 and totals.LootSwap==1)
		assert(totals.TierSeconds>500)
	end
	assert(match.winner==A.team(uid(killer)) and match.finishedAt==start+A.Duration)
	local rows=Arena.standings()
	assert(#rows==size and rows[1].k==1 and rows[size].d==1)
	assert(not state:FindFirstChild("ArenaLoot"))
	Arena.clear()
	assert(not next(state.attrs) and not next(map.attrs) and ground.Parent==map and #Arena.standings()==0)
	for _,p in players.list do p:Destroy() end
	table.clear(players.list)
	for _,m in models do m:Destroy() end
	assert(count()==initial,"mock object leak")
	table.sort(samples)
	return samples[ticks*.5],samples[ticks*.95],samples[ticks*.99],samples[ticks]
end
local epoch=0
for _,size in {2,4,6,8,"training"} do
	for cycle=0,3 do
		epoch+=1
		local before=os.clock()
		local p50,p95,p99,worst=round(epoch,if size=="training" then 4 else size,size=="training")
		local ms=(os.clock()-before)*1000
		collectgarbage("collect")
		print(string.format("Arena %s | cycle %d (0 warmup) | 600 simulated s | CLI %.2f ms | step p50/p95/p99 %.4f/%.4f/%.4f ms | post-GC %d KiB | worst %.4f ms",
			tostring(size),cycle,ms,p50,p95,p99,gcinfo(),worst))
	end
end
print("PASS ArenaService + ArenaLootService | 20 rounds, 96000 steps, competing loot and scroll, transfer, final zone, winner and cleanup")
