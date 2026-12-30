--!nocheck
-- run-reconnect.ps1 supplies the common Luau CLI fixtures. All joins/leaves,
-- including failed attempts, go through the production Players listeners.
Shared.Config.GameModeConfig = {Teams={{Id="Blue"},{Id="Red"}}}
Shared.Config.RoundConfig = require("../src/shared/Config/RoundConfig")
Shared.Config.Battlefields = require("../src/shared/Config/Battlefields")
Shared.Game.MatchState = require("../src/shared/Game/MatchState")
Shared.Game.MatchPacingRules = require("../src/shared/Game/MatchPacingRules")
Shared.Game.ArenaRules = require("../src/shared/Game/ArenaRules")
Shared.Game.JungleRules = require("../src/shared/Game/JungleRules")
local function noop() end
Shared.Combat = {HeroMovement={bind=noop}}
services.GameModeService.RequiresHeroSelection = function() return true end
services.GameModeService.TeamCapacity = function() return 5 end
services.VillageService = {init=noop, enter=noop, lock=noop, exit=function(p) p.sentBack=true end}

-- SHARED_ENGINE
local Enum = {PlayerPresence={Connected="Connected"}}
local BrickColor = {new=noop}
local Vector3 = {new=function(_,y) return y end}
local online, serial = {}, 0
function Players:GetPlayers() return table.clone(online) end
function workspace:GetAttribute() return nil end
function workspace:SetAttribute(key,value) assert(key=="TrainingSize" and value==nil) end
function task.spawn(callback, ...) callback(...) end
local function flush()
	while #queue>0 do table.remove(queue,1)() end
end
game.RunService = {IsStudio=function() return true end}
game.HttpService = {GenerateGUID=function() serial+=1; return tostring(serial) end}
game.Teams = {FindFirstChild=noop}
game.PhysicsService = {IsCollisionGroupRegistered=function() return true end, CollisionGroupSetCollidable=noop}
game.PrivateServerId = ""
local function folder(children)
	function children:FindFirstChild(name) return self[name] end
	return children
end
local spawnPoint = {IsA=function(_,kind) return kind=="SpawnLocation" end,CFrame=3}
local map = folder({SpawnPoints=folder({Blue=folder({Hero=spawnPoint}),Red=folder({Hero=spawnPoint})})})
services.RejoinDirectory = (function()
-- MODULE RejoinDirectory
end)()
services.TeamService = (function()
-- MODULE TeamService
end)()
-- SHARED_ADAPTERS
local Teams, Directory = services.TeamService, services.RejoinDirectory
active = Shared.Game.MatchState.new({"Blue","Red"})
Teams.BindRound(Resume,noop)
Resume.start()
Progression.Start()
Teams.Start(active,map)

-- Also detect a transient level 1/starting wallet, even when the final
-- values are correct after task.defer drains the player admission queue.
local new = Instance.new
function Instance.new(kind)
	local item = new(kind)
	if kind=="Folder" then
		function item:SetAttribute(key,value)
			if self.Name=="HeroState" and (key=="Level" or key=="Gold") then
				self.first = self.first or {}
				self.first[key] = self.first[key] or value
			end
			self.attributes[key] = value
		end
	end
	return item
end
Progression.Changed.Event:Connect(function(p,reason) if reason=="Reset" then p.reset=true end end)
Economy.GoldChanged.Event:Connect(function(p,_,_,reason) if reason=="Reset" then p.walletReset=true end end)

local function load(p)
	local m = object({HeroId=p:GetAttribute("HeroId")})
	local hp = {Health=1000, MaxHealth=1000, Died=signal(), IsA=function(_,kind) return kind=="Humanoid" end}
	local root = {Position=12, IsA=function(_,kind) return kind=="BasePart" end}
	m.fighter, m.equipped, m.DescendantAdded = {humanoid=hp}, true, signal()
	function m:GetDescendants() return {} end
	function m:FindFirstChildOfClass() return hp end
	function m:FindFirstChild(name) return if name=="Humanoid" then hp else root end
	m.WaitForChild = m.FindFirstChild
	function m:IsDescendantOf() return true end
	function m:GetPivot() return {Y=7,Position=root.Position} end
	function m:PivotTo(frame) root.Position=if type(frame)=="table" then frame.Position else frame end
	p.session = {character=m,pool={mana=500,maximum=500},sage={}}
	p.Character = m
	p.CharacterAdded:Fire(m)
end
local function join(user,hero)
	local p = object({HeroId=hero or "Neji", HeroChosenRound=active.roundId})
	p.UserId, p.DisplayName, p.Parent, p.Presence = user,"Hero",Players,"Connected"
	p.CharacterAdded, p.CharacterRemoving, p.LoadCharacterAsync = signal(),signal(),load
	table.insert(online,p)
	Players.PlayerAdded:Fire(p)
	flush()
	return p
end
local function leave(p,removeFirst)
	if removeFirst then
		-- Deferred removal may run after the Player has lost its parent.
		p.Parent=nil
		p.CharacterRemoving:Fire(p.Character)
		p.Character=nil
	end
	Players.PlayerRemoving:Fire(p)
	p.Parent=nil
	table.remove(online,assert(table.find(online,p)))
	flush()
	assert(not Progression.Get(p) and Economy.GetGold(p)==0)
