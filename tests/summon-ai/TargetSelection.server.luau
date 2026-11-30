--!nocheck
-- Run as a server Script in a Studio solo match.
assert(game:GetService("RunService"):IsStudio())
local services = game.ServerScriptService.Server.Services
local targeting = require(services.SummonTargeting)
local field = require(services.KakashiField)
local snakes = require(services.SasukeSummonService)
local player = assert(game.Players:GetPlayers()[1])
local owner = assert(player.Character)
local origin = Vector3.new(750, 505, 750)
local profile = { acquire = 32, pursue = 48, leash = 70 }
local results = {}
local function check(name, pass)
	assert(pass, name)
	table.insert(results, name)
	script:SetAttribute("Checks", table.concat(results, ", "))
end
local function waitFor(fn)
	local deadline = os.clock() + 8
	repeat
		if fn() then return true end
		task.wait(.1)
	until os.clock() > deadline
	return false
end
local objects = Instance.new("Folder")
objects.Parent = workspace
local function part(parent, name, position, size)
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.Position, p.Size = name, true, position, size
	p.Parent = parent
	return p
end
local function dummy(name, offset, team, kind)
	local m = Instance.new("Model")
	m.Name = name
	m:SetAttribute("TeamId", team)
	m:SetAttribute("RoundId", owner:GetAttribute("RoundId"))
	m:SetAttribute("EntityKind", kind or "Minion")
	local root = part(m, "HumanoidRootPart", origin + offset, Vector3.new(2, 3, 2))
	root.CanCollide = false
	m.PrimaryPart = root
	local hp = Instance.new("Humanoid")
	hp.RequiresNeck = false
	hp.MaxHealth, hp.Health = 5000, 5000
	hp.Parent = m
	m.Parent = objects
	return m, hp
end
local ok, reason = xpcall(function()
	local team = owner:GetAttribute("TeamId")
	local enemy = if team == "Blue" then "Red" else "Blue"
	part(objects, "Floor", origin - Vector3.yAxis*4, Vector3.new(180, 2, 180))
	owner:PivotTo(CFrame.new(origin))
	dummy("Friend", Vector3.xAxis*2, team)
	local hidden = dummy("BehindWall", Vector3.xAxis*10, enemy)
	local wall = part(objects, "Wall", origin + Vector3.xAxis*5, Vector3.new(1, 14, 8))
	local open, hp = dummy("InSight", Vector3.zAxis*15, enemy)
	local protected = dummy("Invulnerable", -Vector3.zAxis*3, enemy)
	Instance.new("ForceField", protected)
	task.wait(.25)
	check("visible enemy before occluded enemy, ally or shield", targeting.choose(owner, origin, hidden, profile, origin) == open)
	hp.Health = 0
	check("retarget on death", targeting.choose(owner, origin, open, profile, origin) == hidden)
	wall:Destroy()
	hidden:PivotTo(CFrame.new(origin + Vector3.xAxis*39))
	check("pursuit beyond acquisition", targeting.choose(owner, origin, hidden, profile, origin) == hidden)
	check("owner leash", targeting.choose(owner, origin, hidden, profile, origin - Vector3.xAxis*40) == nil)
	hidden:PivotTo(CFrame.new(origin + Vector3.xAxis*13))
	local second = dummy("FutureSummon", -Vector3.xAxis*16, enemy, "Summon")
	second:SetAttribute("AutonomousSummon", true)
	task.wait(.3)
	check("clone pack distributes attackers", targeting.choose(owner, origin, nil, profile, origin, {[hidden] = 4}) == second)
	local dog = assert(field.summon(owner,"Ninken",1,hidden,35,30,0,function() return true end,origin))
	check("ninken chooses and bites", waitFor(function() return dog:GetAttribute("KakashiBiteAt") ~= nil and hidden.Humanoid.Health < 5000 end))
	hidden.Humanoid.Health = 0
	check("ninken switches victims", waitFor(function() return dog:GetAttribute("SummonTarget") == second.Name end))
	local visual = Instance.new("BindableEvent", objects)
	check("Aoda spawns", snakes.Spawn(owner, player, 1, origin - Vector3.xAxis*4, visual, function() return true end))
	check("Aoda acquires same surviving enemy", waitFor(function() local s = snakes.Get(owner); return s and s.model:GetAttribute("SummonTarget")==second.Name end))
	local shared = game.ReplicatedStorage.Shared.Abilities
	local session = assert(require(services.NarutoAbilityService).Get(player))
	local clones = require(services.NarutoSummonService)
	local domain = require(shared.CloneState).configure(require(shared.NarutoDefinitions).Clones)
	local now = workspace:GetServerTimeNow()
	local burst = assert(domain.begin(session.clones,now,session.clones.lastRequest + 1,2,0))
	local first = assert(domain.spawnOne(session.clones,burst,now+.02,true,false))
	local clone = assert(clones.Spawn(player,owner,session.clones,first,session.commands))
	check("Naruto clone chooses enemy independently", waitFor(function() return clone:GetAttribute("SummonTarget")==second.Name end))
	local toads = require(services.GamakichiService)
	local toadDomain = require(shared.GamakichiState)
	local state = toadDomain.new()
	local cast = assert(toadDomain.request(state,workspace:GetServerTimeNow(),1,10,10000))
	assert(toads.Spawn(player,owner,state,cast,session.commands))
	check("Gamakichi acquires enemy",waitFor(function() local g=toads.Get(player); return g and g.model:GetAttribute("SummonTarget")==second.Name end))
	second:Destroy()
	protected:Destroy()
	local friend, wounded = dummy("InjuredAlly",owner:GetPivot().LookVector*6,team,"Hero")
	wounded.Health = wounded.MaxHealth*.2
	local nagato = require(services.NagatoSummons)
	owner:SetAttribute("NagatoGestureAt",workspace:GetServerTimeNow())
	local fighter = require(services.FighterStateService).GetOrCreate(owner)
	local nearby = function(point, radius, visit)
		if (friend.PrimaryPart.Position-point).Magnitude <= radius then visit(friend,wounded,friend.PrimaryPart) end
	end
	assert(nagato.cast({id="RinneChameleon",rank=1,source=owner,player=player,root=owner.PrimaryPart,fighter=fighter,
		visual=visual,alive=function() return objects.Parent~=nil end,emit=function() end,nearby=nearby}))
	check("chameleon shelters wounded ally with no enemy",waitFor(function() return friend:GetAttribute("NagatoSheltered")==true end))
end, debug.traceback)
objects:Destroy()
script:SetAttribute("Result", if ok then "PASS" else reason)
