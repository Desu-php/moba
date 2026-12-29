-- Run via run-unit-grid.ps1. Real UnitGrid, synthetic bodies and positions.
-- The timer excludes scene generation, physics, LOS and damage callbacks.
local Minions = require("../src/shared/Config/MinionConfig")
local Towers = require("../src/shared/Config/TowerConfig")
local Plan = require("../src/shared/Game/ValleyPlan")
local Jungle = require("../src/shared/Game/JungleRules")
local Clones = require("../src/shared/Abilities/NarutoDefinitions").Clones
local Arena = require("../src/shared/Game/ArenaRules")
local V = vector.create
local Vector3 = {new=V, zero=V(0,0,0)}
local function noop() end
local signal = {Connect=noop}
local workspace = {DescendantAdded=signal, DescendantRemoving=signal, GetDescendants=function() return {} end}
local debug = {profilebegin=noop, profileend=noop}
local game = {ReplicatedStorage={Shared={Config={MinionConfig=Minions}}}}
local function require(config) return config end
local function before()
-- GRID_BASELINE
end
local function after()
-- GRID_CURRENT
end

local function attribute(self, key) return self[key] end
local function body(kind, position, range)
	local m = {EntityKind=kind, NpcSkin=kind=="Summon", Parent=workspace, GetAttribute=attribute, HasTag=noop}
	m.root = {Position=position, Parent=m}
	m.hp = {Health=100, Parent=m}
	m.start, m.range = position, range
	return m
end

local function check(grid)
	local m = body("Summon", V(-24,0,-24))
	local function query(x,z,r)
		local seen
		grid.near(V(x,0,z), r, function(model,root,order)
			assert(model == m and root == m.root and not seen)
			seen = order
		end)
		return seen
	end
	grid.track(m,m.root,m.hp)
	local id = assert(query(-24,-24,0))
	assert(query(-4,-4,0)==id and not query(4,4,0))
	-- A re-registration in the same bucket must also replace the live handles.
	m.hp.Health = 0
	m.hp = {Health=1, Parent=m}
	m.root = {Position=V(-23,1,-23), Parent=m}
	grid.track(m,m.root,m.hp)
	assert(query(-24,-24,0)==id)
	m.root = {Position=V(23,0,23), Parent=m}
	grid.track(m,m.root,m.hp)
	assert(query(23,23,0)==id and not query(-24,-24,0))
	m.root.Position = V(1000,4,-1000)
	grid.touch(m)
	assert(not query(0,0,256) and query(0,0,257)==id)
	m.hp.Health = 0
	assert(not query(1000,-1000,0) and not query(0,0,257))
	grid.refresh(1)
	assert(not next(grid.cells))
	m.hp.Health = 100
	grid.setBoundary(function(_,root) root.Position=V(0,0,0) end)
	grid.refresh(1.1)
	grid.setBoundary(nil)
	assert(query(0,0,0)==id)
	m.Parent = nil
	assert(not query(0,0,0))
	grid.refresh(1.2)
	assert(not next(grid.cells) and not query(0,0,257))
	grid.remove(m)
end
check(after())

-- Verify full candidate sets independently of the timed checksums. Broad
-- phase is rectangular: a technique can use a box rather than a circle.
local function verify(grid, units)
	local size = Minions.SpatialCellSize
	for _,u in units do
		local seen = {}
		local p,r = u.root.Position,u.range+4
		grid.near(p,u.range,function(m,root,order)
			assert(units[order]==m and root==m.root and not seen[m])
			seen[m] = true
		end)
		for _,m in units do
			local q = m.root.Position
			local x,z = math.floor(q.X/size),math.floor(q.Z/size)
			local inside = x>=math.floor((p.X-r)/size) and x<=math.floor((p.X+r)/size)
				and z>=math.floor((p.Z-r)/size) and z<=math.floor((p.Z+r)/size)
			assert((seen[m]==true)==inside)
		end
	end
end