end
local function update(at)
	now=at
	Teams.Update(now)
	Resume.update()
end

local initial = join(9)
join(11)
assert(Teams.StartLobby(initial) and Teams.MatchMode()=="SingleLane")
active.phase, active.startedAt = "InProgress", now
update(now)
Progression.AddXP(initial,370)
for _,key in {"TotalKills","TotalDeaths","Assists","TotalMinionKills"} do Progression.Increment(initial,key) end
assert(Shop.HandleRequest(initial,1,"IronBlade",1))
initial.Character:PivotTo({Position=64})
initial.Character.fighter.humanoid.Health=320
initial.session.pool.mana=100
local cooldown = now+120 -- span the second 30 s outage as well as the first
initial.Character:SetAttribute("Ready_NejiPalm",cooldown)
local deadline = now+60
leave(initial,true)
local saved = assert(Teams.Snapshot(9))
local function reserved()
	local seat = assert(Teams.Roster().members[9],"valid seat was removed")
	assert(not seat.connected and seat.expires==deadline and Teams.Count()==1)
	assert(Teams.Snapshot(9)==saved and not saved.consumed and Directory.accepts(initial,1,now))
end
reserved()
now+=5
for _,rejected in {{23,"Neji"},{9,"Guy"}} do
	local p=join(rejected[1],rejected[2])
	assert(p.sentBack and not Teams.IsParticipant(p))
	reserved()
	leave(p)
	reserved()
end
print("PASS rejected arrivals preserve the original Valley seat, snapshot and deadline")

now=deadline-.01
local returned = join(9)
local data, hud = Progression.Get(returned), Progression.GetFolder(returned)
assert(saved.consumed and not Teams.Snapshot(9) and not Directory.accepts(returned,1,now))
assert(Teams.IsParticipant(returned) and returned:GetAttribute("TeamId")=="Blue" and Teams.Count()==2)
assert(not returned.reset and not returned.walletReset and hud.first.Level==3 and hud.first.Gold==25)
assert(data.Level==3 and data.CurrentXP==120 and Economy.GetGold(returned)==25 and data.Owned.IronBlade)
assert(data.TotalKills==1 and data.TotalDeaths==1 and data.Assists==1 and data.TotalMinionKills==1)
returned.Presence="Loading"
update(deadline+1)
assert(not returned.Character)
returned.Presence="Connected"
update(now)
assert(returned.Character.fighter.humanoid.Health==320 and returned.session.pool.mana==100)
assert(returned.Character:GetPivot().Position==64 and not returned.Character:GetAttribute("CombatDisabled"))
assert(returned.Character:GetAttribute("Ready_NejiPalm")==cooldown)
print("PASS replacement Player at 59.99s, first replicated profile, wallet, KDA, equipment and delayed load")

local duplicate=join(9)
assert(duplicate.sentBack and not Teams.IsParticipant(duplicate))
leave(duplicate)
assert(Teams.IsParticipant(returned) and Teams.Count()==2 and not Teams.Snapshot(9))
assert(Economy.GetGold(returned)==25 and not Directory.accepts(returned,1,now))
print("PASS removing a duplicate arrival cannot evict the connected owner")

leave(returned)
now+=30
returned=join(9)
update(now)
assert(Teams.IsParticipant(returned) and Teams.Count()==2 and returned:GetAttribute("TeamId")=="Blue")
assert(not Teams.Snapshot(9) and Economy.GetGold(returned)==25 and Progression.Get(returned).Owned.IronBlade)
assert(returned.Character.fighter.humanoid.Health==320 and returned.session.pool.mana==100)
assert(returned.Character:GetAttribute("Ready_NejiPalm")==cooldown)
print("PASS reconnect after 30 seconds with the original side, HP, chakra, gear and wallet")

local function die(p)
	local hp=p.Character.fighter.humanoid
	hp.Health=0
	hp.Died:Fire()
	local due=assert(p:GetAttribute("RespawnAt"))
	leave(p)
	return due
end
local due=die(returned)
now+=1
local dead=join(9)
assert(dead:GetAttribute("RespawnAt")==due and Progression.Get(dead).Owned.IronBlade)
update(due-.01)
assert(not dead.Character)
update(due)
assert(dead.Character.fighter.humanoid.Health==1000 and not dead:GetAttribute("RespawnAt"))
assert(dead.Character:GetPivot().Position~=64)
assert(dead.Character:GetAttribute("Ready_NejiPalm")==cooldown)
now=die(dead)+1
local overdue=join(9)
update(now)
assert(Teams.IsSpawnReady(overdue) and not overdue:GetAttribute("RespawnAt"))
leave(overdue)
now+=60
local late=join(9)
assert(late.sentBack and not Teams.IsParticipant(late) and Teams.Count()==1 and not Directory.accepts(late,1,now))
print("PASS original respawn deadline, elapsed death timer and exact 60s cutoff")
leave(late)
now+=.01
local expired=join(9)
assert(expired.sentBack and not Teams.IsParticipant(expired) and Teams.Count()==1 and not Directory.accepts(expired,1,now))
print("PASS replacement Player at 60.01s denied")
