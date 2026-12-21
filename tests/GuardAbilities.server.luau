--!nocheck
-- Disposable Studio server, fresh SingleLane match. Stay at the fountain.
-- The first group is exactly one hero, one minion and one summon per side.
-- The second cast also has to handle 30 more summons in each courtyard.
assert(game:GetService("RunService"):IsStudio() and game:GetService("RunService"):IsServer())
script:SetAttribute("Completed", false)
script:SetAttribute("Error", "")
local services = game.ServerScriptService.Server.Services
local body = require(services.NpcBody)
local damage = require(services.DamageService)
local fighters = require(services.FighterStateService)
local match = require(services.MatchService)
local fixtures, hits, connections = {}, {}, {}

local function waitFor(label, seconds, probe)
	local deadline = os.clock() + seconds
	repeat
		if probe() then return end
		task.wait()
	until os.clock() >= deadline
	error("GuardAbilities timeout: " .. label)
end

local function check()
	waitFor("match",180,function() return match.GetState() and match.GetState().phase=="InProgress" end)
	local folder = assert(workspace:WaitForChild("BaseGuards",5),"SingleLane only")
	local sides = {
		{melee=folder.AnbuWolf, ranged=folder.AnbuFox, enemy="Red"},
		{melee=folder.GedoMace, ranged=folder.GedoChain, enemy="Blue"},
	}
	local function spawn(s, kind, offset)
		-- As in the game, a dead NPC must not turn its root into a solid
		-- obstacle on top of a live enemy and block the melee approach.
		local m = body.combat(CFrame.new(s.center + offset),Vector3.new(2,2,1),2)
		table.insert(fixtures,m)
		m.Name = "CourtyardProbe" .. #fixtures
		m:SetAttribute("TeamId",s.enemy)
		m:SetAttribute("RoundId",match.GetState().roundId)
		m:SetAttribute("EntityKind",kind)
		if kind=="Summon" then m:SetAttribute("AutonomousSummon",true) end
		m.Humanoid.MaxHealth,m.Humanoid.Health = 20000,20000
		m.Parent = workspace
		assert(fighters.GetOrCreate(m))
		return m
	end
	local total = 0
	table.insert(connections,damage.Applied.Event:Connect(function(source,target,amount,_,kind)
		if kind~="Area" or source.Parent~=folder then return end
		local record = hits[source]
		record[target] = (record[target] or 0)+1
		if amount~=(if source:GetAttribute("GuardRanged") then 100 else 140) then
			script:SetAttribute("WrongDamage",amount)
		end
		total+=1
	end))
	local function noCast()
		for _,s in sides do
			assert(not s.melee:GetAttribute("GuardCastAt") and not s.ranged:GetAttribute("GuardCastAt"),
				"cast below threshold or while silenced")
		end
	end
	for _,s in sides do
		hits[s.melee],hits[s.ranged] = {},{}
		local a,b = s.melee.PrimaryPart,s.ranged.PrimaryPart
		s.center = (a.Position+b.Position)*.5 + a.CFrame.LookVector*8
		s.hero = spawn(s,"Hero",Vector3.zero)
		s.creep = spawn(s,"Minion",Vector3.zAxis)
		s.summon = spawn(s,"Summon",-Vector3.zAxis)
		s.shield = Instance.new("ForceField",s.summon)
		local ally = spawn(s,"Minion",Vector3.xAxis)
		ally:SetAttribute("TeamId",s.melee:GetAttribute("TeamId"))
		local hidden = spawn(s,"Hero",-Vector3.xAxis)
		hidden:SetAttribute("NagatoHidden",true)
		local otherRound = spawn(s,"Minion",Vector3.zero)
		otherRound:SetAttribute("RoundId",match.GetState().roundId+1)
		spawn(s,"Minion",Vector3.yAxis*18)
		spawn(s,"Minion",Vector3.zero).Humanoid.Health=0
		assert(damage.Apply(s.hero,s.melee.Humanoid,500,"Area")==400,"resistance")
		assert(damage.Apply(s.hero,s.ranged.Humanoid,100,"Area")==80,"ranged resistance")
	end
	task.wait(.55)
	noCast()
	for _,s in sides do
		for _,g in {s.melee,s.ranged} do g:SetAttribute("NejiSilenceUntil",workspace:GetServerTimeNow()+5) end
		s.shield:Destroy()
	end
	task.wait(.45)
	noCast()
	for _,s in sides do
		for _,g in {s.melee,s.ranged} do g:SetAttribute("NejiSilenceUntil",nil) end
	end
	waitFor("four casts on three",2,function() return total>=12 end)
	assert(total==12 and not script:GetAttribute("WrongDamage"),"unexpected first hits")
	for _,s in sides do
		s.first = {}
		for _,g in {s.melee,s.ranged} do
			s.first[g] = assert(g:GetAttribute("GuardCastAt"))
			assert(g:GetAttribute("GuardCastOrigin"),"missing visual")
			for _,m in {s.hero,s.creep,s.summon} do
				assert(hits[g][m]==1 and m:GetAttribute("KunaiSlowUntil") and math.abs(m.Humanoid.WalkSpeed-11.2)<.01,"hit or slow")
			end
		end
		assert(s.melee.Humanoid.Health==2240,"heal once per cast")
		assert(s.ranged.Humanoid.Health==1720,"ranged should not heal")
		fighters.ApplyKunaiSlow(s.hero,4)
		local longer = s.hero:GetAttribute("KunaiSlowUntil")
		fighters.ApplyKunaiSlow(s.hero,2)
		assert(s.hero:GetAttribute("KunaiSlowUntil")==longer,"shortened an existing slow")
	end
	script:SetAttribute("FirstHits",total)
	task.wait(2.25)
	for _,s in sides do
		assert(not s.creep:GetAttribute("KunaiSlowUntil") and s.creep.Humanoid.WalkSpeed==16,"slow did not expire")
		assert(s.hero:GetAttribute("KunaiSlowUntil"),"longer slow removed")
		assert(s.ranged:GetAttribute("GuardAttackAt") and s.melee:GetAttribute("GuardAttackAt"),"missing regular attacks")
		s.crowd = {}
		for i=1,30 do table.insert(s.crowd,spawn(s,"Summon",Vector3.new((i%6)-3,0,math.floor(i/6)-2))) end
	end
	assert(total==12,"early recast")
	waitFor("second casts",10,function() return total>=144 end)
	task.wait(.25)
	assert(total==144 and not script:GetAttribute("WrongDamage"),"unexpected crowd hits")
	for _,s in sides do
		for _,g in {s.melee,s.ranged} do
			local elapsed = g:GetAttribute("GuardCastAt")-s.first[g]
			local cd = if g==s.melee then 8 else 10
			assert(elapsed>=cd and elapsed<cd+1,"cooldown drift")
			for _,m in {s.hero,s.creep,s.summon} do assert(hits[g][m]==2,"repeat hit") end
			for _,m in s.crowd do assert(hits[g][m]==1,"duplicate or missed summon") end
		end
		assert(s.melee.Humanoid.Health==2400,"heal cap")
	end
	script:SetAttribute("TotalHits",total)
end
local ok,err=xpcall(check,debug.traceback)
for _,c in connections do c:Disconnect() end
for _,m in fixtures do m:Destroy() end
if not ok then script:SetAttribute("Error",tostring(err)); warn(err) end
script:SetAttribute("Completed",true)
