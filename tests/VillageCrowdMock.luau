--!nocheck
-- Run with run-village-seats.ps1. Real player admission, village, queues and
-- draft. Stand in for Roblox services, character geometry and the network.
local function simulate(studio, capacity)
local function noop() end
local task = {spawn=function(fn,...) fn(...) end, wait=noop}
task.defer=task.spawn
-- SHARED_FIXTURE
local departures, records = {}, {}
local transport = script.Parent.LobbyTransport
transport.returnToVillage = function() error("visitor bounced back") end
transport.depart = function(mode,group,_,users,reservation)
	assert(not departures[mode] and #users==#group)
	departures[mode]={group=group,users=users,reservation=reservation}
end
function game.MemoryStoreService:GetHashMap()
	return {UpdateAsync=function(_,key,update)
		records[key]=update(records[key])
		return records[key]
	end}
end
script.Parent.RejoinDirectory.lookup = noop
script.Parent.VillageService = service
script.Parent.GameModeService = {
	RequiresHeroSelection=function() return true end, TeamCapacity=function() return 5 end,
	Layout=function() return {id="SingleLane"} end,
}
shared.Config.GameModeConfig = {Teams={{Id="Blue"},{Id="Red"}}}
shared.Config.RoundConfig = loadModule("../src/shared/Config/RoundConfig")
shared.Config.Battlefields = loadModule("../src/shared/Config/Battlefields")
shared.Game.MatchRoster = loadModule("../src/shared/Game/MatchRoster")
shared.Game.MatchState = loadModule("../src/shared/Game/MatchState")
shared.Game.MatchPacingRules = loadModule("../src/shared/Game/MatchPacingRules")
shared.Game.ArenaRules = loadModule("../src/shared/Game/ArenaRules")
shared.Game.JungleRules = loadModule("../src/shared/Game/JungleRules")
shared.Combat={HeroMovement={bind=noop}}
local BrickColor={new=noop}
game.Teams={FindFirstChild=noop}
players.PlayerAdded,players.MaxPlayers=signal(),capacity
attributes(workspace)
local teams=(function()
-- MODULE TeamService
end)()
local state=shared.Game.MatchState.new({"Blue","Red"})
teams.Start(state,{SpawnPoints={Blue={Hero={}},Red={Hero={}}}})
local attach=service.attach
function service.attach(folder,launch)
	lobby=folder
	attach(folder,launch)
end
teams.AttachLobby(attributes({}))
local function join(id)
	local p=attributes({UserId=id,Parent=players,PartyId="",CharacterAdded=signal(),CharacterRemoving=signal()})
	function p:GetJoinData() return {} end
	table.insert(players.list,p)
	players.PlayerAdded.fire(p)
	assert(p.InVillage and p.Neutral and not p.TeamId and not p.Spectating and not teams.IsParticipant(p))
	assert(p.RespawnLocation and not p.QueueStatus)
	local root=Instance.new("Part")
	function root:IsA(kind) return kind=="BasePart" end
	local model=attributes({HumanoidRootPart=root,Humanoid={Health=100,Move=noop},Destroy=noop})
	function model:FindFirstChild(key) return self[key] end
	model.FindFirstChildOfClass=model.FindFirstChild
	function model:PivotTo(at) root.Position=at end
	p.Character,p.HeroSpawnReady=model,true
	service.place(p,model,p.RespawnLocation)
	return p
end
local function step()
	now+=.2
	service.update(now)
end
local function stand(i,key)
	players.list[i].Character.HumanoidRootPart.Position=cfg.Origin+cfg.Pads[key].Offset+V(0,3,0)
end
local used={}
for i=1,capacity do
	local p=join(i)
	assert(not used[p.RespawnLocation.Position])
	used[p.RespawnLocation.Position]=true
end
step()
assert(teams.Count()==capacity and teams.ExpectedPlayers()==0 and next(teams.Roster().members)==nil)
assert(state.teams.Blue.count==0 and state.teams.Red.count==0 and not teams.StartLobby(players.list[1]))
assert(lobby.Visitors==capacity and not lobby.Started)
for i=1,30 do
	local p=table.remove(players.list,11)
	p.Parent=nil
	players.PlayerRemoving.fire(p)
	local replacement=join(capacity+i)
	assert(replacement.RespawnLocation==p.RespawnLocation and teams.Count()==capacity)
end
local samples={}
for i=1,500 do
	for j,p in players.list do
		p.Character.HumanoidRootPart.Position=cfg.Origin+V(9.1,3,cfg.MinZ+(i+j)%(cfg.MaxZ-cfg.MinZ))
	end
	local before=os.clock()
	step()
	samples[i]=1000*(os.clock()-before)
	for _,p in players.list do assert(not p.QueueStatus and not p.QueuePad) end
end
table.sort(samples)
print("PASS admission, 30 replacements, 500 scans",capacity,"visitors, CLI p95 ms",samples[475])
for i=1,10 do stand(capacity-10+i,"SingleLane10_"..i) end
if not studio then
	for i=1,8 do stand(i,"Arena8_"..i) end
	stand(11,"SingleLane4_1")
	step()
	local valley,arena=departures.SingleLane,departures.Arena
	assert(#valley.users==10 and #arena.users==8 and valley.reservation~=arena.reservation)
	assert(not teams.LobbyStarted() and teams.ExpectedPlayers()==0)
	for i,p in players.list do
		if i<=8 or i>capacity-10 then
			assert(p.QueueStatus=="Departing" and not p.TeamId)
		elseif i==11 then
			assert(p.QueueStatus=="Searching" and p.QueueCount==1)
		else
			assert(p.InVillage and not p.QueueStatus and not p.Character.HumanoidRootPart.Anchored)
		end
	end
	remotes.Leave(players.list[11])
	stand(12,"Arena4_4")
	step()
	assert(not players.list[11].QueueStatus and players.list[12].QueueStatus=="Searching")
	print("PASS separate 5v5 and Arena 8 transports, bystanders can queue and cancel")
else
	step()
	local function checkMatch()
		assert(teams.LobbyStarted() and teams.Count()==10 and teams.ExpectedPlayers()==10)
		assert(state.teams.Blue.count==5 and state.teams.Red.count==5)
		for i,p in players.list do
			if i>capacity-10 then
				assert(teams.IsParticipant(p) and p.TeamId==(if i%2==1 then "Blue" else "Red"))
			else
				assert(p.InVillage and not p.TeamId and not teams.IsParticipant(p))
			end
		end
	end
	checkMatch()
	state.roundId+=1
	teams.Reset(state.roundId,true)
	checkMatch()
	state.roundId+=1
	teams.Reset(state.roundId,false)
	assert(teams.Count()==capacity and not teams.LobbyStarted() and not next(teams.Roster().members))
	for _,p in players.list do assert(p.InVillage and not p.TeamId and not p.Spectating) end
	print("PASS last ten visitors draft, rematch, original sides and full return")
end
end

simulate(false,30)
simulate(true,30)
simulate(false,60)
