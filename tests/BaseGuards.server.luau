--!nocheck
-- Studio only. Put in ServerScriptService in a *disposable* test place.
-- Start a fresh solo match and stay on the fountain. This test destroys
-- both external towers and kills the melee guard in each courtyard.
local Run = game:GetService("RunService")
assert(Run:IsStudio() and Run:IsServer(), "Studio server only")
script:SetAttribute("Completed", false)
script:SetAttribute("Error", "")
local fixtures, connections = {}, {}
local function waitFor(label, seconds, probe)
	local deadline = os.clock() + seconds
	repeat
		if probe() then return end
		task.wait()
	until os.clock() >= deadline
	error("BaseGuards timeout: " .. label)
end
local function check()
	local services = game.ServerScriptService:WaitForChild("Server",30):WaitForChild("Services",30)
	local match = require(services.MatchService)
	local damage = require(services.DamageService)
	local fighters = require(services.FighterStateService)
	local mode = require(services.GameModeService)
	local bases = require(services.BaseService)
	local structures = require(services.StructureService)
	waitFor("InProgress", 180, function()
		local state = match.GetState()
		return state and state.phase == "InProgress"
	end)
	local state = match.GetState()
	local layout = mode.Layout()
	script:SetAttribute("Mode", layout.id)
	if layout.id == "Classic" then
		task.wait(.5)
		assert(not workspace:FindFirstChild("BaseGuards"),"Classic spawned guards")
		script:SetAttribute("Spawned",0)
		return
	end
	assert(layout.id == "SingleLane")
	local folder = workspace:WaitForChild("BaseGuards",5)
	assert(folder and #folder:GetChildren()==4, "Expected four guards")
	script:SetAttribute("Spawned",4)
	local sides = {
		{team="Blue",enemy="Red",sign=-1,melee=folder.AnbuWolf,ranged=folder.AnbuFox},
		{team="Red",enemy="Blue",sign=1,melee=folder.GedoMace,ranged=folder.GedoChain},
	}
	local origin = require(game.ReplicatedStorage.Shared.Config.MapConfig).Origin
	local courtX = require(game.ReplicatedStorage.Shared.Game.ValleyPlan).FortressX
	local hits = {}
	local landed = 0
	local function intruder(side)
		local unit=Instance.new("Model")
		table.insert(fixtures, unit)
		unit.Name = "Probe" .. side.enemy
		unit:SetAttribute("TeamId",side.enemy)
		unit:SetAttribute("RoundId",state.roundId)
		unit:SetAttribute("EntityKind","Hero")
		local root=Instance.new("Part")
		root.Name="HumanoidRootPart"
		root.Size=Vector3.new(2,2,1)
		root.Anchored,root.CanCollide,root.CanTouch=true,false,false
		root.Position=origin+Vector3.new((courtX-26)*side.sign,4.8,0)
		root.Parent=unit
		local hp=Instance.new("Humanoid")
		hp.RequiresNeck=false
		hp.MaxHealth,hp.Health=10000,10000
		hp.Parent=unit
		unit.PrimaryPart=root
		unit.Parent=workspace
		assert(fighters.GetOrCreate(unit))
		return unit
	end
	table.insert(connections, damage.Applied.Event:Connect(function(source, victim, amount, _, kind)
		if source.Parent ~= folder or kind ~= "Attack" or not table.find(fixtures,victim) then return end
		hits[source] = {victim=victim,amount=amount,kind=victim:GetAttribute("EntityKind")}
		landed += 1
		script:SetAttribute("Hits",landed)
	end))
	for _,s in sides do
		for _,g in {s.melee,s.ranged} do
			assert(g:GetAttribute("TeamId")==s.team and g:GetAttribute("RoundId")==state.roundId)
			assert(g:GetAttribute("NpcSkin")==g.Name and g:GetAttribute("NpcToken"))
			assert(g:GetAttribute("GuardRanged")==(g==s.ranged))
			assert(g.Humanoid.Health==(if g==s.melee then 2400 else 1800))
			assert(g:GetAttribute("MagicResistance")==20)
			assert(not g:GetAttribute("Lane") and g:GetAttribute("MinionType")=="Guard")
		end
		s.post=s.melee.PrimaryPart.Position
		s.unit=intruder(s)
		s.core=bases.Get(s.team)
		assert(structures.BaseBlockers(s.team)==1 and damage.Apply(s.unit,s.core.humanoid,10,"Pure")==0)
	end
	waitFor("both attacks on both sides",6,function()
		for _,s in sides do if not hits[s.melee] or not hits[s.ranged] then return false end end
		return true
	end)
	for _,s in sides do
		assert(hits[s.melee].amount==110 and hits[s.ranged].amount==85,"wrong raw damage")
		assert(not s.melee:GetAttribute("GuardCastAt") and not s.ranged:GetAttribute("GuardCastAt"),"cast on one")
		assert(hits[s.melee].victim==s.unit and hits[s.ranged].victim==s.unit,"wrong target")
		assert((s.post-s.melee.PrimaryPart.Position).Magnitude>2,"no pursuit")
		s.unit.PrimaryPart.Position=origin+Vector3.new((courtX-81)*s.sign,4.8,0)
	end
	script:SetAttribute("Attackers",4)
	waitFor("return to posts",6,function()
		for _,s in sides do if (s.post-s.melee.PrimaryPart.Position).Magnitude>1.3 then return false end end
		return true
	end)
	local prior=landed
	task.wait(.75)
	assert(prior==landed,"hit outside the court")
	script:SetAttribute("Returned",2)
	for _,s in sides do
		local tower=assert(structures.FrontTower(s.team,"Mid"))
		assert(damage.Apply(s.unit,tower.humanoid,100000,"Pure")>0 and tower.humanoid.Health==0)
		assert(structures.BaseBlockers(s.team)==0 and damage.Apply(s.unit,s.core.humanoid,10,"Pure")>0,
			"guards unexpectedly shield the core")
		assert(damage.Apply(s.unit,s.melee.Humanoid,10000,"Pure")>0)
		hits[s.ranged]=nil
		s.unit:SetAttribute("EntityKind",if s.sign==1 then "Summon" else "Minion")
		s.unit:SetAttribute("AutonomousSummon",s.sign==1)
		s.unit.PrimaryPart.Position=origin+Vector3.new((courtX-26)*s.sign,4.8,0)
	end
	script:SetAttribute("ExposedBases",2)
	waitFor("survivors hit summon and minion",5,function()
		for _,s in sides do
			if s.melee.Parent or not hits[s.ranged] or hits[s.ranged].kind~=s.unit:GetAttribute("EntityKind") then return false end
		end
		return true
	end)
	task.wait(2)
	assert(#folder:GetChildren()==2 and folder:FindFirstChild("AnbuFox") and folder:FindFirstChild("GedoChain"),
		"unexpected respawn")
	script:SetAttribute("Survivors",2)
end
local ok, err = xpcall(check,debug.traceback)
for _,c in connections do c:Disconnect() end
for _,m in fixtures do m:Destroy() end
if not ok then script:SetAttribute("Error",tostring(err)); warn(err) end
script:SetAttribute("Completed",true)
