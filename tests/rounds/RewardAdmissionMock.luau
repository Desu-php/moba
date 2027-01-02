--!nocheck
-- Exercise the real MatchService Heartbeat and ArenaReturn handlers. The
-- account health signal, Roblox transport and combat effects are isolated.
local Rules = require("../src/shared/Game/MatchState")
local Roster = require("../src/shared/Game/MatchRoster")
local Shared = {
	Game={MatchState=Rules,MatchRoster=Roster,MatchPacingRules=require("../src/shared/Game/MatchPacingRules"),JungleRules={}},
	Config={GameModeConfig={Teams={},PreparationTime=5}, MinionConfig={UpdateInterval=.2,FirstWaveDelay=10},
		RoundConfig=require("../src/shared/Config/RoundConfig"),Battlefields={DefaultMode="SingleLane"},TowerConfig={},VFXConfig={}},
}
local function noop() end
local function signal()
	return {Connect=function(self,fn) self.fire=fn end}
end
local function object(data)
	function data:GetAttribute(k) return self[k] end
	function data:SetAttribute(k,v) self[k]=v end
	function data:FindFirstChild(key) return self[key] end
	return data
end
local function adapter(data)
	return setmetatable(data or {},{__index=function() return noop end})
end
local function simulate(training)
	local paused, now, done, departures, replay = training, 100, false, {}, nil
	local ids = {"Blue","Red"}
	local roster = Roster.new(ids)
	local users = {}
	for id=1,(if training then 1 else 2) do
		assert(Roster.join(roster,id))
		users[id] = object({UserId=id,DraftReadyRound=1,HeroChosenRound=1})
	end
	assert(Roster.setMode(roster,1,"Arena"))
	Roster.lock(roster)
	local workspace = object({TrainingSize=if training then 4 else nil,GetServerTimeNow=function() return now end})
	local heartbeat, remote, replica = signal(),nil,nil
	local game = {
		RunService={Heartbeat=heartbeat},ReplicatedStorage={WaitForChild=function() return Shared end},
		Players={GetPlayers=function() return users end,GetPlayerByUserId=function(_,id) return users[id] end},
		GetService=function(self,name) return assert(self[name]) end,
	}
	local Instance = {new=function(class)
		local value=object({OnServerEvent=signal()})
		if class=="RemoteEvent" then remote=value.OnServerEvent end
		return value
	end}
	local function yes() return true end
	local function count() return #users end
	local services = {
		AccountService={canStartRewardedMatch=function() return not paused end},
		GameModeService=adapter({RequiresHeroSelection=yes,Layout=function() return {id="Arena",lanes={}} end,
			TeamIds=function() return ids end,MinimumPlayers=count}),
		TeamService=adapter({Count=count,ExpectedPlayers=count,IsParticipant=yes,Loaded=yes,LobbyStarted=yes,
			MatchMode=function() return "Arena" end,Roster=function() return roster end,
			AttachLobby=function(folder) replica=folder end,LeaveResults=function(_,action) table.insert(departures,action) end,
			Reset=function(_,again) replay=again end}),
		HeroService=adapter({AllReady=yes}),
		BaseService=adapter({Destroyed={Event=signal()}}), DamageService=adapter({Applied={Event=signal()}}),
		CombatService={AttackStarted={Event=signal()}}, TowerService=adapter({Event={Event=signal()}}),
		MinionAIService=adapter({Shot={Event=signal()}}),
		ArenaService=adapter({step=function() return done end,finish=function(state) assert(Rules.finish(state,now,"Blue")) end}),
	}
	local script = {Parent=setmetatable(services,{__index=function() return adapter() end})}
	local function require(module) return assert(module) end
	local match=(function()
-- MODULE MatchService
	end)()
	match.Start(users)
	local state=match.GetState()
	local function tick()
		now+=1
		heartbeat.fire(.1)
	end
	local function click(id,action) remote.fire(users[id],action,state.roundId) end
	tick()
	assert(state.phase=="Preparing")
	for _=1,Shared.Config.GameModeConfig.PreparationTime do tick() end
	assert(state.phase=="InProgress")
	if not training then
		paused=true
		Roster.leave(roster,2,now+60)
		tick()
		assert(state.phase=="InProgress" and replica.OpponentEnds)
		assert(Roster.join(roster,2,now))
		tick()
		assert(state.phase=="InProgress" and not replica.OpponentEnds)
		paused=false
	end
	done=true
	tick()
	assert(state.phase=="Finished" and replica.FinishReason=="Time" and replica.ReplayAvailable)
	if training then
		click(1,"Quick")
		assert(#departures==0 and replica.RewardsPaused)
		click(1,"Replay")
		assert(replay and state.roundId==2)
		return
	end
	click(1,"Replay")
	assert(replica.ReplayVotes==1)
	paused=true
	-- Stale UI and forged requests before the next Heartbeat.
	for _,action in {"Replay","Quick","Search"} do click(2,action) end
	assert(state.roundId==1 and not replay and #departures==0)
	tick()
	assert(replica.RewardsPaused and not replica.ReplayAvailable and replica.ReplayVotes==0 and not users[1].ReplayVoted)
	paused=false
	tick()
	assert(replica.ReplayAvailable)
	click(2,"Replay")
	assert(not replay and replica.ReplayVotes==1)
	click(1,"Replay")
	assert(replay and state.roundId==2)
	for _,p in users do p.HeroChosenRound,p.DraftReadyRound,p.ReplayVoted=2,2,nil end
	tick()
	assert(state.phase=="Preparing")
	while state.preparationEnds-now>2 do tick() end
	local scheduled=state.preparationEnds
	paused=true
	tick()
	assert(scheduled-now==1)
	assert(state.phase=="Finished" and replica.FinishReason=="Cancelled" and replica.StartBlocked)
	click(1,"Search")
	click(1,"Village")
	assert(#departures==1 and departures[1]=="Village")
end
simulate(false)
simulate(true)
print("PASS match handlers: pause preserves battle, reconnect and training replay, rejects stale repeat and cancels 1 s before combat")
