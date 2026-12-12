-- Studio Edit, isolated from the active lanes. Exercise the real cast, scan and navigation.
assert(game:GetService("RunService"):IsStudio() and not game:GetService("RunService"):IsRunning())
local services=game.ServerScriptService.Server.Services
local summons=require(services.NagatoSummons)
local fixtures=Instance.new("Folder")
fixtures.Name="SpiritDragonTest"
fixtures.Parent=workspace
local oldFolder=workspace:FindFirstChild("HeroSummons")
local center=Vector3.new(4200,1200,4200)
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
	repeat task.wait() until predicate() or os.clock()-start>=deadline
	return predicate()
end
local spirit
local function test()
	part(fixtures,"Floor",Vector3.new(0,-1,0),Vector3.new(180,2,180))
	local source,root,h=actor("Caster",0,3)
	source:SetAttribute("HeroId","Nagato")
	source:SetAttribute("RoundId",41)
	source:SetAttribute("TeamId","Alliance")
	local victim,enemy,hp=actor("First",26,3)
	victim:SetAttribute("EntityKind","Minion")
	local visual=Instance.new("BindableEvent")
	visual.Parent=fixtures
	local living=true
	local c={source=source,root=root,id="RinneStatue",rank=1,player={UserId=101},
		fighter={character=source,root=root,humanoid=h,logic={mode="Idle"}},
		alive=function() return living and fixtures.Parent~=nil end,visual=visual,
		enemy=function(_,other) return other:GetAttribute("EntityKind")=="Minion" end,
		nearby=function(pos,radius,visit)
			for _,model in fixtures:GetChildren() do
				if model:IsA("Model") and (model.PrimaryPart.Position-pos).Magnitude<=radius then
					visit(model,model.Humanoid,model.PrimaryPart)
				end
			end
		end}
	local function cast()
		source:SetAttribute("NagatoGestureAt",workspace:GetServerTimeNow()-1.2)
		assert(summons.cast(c))
		local pet=assert(waitFor(function() return summons.get(source,c.id) end,2),"spawn timeout")
		spirit=assert(waitFor(function()
			for _,unit in pet.model.Parent:GetChildren() do
				if unit.Name=="SpiritDragon" and unit:GetAttribute("SummonOwner")==101 then return unit end
			end
		end,2),"no dragon")
		assert(spirit:GetAttribute("RoundId")==41 and spirit:GetAttribute("TeamId")=="Alliance")
		assert(spirit:GetAttribute("AutonomousSummon") and not spirit.PrimaryPart.CanQuery)
		return pet
	end
	local statue=cast()
	local statuePosition=statue.root.Position
	local start=spirit:GetAttribute("DragonStart")
	root.Position+=Vector3.zAxis*60
	assert(waitFor(function() return hp.Health<5000 end,2),"no aura")
	assert(hp.Health==4925,"first pulse must be 1.5%")
	assert((statue.root.Position-statuePosition).Magnitude<.1)
	assert(spirit:FindFirstChild("Draining").Value==victim)
	statue.model:Destroy()
	local wall=part(fixtures,"Obstacle",Vector3.new(33,7,0),Vector3.new(3,14,32))
	local replacement,_,second=actor("Next",49,3)
	replacement:SetAttribute("EntityKind","Minion")
	local extra,_,third=actor("Nearby",51,3)
	extra:SetAttribute("EntityKind","Minion")
	victim:Destroy()
	assert(waitFor(function() return spirit:GetAttribute("SummonTarget")=="Next" end,2),"no retarget")
	assert(waitFor(function()
		local p=spirit.PrimaryPart.Position-center
		return math.abs(p.X-33)<2 and p.Y>=16
	end,3),"failed to clear wall")
	assert(waitFor(function() return second.Health<5000 and third.Health<5000 end,2),"missing area damage")
	assert(spirit.Parent and spirit:FindFirstChild("Draining"))
	wall:Destroy()
	extra:Destroy()
	assert(waitFor(function() return not spirit.Parent end,16),"did not expire")
	local duration=workspace:GetServerTimeNow()-start
	assert(duration>=15 and duration<15.5,duration)
	local final=second.Health
	task.wait(.6)
	assert(second.Health==final,"damage after expiry")
	root.Position=center+Vector3.new(0,3,0)
	replacement.PrimaryPart.Position=center+Vector3.new(26,3,0)
	local nextPet=cast()
	living=false
	assert(waitFor(function() return not spirit.Parent and not nextPet.model.Parent end,1),"owner cleanup")
	return string.format("PASS %.2fs, pulse 75, wall, retarget, AoE, independent lifetime, repeat cast, cleanup",duration)
end
local ok,result=xpcall(test,debug.traceback)
if spirit then spirit:Destroy() end
local source=fixtures:FindFirstChild("Caster")
local pet=source and summons.get(source,"RinneStatue")
if pet then pet.model:Destroy() end
fixtures:Destroy()
local folder=workspace:FindFirstChild("HeroSummons")
if not oldFolder and folder and #folder:GetChildren()==0 then folder:Destroy() end
assert(ok,result)
return result
