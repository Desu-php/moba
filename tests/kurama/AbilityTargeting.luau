--!nocheck
-- Generated as a server Script and LocalScript by scripts/kurama-reach-qa.mjs.
local Run = game:GetService("RunService")
assert(Run:IsStudio() and Run:IsRunning())
local Players = game:GetService("Players")
local p = Players.LocalPlayer or Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
local rs = game.ReplicatedStorage
local function waitFor(label, test)
	local deadline = os.clock()+45
	repeat
		if test() then return end
		task.wait(.05)
	until os.clock()>deadline
	error("Kurama QA timeout: "..label)
end
waitFor("Neji",function()
	return rs:FindFirstChild("SurvivalState") and rs.SurvivalState:GetAttribute("Phase")=="InProgress"
		and p:GetAttribute("HeroId")=="Neji" and p.Character and p.Character.PrimaryPart
end)
local c = p.Character
local avatar = require(rs.Shared.Config.KuramaAvatarConfig)
if Run:IsServer() and not workspace:FindFirstChild("HeroSummons") then
	local folder = Instance.new("Folder")
	folder.Name = "HeroSummons"
	folder.Parent = workspace
end
local summons = assert(workspace:WaitForChild("HeroSummons",30))
if Run:IsClient() then
	local modules = p.PlayerScripts.Client.Controllers
	local aim = require(modules.AbilityTargeting)
	local abilities = require(modules.AbilityController)
	local target = summons:WaitForChild("KuramaQA",30)
	waitFor("ready",function() return target:GetAttribute("ReadyQA") and target:FindFirstChild("HeroAppearance") end)
	task.wait(.6)
	local function screen(name)
		local position = target.HeroAppearance[name].Position
		local v, shown = workspace.CurrentCamera:WorldToScreenPoint(position)
		assert(shown,name.." off screen")
		return Vector2.new(v.X,v.Y)
	end
	for _,name in {"hea","LeftHand","RightHand","Torso","LeftLowerLeg","RightLowerLeg"} do
		local point = screen("Kurama_Model_"..name)
		local selected, reason = aim.Evaluate("Neji64",point)
		assert(selected==target,name.." "..tostring(reason))
		assert(aim.PickModel(point)==target,name.." pick")
	end
	-- Simulate the source of the two summon commands at the caster's feet.
	local source = Instance.new("Model")
	local origin = Instance.new("Part")
	origin.Name,origin.Anchored,origin.CanCollide,origin.CanQuery = "HumanoidRootPart",true,false,false
	origin.Transparency,origin.CFrame,origin.Parent = 1,c.PrimaryPart.CFrame,source
	source:SetAttribute("SummonOwner",p.UserId)
	source:SetAttribute("NativeGamakichi",true)
	source:SetAttribute("NativeAoda",true)
	source:SetAttribute("TeamId",p:GetAttribute("TeamId"))
	source.Parent = summons
	local ids = {"GamakichiOil","RasenshurikenThrow","RasenRangan","SageRasenganStrike","CloneCommand","KcmDash"}
	local catalogs = rs.Shared.Abilities
	for _,name in {"Neji","Zabuza","Nagato","Obito","Guy","Kakashi","Madara","Sasuke","Itachi","NarutoExtra"} do
		local spells = if name=="NarutoExtra" then require(catalogs.NarutoExtraCatalog) else require(catalogs[name.."Definitions"]).Spells
		for id,spell in spells do
			-- ObitoTravel uses a separate camera and requires entering Kamui.
			if id~="ObitoTravel" and table.find({"Enemy","Unit","Either","Any"},spell.target) then table.insert(ids,id) end
		end
	end
	for _,id in ids do
		local selected,reason = aim.Evaluate(id,screen("Kurama_Model_hea"))
		assert(selected==target,id.." pointer "..tostring(reason))
		local point = assert(aim.TouchPoint(id),id.." touch")
		assert(aim.Evaluate(id,point)==target,id.." release")
	end
	source:Destroy()
	assert(aim.TouchGrab(nil)==target,"touch")
	print("KURAMA QA PASS head, forepaws, hind legs, torso, touch and pointer",#ids)
	assert(abilities.CheckCast("Neji64"),abilities.Rejection() or "touch")
	abilities.ReleaseTouch("Neji64",nil,nil,nil)
	waitFor("click",function() return target:GetAttribute("ClickQA") end)
	task.wait(.4)
	assert(abilities.TryCast("Neji64") and abilities.ConfirmTarget(screen("Kurama_Model_LeftHand")),abilities.Rejection() or "click")
	return
end
local S = game.ServerScriptService.Server.Services
local fighters = require(S.FighterStateService)
local dev = require(S.DeveloperCommandService)
local neji = require(S.NejiAbilityService)
local appearances = require(S.HeroAppearanceService)
task.wait(1)
for _,cmd in {"level 30","refresh","nocd on"} do assert(dev.Execute(p,cmd)) end
local pos = Vector3.new(-5,130,0)
local floor = Instance.new("Part")
floor.Name="KuramaFloor"
floor.Size=Vector3.new(100,2,100)
floor.Anchored=true
floor.Position=pos-Vector3.new(0,4,0)
floor.Parent=workspace
c:PivotTo(CFrame.lookAt(pos,pos+Vector3.xAxis))
c.PrimaryPart.AssemblyLinearVelocity=Vector3.zero
local d=Instance.new("Model")
d.Name="KuramaQA"
d:SetAttribute("TeamId",if p:GetAttribute("TeamId")=="Red" then "Blue" else "Red")
d:SetAttribute("RoundId",c:GetAttribute("RoundId"))
d:SetAttribute("LifeId",1)
d:SetAttribute("EntityKind","Hero")
d:SetAttribute("HeroId","OrangeNinja")
d:SetAttribute("KuramaActive",true)
local root = Instance.new("Part")
root.Name="HumanoidRootPart"
root.Anchored=true
root.CanCollide=false
root.Size=Vector3.new(2,2,1)
root.Transparency=1
root.Position=pos+Vector3.xAxis*12.6
root.Parent=d
d.PrimaryPart=root
local h=Instance.new("Humanoid")
h.RequiresNeck=false
h.MaxHealth=100000
h.Health=h.MaxHealth
h.Parent=d
for _,name in {"Head","UpperTorso","KuramaCombatBody"} do
	local part=root:Clone()
	part.Name=name
	if name=="KuramaCombatBody" then
		part.Size=Vector3.new(avatar.BodySize.X,avatar.BodySize.Y,avatar.BodySize.Z)
		part.Position+=Vector3.yAxis*avatar.BodyOffset.Y
		part.CanCollide=true
	end
	part.Parent=d
end
appearances.Dress(d)
d.Parent=summons
fighters.GetOrCreate(d)
local pool=require(S.NarutoAbilityService).Get(p).pool
local mana=pool.mana
local function reject(reason)
	local ok,why=neji.TryCast(p,"Neji64",workspace:GetServerTimeNow(),d)
	assert(not ok and why==reason and pool.mana==mana,tostring(why).." expected "..reason)
end
d:SetAttribute("CombatBodyRadius",avatar.BodyRadius)
reject("Range")
d:PivotTo(CFrame.new(pos+Vector3.xAxis*10.5))
d:SetAttribute("CombatBodyRadius",nil)
reject("Range")
d:SetAttribute("CombatBodyRadius",avatar.BodyRadius)
local wall=floor:Clone()
wall.Size=Vector3.new(.5,14,20)
wall.Position=pos+Vector3.xAxis*3
wall.Parent=workspace
reject("Blocked")
wall:Destroy()
local pulses=0
h.HealthChanged:Connect(function() pulses+=1 end)
d:SetAttribute("ReadyQA",true)
for _,stage in {"Touch","Click"} do
	waitFor(stage,function() return d:GetAttribute("SoulHeld") end)
	waitFor("combo",function() return not c:GetAttribute("NejiCast") end)
	assert(pulses==16 and not d:GetAttribute("SoulHeld"),stage.." pulses "..pulses)
	pulses=0
	print("KURAMA QA PASS "..stage.." 16 hits and release")
	if stage=="Touch" then d:SetAttribute("ClickQA",true) end
end
workspace:SetAttribute("KuramaReachPass",true)
print("KURAMA QA ALL PASS")
