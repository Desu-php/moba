--!nocheck
-- Production HeroService, roster and hero catalog, without drawing characters.
local Roster=require("../src/shared/Game/MatchRoster")
local shared={
	Game={HeroSelectionRules=require("../src/shared/Game/HeroSelectionRules")},
	Config={HeroConfig=require("../src/shared/Config/HeroConfig"),CombatConfig={},AnimationIds={}},
}
local function object(t)
	function t:GetAttribute(k) return self[k] end
	function t:SetAttribute(k,v) self[k]=v end
	return t
end
local state={roundId=0,phase="SelectingHeroes"}
local board=object({})
local users,roster={},nil
local players={GetPlayers=function() return users end,GetPlayerByUserId=function(_,id) return users[id] end}
local game={
	Players=players,ReplicatedStorage={SurvivalState=board,WaitForChild=function() return shared end},
	RunService={},ContentProvider={},GetService=function(self,name) return assert(self[name]) end,
}
local function noop() end
local teams={
	GetState=function() return state end,Roster=function() return roster end,
	IsParticipant=function(p) return Roster.teamOf(roster,p.UserId)~=nil and not p.Spectating end,
	observe=noop,RequestHeroSpawn=function(p) assert(not p.spawned); p.spawned=true end,
}
local script={Parent={TeamService=teams,SimulationMetrics={},HeroAppearanceService={}}}
local function require(module) return assert(module) end
local heroes=(function()
-- MODULE HeroService
end)()
local function start(mode,n)
	state.roundId+=1
	heroes.Reset()
	roster=Roster.new({"Blue","Red"})
	users={}
	for id=1,n do
		local side=assert(Roster.join(roster,id))
		users[id]=object({UserId=id,TeamId=side,DraftReadyRound=state.roundId})
	end
	assert(Roster.setMode(roster,1,mode))
	Roster.lock(roster)
end
local function finish()
	assert(#heroes.ConfirmHighlights(state.roundId)==0)
	local taken={Blue={},Red={}}
	for _,p in users do
		assert(p.spawned and p.HeroChosenRound==state.roundId and shared.Config.HeroConfig.Heroes[p.HeroId])
		local side=taken[p.TeamId]
		assert(roster.mode=="Arena" or not side[p.HeroId],"duplicate ally pick")
		side[p.HeroId]=true
	end
end
for id in shared.Config.HeroConfig.Heroes do
	start("SingleLane",10)
	for _,p in users do p.DraftHighlight=id end
	assert(heroes.TrySelect(users[1],id) and heroes.TrySelect(users[2],id))
	Roster.leave(roster,1,60)
	users[3].TeamId="Red" -- the authoritative seat remains Blue
	local ok,reason=heroes.TrySelect(users[3],id)
	assert(not ok and reason=="Героя уже выбрал союзник" and not users[3].spawned and not users[3].HeroChosenRound)
	users[3].TeamId="Blue"
	assert(Roster.join(roster,1,30)=="Blue")
	finish()
end
start("SingleLane",4)
assert(heroes.TrySelect(users[1],"Guy"))
assert(not heroes.TrySelect(users[3],"Guy") and users[3].DraftHighlight=="Guy")
local inactive=heroes.ConfirmHighlights(state.roundId)
assert(#inactive==2 and not users[2].spawned and not users[4].spawned,"Ready alone is not an intentional pick")
assert(users[3].spawned and users[3].HeroId~="Guy","lost direct confirm treated as AFK")
for size=1,5 do
	start("SingleLane",size*2)
	for _,p in users do p.DraftHighlight="Guy" end
	if size>=3 then users[5].DraftHighlight="Neji" end
	heroes.ConfirmHighlights(state.roundId-1)
	assert(not users[1].spawned)
	finish()
	assert(users[1].HeroId=="Guy" and users[2].HeroId=="Guy")
	if size>=3 then assert(users[5].HeroId=="Neji","fallback displaced a distinct choice") end
end
start("Arena",8)
for _,p in users do p.DraftHighlight="Guy" end
finish()
for _,p in users do assert(p.HeroId=="Guy") end
print("PASS team draft: all heroes, 1v1 to 5v5, reconnect, replay, deadline, AFK and Arena mirrors")
