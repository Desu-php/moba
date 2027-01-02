--!nocheck
-- Run with run-village-seats.ps1. Real player admission, village, queues and
-- draft. Stand in for Roblox services, character geometry and the network.
local function simulate(studio, capacity, arrivals, exits, visitors)
local function noop() end
local task = {spawn=function(fn,...) fn(...) end, wait=noop}
task.defer=task.spawn
-- SHARED_FIXTURE
local departures, records, reads, writes = {}, {}, 0, 0
local pauseAfterCommit=false
local transport = script.Parent.LobbyTransport
transport.returnToVillage = function() error("visitor bounced back") end
transport.depart = function(mode,group,fail,users,reservation,training,expires)
	assert(not departures[mode] and #users>=#group)
	departures[mode]={group=group,users=users,reservation=reservation,fail=fail,expires=expires}
end
function game.MemoryStoreService:GetHashMap()
	return {GetAsync=function(_,key)
		assert(key=="All")
		reads+=1
		return records[key]
	end, UpdateAsync=function(_,key,update)
		assert(key=="All")
		writes+=1
		records[key]=update(records[key])
		if pauseAfterCommit then paused=true end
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
function players:GetPlayerByUserId(id)
	for _,p in self.list do if p.UserId==id then return p end end
end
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
local function spawnVisitor(p)
	local root=Instance.new("Part")
	function root:IsA(kind) return kind=="BasePart" end
	local model=attributes({HumanoidRootPart=root,Humanoid={Health=100,Move=noop},Destroy=noop})
	function model:FindFirstChild(key) return self[key] end
	model.FindFirstChildOfClass=model.FindFirstChild
	function model:PivotTo(at) root.Position=at end
	p.Character,p.HeroSpawnReady=model,true
	service.place(p,model,p.RespawnLocation)
end
local function join(id)
	local p=attributes({UserId=id,Parent=players,PartyId="",CharacterAdded=signal(),CharacterRemoving=signal()})
	function p:GetJoinData() return {} end
	table.insert(players.list,p)
	players.PlayerAdded.fire(p)
	assert(p.InVillage and p.Neutral and not p.TeamId and not p.Spectating and not teams.IsParticipant(p))
	assert(p.RespawnLocation and not p.QueueStatus)
	spawnVisitor(p)
	return p
end
local function step()
	now+=.2
	service.update(now)
end
local function stand(i,key)
	players.list[i].Character.HumanoidRootPart.Position=cfg.Origin+cfg.Pads[key].Offset+V(0,3,0)
end
if arrivals then
	-- Drive the real queue and roster. Only character respawns and round boundaries are simulated here.
	for _,id in arrivals do join(id) end
	step()
	assert(teams.Host().UserId==arrivals[1] and lobby.Host==arrivals[1])
	local function queue(mode)
		for i=1,4 do
			stand(i,mode.."4_"..i)
			step()
			if i<4 then
				assert(not teams.LobbyStarted())
				for j=1,i do
					local p=players.list[j]
					assert(p.QueueStatus=="Searching" and p.QueueCount==i and p.QueuePad==mode.."4_"..j)
				end
			end
		end
		assert(teams.LobbyStarted() and teams.Count()==4 and teams.ExpectedPlayers()==4)
		assert(teams.MatchMode()==mode and not workspace.TrainingSize and lobby.Host==teams.Host().UserId)
		for i,p in players.list do
			assert(teams.IsParticipant(p) and not p.QueueStatus and not p.InVillage)
			if mode=="SingleLane" then assert(p.TeamId==(if i%2==1 then "Blue" else "Red")) end
		end
	end
	queue("Arena")
	local first=teams.Host()
	state.roundId+=1
	teams.Reset(state.roundId,true)
	assert(teams.MatchMode()=="Arena" and teams.Host()==first and lobby.Host==first.UserId)
	assert(teams.Count()==4 and teams.ExpectedPlayers()==4)
	state.phase="Finished"
	for _,i in exits do teams.LeaveResults(players.list[i],"Village") end
	assert(next(teams.Roster().members)==nil)
	state.phase="WaitingForPlayers"
	state.roundId+=1
	teams.Reset(state.roundId,false)
	assert(not teams.LobbyStarted() and teams.Count()==4 and teams.ExpectedPlayers()==0)
	-- With no retained members, Reset orders all returning visitors by user ID.
	local expected=math.min(table.unpack(arrivals))
	assert(teams.Host().UserId==expected and lobby.Host==expected)
	for _,p in players.list do
		assert(p.InVillage and not p.TeamId and not p.Spectating and not p.QueueStatus and not teams.IsParticipant(p))
		spawnVisitor(p)
	end
	step()
	queue("SingleLane")
	assert(state.teams.Blue.count==2 and state.teams.Red.count==2)
	return first.UserId~=expected
end
local count=visitors or capacity
local used={}
for i=1,count do
	local p=join(i)
	assert(not used[p.RespawnLocation.Position])
	used[p.RespawnLocation.Position]=true
end
step()
assert(teams.Count()==count and teams.ExpectedPlayers()==0 and next(teams.Roster().members)==nil)
assert(state.teams.Blue.count==0 and state.teams.Red.count==0 and not teams.StartLobby(players.list[1]))
assert(lobby.Visitors==count and not lobby.Started)
for i=1,30 do
	local p=table.remove(players.list,math.min(11,count))
	p.Parent=nil
	players.PlayerRemoving.fire(p)
	local replacement=join(capacity+i)
	assert(replacement.RespawnLocation==p.RespawnLocation and teams.Count()==count)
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
-- No request per frame or per circle while visitors are only watching.
assert(writes==0 and (if studio then reads==0 else reads>=18 and reads<=21))
assert(lobby.WaitingSingleLane10==0 and lobby.WaitingArena8==0)
table.sort(samples)
print("PASS admission, 30 replacements, 500 scans",count,"studio",studio,"p50/p95/p99/max ms",
	samples[250],samples[475],samples[495],samples[500],"reads",reads)
if visitors then return end
for i=1,10 do stand(capacity-10+i,"SingleLane10_"..i) end
if not studio then
	for i=1,8 do stand(i,"Arena8_"..i) end
	stand(11,"SingleLane4_1")
	step()
	assert(writes==1 and lobby.WaitingSingleLane4==1 and lobby.WaitingSingleLane4Blue==1)
	assert(lobby.WaitingSingleLane10==0 and lobby.WaitingArena8==0)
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
	local last=players.list[capacity]
	valley.fail(last)
	local token=assert(last.QueueRetry)
	departures.SingleLane=nil
	remotes.Leave(last,"Retry",token)
	local resumed=assert(departures.SingleLane)
	assert(#resumed.group==1 and resumed.group[1]==last and resumed.reservation==valley.reservation)
	assert(resumed.users==valley.users and resumed.expires==valley.expires and last.QueueSide=="Red")
	remotes.Leave(last,"Retry",token)
	resumed.fail(last)
	local player=players.list[1]
	arena.fail(player)
	local retry=assert(player.QueueRetry)
	departures.Arena=nil
	paused=true
	assert(now<arena.expires)
	remotes.Leave(player,"Retry",retry)
	assert(not departures.Arena and not player.QueueStatus and not player.QueueRetry and not player.Character.HumanoidRootPart.Anchored)
	print("PASS paused server rejects retry of a still-valid issued ticket and releases visitor")
	paused=false
	now=resumed.expires
	remotes.Leave(last,"Retry",last.QueueRetry)
	step()
	assert(last.QueueStatus=="Searching" and last.QueueSize==10 and last.QueueSide=="Red")
	remotes.Leave(last)
	assert(not last.QueueStatus and not last.QueueSide)
	print("PASS single-member retry, exact manifest, deadline falls back to search on original team")
	-- The reservation has already committed when the losing server receives
	-- the reply. Its local group must not be teleported by a stale callback.
	stand(13,"Arena2_1")
	stand(14,"Arena2_2")
	pauseAfterCommit=true
	now+=3
	step()
	assert(paused and not departures.Arena)
	step()
	for _,i in {12,13,14} do
		local p=players.list[i]
		assert(not p.QueueStatus and not p.QueuePad and not p.Character.HumanoidRootPart.Anchored)
	end
	print("PASS late queue commit after pause cannot dispatch either local group")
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

for _,n in {1,2,5,10,11} do simulate(false,30,nil,nil,n) end
simulate(false,30)
simulate(true,30)
simulate(false,60)

local function permutations(list,k,visit)
	if k>#list then visit(list) return end
	for i=k,#list do
		list[i],list[k]=list[k],list[i]
		permutations(list,k+1,visit)
		list[i],list[k]=list[k],list[i]
	end
end
local cases,changed=0,0
local function check(ids,exits)
	if simulate(true,30,ids,exits) then changed+=1 end
	cases+=1
end
if ...=="all-returns" then
	for _,group in {{-1,-2,-3,-4},{7,22,35,50}} do
		permutations(group,1,function(ids)
			permutations({1,2,3,4},1,function(exits) check(ids,exits) end)
		end)
	end
	assert(cases==1152)
else
	check({-1,-2,-3,-4},{1,2,3,4})
	check({7,22,35,50},{4,2,3,1})
end
assert(changed>0 and changed<cases)
print("PASS Arena queue, replay, four exits, village, Valley 2v2 | cases",cases,"changed hosts",changed)
