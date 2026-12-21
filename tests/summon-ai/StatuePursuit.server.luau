-- Studio Edit, isolated from the active lanes. Exercise the real cast, scan and navigation.
assert(game:GetService("RunService"):IsStudio() and not game:GetService("RunService"):IsRunning())
local services=game.ServerScriptService.Server.Services
local summons=require(services.NagatoSummons)
local Strike=require(services.NpcStrike)
local fixtures=Instance.new("Folder")
fixtures.Name="StatuePursuitTest"
fixtures.Parent=workspace
local oldFolder=workspace:FindFirstChild("HeroSummons")
local center=Vector3.new(3000,1200,3000)
local function part(parent,name,at,size)
	local p=Instance.new("Part")
	p.Name=name
	p.Anchored=true
	p.Size=size
	p.Position=center+at
	p.Parent=parent
	return p
end
local function actor(name,x,y)
	local m=Instance.new("Model")
	m.Name=name
	local root=part(m,"HumanoidRootPart",Vector3.new(x,y,0),Vector3.new(2,2,2))
	root.CanCollide=false
	m.PrimaryPart=root
	local h=Instance.new("Humanoid")
	h.RequiresNeck=false
	h.MaxHealth=5000
	h.Health=5000
	h.Parent=m
	m.Parent=fixtures
	return m,root,h
end
local function waitFor(predicate,deadline)
	local start=os.clock()
	repeat
		task.wait()
		-- In Edit there is no live MatchService to advance the shared clock.
		Strike.update(workspace:GetServerTimeNow())
		local result=predicate()
		if result then return result end
	until os.clock()-start>=deadline
	return nil
end
local function test()
	part(fixtures,"Floor",Vector3.new(0,-1,0),Vector3.new(180,2,180))
	local source,root,h=actor("Caster",0,3)
	local victim,enemy,hp=actor("Target",30,2)
	victim:SetAttribute("EntityKind","Minion")
	local visual=Instance.new("BindableEvent")
	visual.Parent=fixtures
	local c={source=source,root=root,id="RinneStatue",rank=1,player={UserId=1},
		fighter={character=source,root=root,humanoid=h,logic={mode="Idle"}},
		alive=function() return fixtures.Parent~=nil end,visual=visual,emit=function() end,
		nearby=function() end}
	local function cast(hero)
		source:SetAttribute("HeroId",hero)
		source:SetAttribute("NagatoGestureAt",workspace:GetServerTimeNow() - 1.2)
		assert(summons.cast(c))
		return assert(waitFor(function() return summons.get(source,c.id) end,2),"spawn timeout")
	end
	for _,hero in {"Nagato","Madara"} do
		local pet=cast(hero)
		local p=pet.root.Position
		task.wait(.55)
		assert(pet.model:GetAttribute("SummonTarget")==victim.Name,hero.." did not acquire a target")
		assert(pet.model:GetAttribute("NagatoVisualKind")=="RinneStatue" and (pet.root.Position-p).Magnitude<.05,hero)
		assert((pet.model:GetAttribute("NagatoDragonCastAt")~=nil)==(hero=="Nagato"),hero.." dragon")
		local far=enemy.CFrame
		enemy.CFrame=CFrame.new(p+Vector3.new(9,-5,0))
		local before=hp.Health
		assert(waitFor(function() return hp.Health<before end,2),hero.." stationary strike")
		assert((pet.root.Position-p).Magnitude<.05,hero.." moved during strike")
		enemy.CFrame=far
		pet.model:Destroy()
	end
	local pet=cast("Obito")
	assert(pet.model:GetAttribute("NagatoVisualKind")=="WalkingStatue")
	local origin=pet.root.Position
	local before=hp.Health
	local started=assert(waitFor(function() return pet.model:GetAttribute("NagatoStrikeAt") end,4),"no strike, distance "..(pet.root.Position-enemy.Position).Magnitude)
	local distance=(pet.root.Position-origin).Magnitude
	assert(distance>15,"did not approach")
	assert(Strike.busy(pet.model) and hp.Health==before,"no windup")
	local planted=pet.root.Position
	local start=enemy.CFrame
	local direction=((enemy.Position-planted)*Vector3.new(1,0,1)).Unit
	assert(pet.root.CFrame.LookVector:Dot(direction)>.98,"not facing target")
	assert(waitFor(function()
		local age=workspace:GetServerTimeNow()-started
		enemy.CFrame=start+direction*(math.min(age,.40)*14)
		assert((pet.root.Position-planted).Magnitude<.05,"moved during windup")
		return hp.Health<before
	end,1),"runner escaped a committed strike")
	assert((enemy.Position-planted).Magnitude>12.5,"runner did not leave original range")
	assert(Strike.busy(pet.model),"recovery skipped")
	local after=hp.Health
	assert(waitFor(function()
		if not Strike.busy(pet.model) then return true end
		assert((pet.root.Position-planted).Magnitude<.05,"moved during recovery")
		return false
	end,1.5),"did not finish strike")
	assert(hp.Health==after,"duplicate impact")
	assert(pet.model:GetAttribute("NagatoDragonCastAt")==nil,"Obito released a dragon")
	local first=pet.root.Position
	victim:Destroy()
	local nextTarget,second=actor("Replacement",first.X-center.X-25,3)
	nextTarget:SetAttribute("EntityKind","Minion")
	assert(waitFor(function() return (second.Position-pet.root.Position).Magnitude<=12.5 end,4),"no retarget")
	pet.model:Destroy()
	return string.format("approach %.2f studs, runner hit, recovery, dragon, retarget, stationary variants OK",distance)
end
local ok,result=xpcall(test,debug.traceback)
local source=fixtures:FindFirstChild("Caster")
local pet=source and summons.get(source,"RinneStatue")
if pet then pet.model:Destroy() end
fixtures:Destroy()
local folder=workspace:FindFirstChild("HeroSummons")
if not oldFolder and folder and #folder:GetChildren()==0 then folder:Destroy() end
assert(ok,result)
return result
