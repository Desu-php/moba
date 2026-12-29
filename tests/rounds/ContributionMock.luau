--!nocheck
-- run-round-contribution.ps1 injects both production adapters. The scoreboard,
-- combat signals, players and clock are doubles. No Roblox storage is touched.
local Progress = require("../src/shared/Game/AccountProgress")
local profile = Progress.new()
local services = {RoundContribution=require("../src/server/Services/RoundContribution")}
local shared = {
	Config = {RoundConfig=require("../src/shared/Config/RoundConfig"), TowerConfig=require("../src/shared/Config/TowerConfig")},
	Game = {ArenaRules=require("../src/shared/Game/ArenaRules")},
}
local function require(module) return assert(module) end
local script, Vector3 = {Parent=services}, {zero=vector.zero}
local objects, time, death = {}, 0, nil
local node = {}
function node:GetAttribute(k) return self.attrs[k] end
function node:SetAttribute(k,v) self.attrs[k] = v end
function node:GetChildren()
	local children = {}
	for _,child in objects do if child.Parent == self then table.insert(children,child) end end
	return children
end
function node:FindFirstChild(name)
	for _,child in self:GetChildren() do if child.Name == name then return child end end
end
function node:Destroy() self.Parent = nil end
function node:IsA(kind) return kind == "BasePart" end
function node:GetPivot() return {Position=vector.create(time % 73,0,0)} end
local function make(kind,team)
	local o = setmetatable({attrs={EntityKind=kind,TeamId=team}},{__index=node})
	table.insert(objects,o)
	return o
end
local Instance, workspace, folder = {new=make}, make("Workspace"), make("SurvivalState")
function workspace:GetServerTimeNow() return time end
folder:SetAttribute("RoundId",1)
local state, mode = {roundId=1, phase="InProgress",startedAt=0,finishedAt=600}, "SingleLane"
local red, blue = make("Hero","Red"), make("Hero","Blue")
local roster, players = {members={}}, {}
for id, m in {blue,red} do
	local p = make("Player")
	p.UserId,p.DisplayName,p.attrs.HeroId = id,"Player"..id,if id==1 then "Neji" else "Sasuke"
	m.player, players[id] = p, p
	roster.members[id] = {teamId=m.attrs.TeamId, connected=true}
end
local function root(m,x)
	local r=make("Part")
	r.Name,r.Parent = "HumanoidRootPart",m
	r.Position=setmetatable({x=x},{__sub=function(a,b) return {Magnitude=math.abs(a.x-b.x)} end})
	return r
end
local tower, base, wave, boss = make("Tower","Red"), make("Base","Blue"), make("Minion","Red"),make("Minion","Jungle")
local own = {root=root(base,0),teamId="Blue",alive=true}
local waveRoot = root(wave,46)
boss.attrs.CampTier, boss.attrs.NeutralCampId = 4, "Snake"
local standing = {{id=1,hero="Neji",k=2,d=1,a=2},{id=2,hero="Sasuke",k=2,d=1,a=2}}
local game = {
	ReplicatedStorage={Shared=shared}, HttpService={JSONDecode=function() return standing end},
	Players={GetPlayerFromCharacter=function(_,m) return m.player end, GetPlayerByUserId=function(_,id) return players[id] end},
}
function game:GetService(name) return self[name] end
services.TeamService = {
	GetState=function() return state end, MatchMode=function() return mode end, Roster=function() return roster end,
	IsEnemy=function(a,b) return a.attrs.TeamId ~= b.attrs.TeamId end, IsNeutral=function(m) return m==boss end,
	Snapshot=function() end,
}
services.StructureService = {GetAll=function() return {own} end, Alive=function(v) return v.alive end}
services.CombatLifeService = {Died={Event={Connect=function(_,callback) death=callback end}}}
services.TrainingBots = {results=function() return {} end}
services.ArenaService = {standings=function() return "standings" end}
services.EconomyService = {GetGold=function() return 100 end}
services.HeroProgressionService = {Get=function() return {TotalKills=0,TotalDeaths=1,Assists=3,Level=7} end}
local calls, outcome, fail, warnings = 0, {}, false, 0
local function warn(message) assert(fail,message); warnings += 1 end
services.AccountService = {finish=function(replica,gameMode,reason,entries)
	assert(replica == folder and gameMode == mode and replica:FindFirstChild("Results"))
	if fail then error("unavailable") end
	calls += 1
	assert(#entries == 2)
	for _,entry in entries do
		entry.mode,entry.at = gameMode,123456
		outcome[entry.userId] = entry
		if entry.userId == 1 then entry.grant = Progress.grant(profile,entry) end
	end
end}
services.RoundContributionService = (function()
-- MODULE RoundContributionService
end)()
local Results = (function()
-- MODULE RoundResults
end)()

for t=30,570,60 do
	time=t
	Results.record(blue,red,100,1)
	Results.record(red,blue,60,1)
	Results.record(blue,red,500,2) -- stale event from another epoch
	Results.record(blue,blue,9999,1,"Amaterasu") -- friendly fire
end
Results.record(blue,tower,30,1)
Results.record(blue,tower,30,1)
Results.record(blue,boss,30,1)
Results.record(blue,wave,30,1)
time=583
waveRoot.Position.x = 47
Results.record(blue,wave,30,1)
waveRoot.Position.x,own.alive = 5,false
Results.record(blue,wave,30,1)
state.phase = "Finished"
Results.publish(folder,"Blue","Throne")
local a = outcome[1]
assert(calls == 1 and a.eligible and a.won and not a.draw and a.assists == 3 and a.hero == "Neji")
assert(a.objectives == 2 and a.defense == 1 and a.damage == 1000 and a.distinct == 1)
assert(outcome[2].eligible and not outcome[2].won)
assert(a.grant.accountXP == 160 and a.grant.heroXP == 80 and a.grant.coins == 75)
assert(profile.achievements.sentinel == 2 and profile.achievements.support == 3)
print("PASS Valley adapter: assists, range, ruined tower, unique objectives, hostile damage, epoch")
Results.clear(folder)
mode,state.phase = "Arena","InProgress"
for t=30,570,60 do
	time=t
	Results.record(blue,red,75,1)
	Results.record(red,blue,75,1)
	death({roundId=1,kind="Hero",killer={userId=1},victimUserId=2,at=t+1})
end
state.phase = "Finished"
Results.publish(folder,nil,"Time")
assert(calls == 2 and outcome[1].eligible and outcome[1].draw and not outcome[1].won)
assert(outcome[1].damage == 750 and outcome[1].objectives == 0 and outcome[1].defense == 0)
assert(outcome[1].grant.accountXP == 112 and profile.achievements.victory == 0)
print("PASS Arena adapter: fresh epoch, legitimate duel, draw")
for _, reason in {"Cancelled","Empty"} do Results.clear(folder); Results.publish(folder,nil,reason) end
workspace:SetAttribute("TrainingSize",2)
Results.clear(folder)
Results.publish(folder,nil,"Time")
workspace:SetAttribute("TrainingSize",nil)
mode = "Classic"
Results.clear(folder)
Results.publish(folder,"Red","Throne")
assert(calls == 2)
print("PASS no account transaction for training, Classic, empty or cancelled rounds")
mode, fail = "Arena",true
Results.clear(folder)
Results.publish(folder,nil,"Time")
assert(warnings == 1 and folder:FindFirstChild("Results"):GetAttribute("Count") == 2)
print("PASS account failure leaves rematch scoreboard intact")