local function scene(arena, heroes, waves)
	local units = {}
	local function add(kind, p, r)
		table.insert(units, body(kind, p, r))
	end
	local center = if arena then 0 else Plan.Towers.Red[1]-14
	for i=1,heroes do
		add("Hero", V(center+i*2-heroes,4,(i%2*2-1)*8), if arena then 100 else Minions.HeroAggroRange)
	end
	if not arena then
		for _,p in Plan.Towers do add("Tower",V(p[1],p[2],p[3]), Towers.SingleLaneRange) end
		for side=-1,1,2 do
			for wave=1,waves do
				for j,kind in Minions.WaveComposition do
					add("Minion",V(center+side*wave*Minions.SpawnSpacing,4,(j-2.5)*Minions.SpawnSpacing),
						Minions.Types[kind].DetectionRange)
				end
			end
		end
		for i,p in Plan.Camps do
			if i==5 and not Jungle.valleyBoss(heroes/2,heroes/2) then continue end
			for j=1,if i==3 or i==4 then 3 else 1 do
				add("Minion", V(p[1]+(j-1)*3,4,p[2]), 33)
			end
		end
	end
	-- One maximal shadow-clone cast, then optional wood and water groups.
	local count = Clones.MassCount + (if heroes>=4 then 5 else 0) + (if heroes>=6 then 5 else 0)
	for i=1,count do
		add("Summon",V(center+(i%8-3.5)*4,4,(math.floor((i-1)/8)-2)*4),23)
	end
	return units
end

local function run(arena, heroes, waves)
	local units = scene(arena,heroes,waves)
	local grids = {after()}
	local baseline = before()
	if baseline then table.insert(grids,1,baseline) end
	local samples = {}
	for i,g in grids do
		samples[i] = {}
		for _,u in units do g.track(u,u.root,u.hp) end
		verify(g, units)
	end
	local visits, checksum = 0, 0
	local function visit(_, _, order)
		visits += 1
		checksum += order
	end
	local function tick(g, now, timings, measure)
		visits,checksum = 0,0
		local start = os.clock()
		g.refresh(now)
		for _,u in units do g.near(u.root.Position,u.range,visit) end
		local ms = (os.clock()-start)*1000
		if measure then table.insert(timings,ms) end
		return visits,checksum
	end
	local total, now = 0, 0
	for i=-119,1200 do
		local zone = Arena.zone(Arena.radius(heroes), (1200-i)/20)
		for j,u in units do
			local angle = j*2*math.pi/heroes + i*.01
			if arena and j<=heroes then
				u.root.Position = V(math.sin(angle),0,math.cos(angle))*(zone*.45)
			elseif u.EntityKind ~= "Tower" then
				u.root.Position = u.start + V(3*math.sin(angle),0,3*math.cos(angle))
			end
		end
		local first = (i%#grids)+1
		-- Alternate first runner so the baseline doesn't always warm cache.
		now += .05
		local n,sum = tick(grids[first],now,samples[first],i>0)
		if #grids==2 then
			local other = 3-first
			local m,s = tick(grids[other],now,samples[other],i>0)
			assert(n==m and sum==s,"candidate mismatch")
		end
		if i>0 then total += n end
	end
	for index,g in grids do
		verify(g,units)
		local ms = samples[index]
		table.sort(ms)
		local function at(p) return ms[math.ceil(#ms*p)] end
		print(string.format("%s %d waves=%d bodies=%d visits=%d %s p50/p95/p99 ms %.4f %.4f %.4f",
			if arena then "Arena" else "Valley",heroes,waves,#units,total,
			if index==#grids then "current" else "before", at(.5),at(.95),at(.99)))
		for _,u in units do g.remove(u) end
		assert(not next(g.cells) and g.count()==0)
		g.near(Vector3.zero,512,function() error("unreleased entry") end)
	end
end
for _,heroes in {2,6,10} do run(false,heroes,3) end
run(false,10,math.floor(Minions.MaxActiveNPCs/(2*#Minions.WaveComposition)))
for _,heroes in {2,4,6,8} do run(true,heroes,0) end

-- CLI-only GC probe. Keep the same grid alive while discarding all bodies.
local function churn(g, weak, t)
	local units = scene(false,10,3)
	for _,m in units do
		weak[m],weak[m.root],weak[m.hp] = true,true,true
		g.track(m,m.root,m.hp)
	end
	g.refresh(t)
	assert(select(2,g.count())==Clones.MassCount+10)
	for i,m in units do
		if i%2==0 then g.remove(m) else m.Parent=nil end
	end
	g.refresh(t+.1)
	assert(not next(g.cells) and g.count()==0)
end
local function checkCleanup(grid,label)
	local weak = setmetatable({},{__mode="k"})
	local start
	for i=0,3 do
		churn(grid,weak,i)
		collectgarbage("collect")
		assert(not next(weak), "retained unit, root or humanoid")
		local kb = gcinfo()
		start = start or kb
		print(label,"cycle",i,"live refs",0,"CLI heap KiB",kb,"delta",kb-start)
	end
end
local baseline = before()
if baseline then checkCleanup(baseline,"before") end
checkCleanup(after(),"current")
