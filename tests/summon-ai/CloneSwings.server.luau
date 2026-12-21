--!nocheck
-- Studio solo, InProgress. Exercise each shared Field.summon attack profile,
-- independent of the player's chosen loadout and without issuing AI orders.
local run=game:GetService("RunService")
assert(run:IsStudio() and run:IsServer() and #game.Players:GetPlayers()==1)
local s=game.ServerScriptService.Server.Services
local field=require(s.KakashiField)
local strike=require(s.NpcStrike)
local fighters=require(s.FighterStateService)
local damage=require(s.DamageService)
local owner=assert(game.Players:GetPlayers()[1].Character)
local center=Vector3.new(740,310,740)
local saved=owner:GetPivot()
local floor=Instance.new("Part")
floor.Anchored=true
floor.Size=Vector3.new(160,2,160)
floor.Position=center-Vector3.yAxis*4
floor.Parent=workspace
local target=Instance.new("Model")
target.Name="MovingEnemy"
target:SetAttribute("TeamId",if owner:GetAttribute("TeamId")=="Blue" then "Red" else "Blue")
target:SetAttribute("EntityKind","Minion")
target:SetAttribute("RoundId",owner:GetAttribute("RoundId"))
local body=Instance.new("Part")
body.Name="HumanoidRootPart"
body.Anchored=true
body.CanCollide=false
body.Parent=target
target.PrimaryPart=body
local hp=Instance.new("Humanoid")
hp.RequiresNeck=false
hp.MaxHealth=10000
hp.Health=hp.MaxHealth
hp.Parent=target
target.Parent=workspace
assert(fighters.GetOrCreate(target))
local clone,hits,impact
local function now() return workspace:GetServerTimeNow() end
local connection=damage.Applied.Event:Connect(function(source,victim,_,_,kind)
	if source==clone and victim==target and kind=="Attack" then
		hits+=1
		impact=now()
	end
end)
local flat=Vector3.new(1,0,1)
local function exercise(id,armored)
	hits,impact=0,nil
	body.CFrame=CFrame.new(center+Vector3.xAxis*15)
	local label=if armored then "Armored" else id
	script:SetAttribute("Stage",label)
	clone=assert(field.summon(owner,id,1,target,14,37,100,function() return floor.Parent~=nil end,center))
	if armored then clone:SetAttribute("MadaraForm",2) end
	local deadline=now()+7
	repeat run.Heartbeat:Wait() until strike.busy(clone) or now()>deadline
	assert(strike.busy(clone),label.." never started")
	local at=assert(clone:GetAttribute("SummonSwingAt"))
	local duration=assert(clone:GetAttribute("SummonSwingDuration"))
	local due=at+assert(clone:GetAttribute("SummonSwingWindup"))
	local feet,start=clone.PrimaryPart.Position,body.Position
	local heading=((start-feet)*flat).Unit
	assert(clone.PrimaryPart.CFrame.LookVector:Dot(heading)>.97 and hits==0,label.." facing or early contact")
	local drift=0
	while strike.busy(clone) do
		local t=now()
		assert(t<at+duration+1,label.." stuck")
		body.CFrame=CFrame.new(start+heading*hp.WalkSpeed*(t-at))
		drift=math.max(drift,((clone.PrimaryPart.Position-feet)*flat).Magnitude)
		run.Heartbeat:Wait()
	end
	assert(hits==1 and impact>=due-.005 and now()>=at+duration,label.." lost, early or duplicate contact")
	script:SetAttribute(label,drift)
	assert(drift<.15,label.." slid during swing")
	clone:Destroy()
end
local ok,err=xpcall(function()
	owner:PivotTo(CFrame.new(center))
	task.wait(.5)
	for _,kind in {"Clone","Crow","ZabuzaClone","WoodClone"} do exercise(kind,false) end
	exercise("WoodClone",true)
end,debug.traceback)
connection:Disconnect()
if clone and clone.Parent then clone:Destroy() end
fighters.Remove(target)
target:Destroy()
owner:PivotTo(saved)
floor:Destroy()
assert(ok,err)
script:SetAttribute("Completed",true)
