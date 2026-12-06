--!strict
local Fighters=require(script.Parent.FighterStateService)
local Barrier={}

function Barrier.open(fighter:Fighters.Fighter,finish:number):()->()
	local owner=fighter.character
	local model=Instance.new("Model")
	model.Name="GunbaiBarrier"
	local root=Instance.new("Part")
	root.Name="HumanoidRootPart"
	root.Shape=Enum.PartType.Ball
	root.Size=Vector3.one*6
	root.CFrame=fighter.root.CFrame
	root.Anchored=true
	root.CanCollide=false
	root.CanTouch=false
	root.CastShadow=false
	root.Material=Enum.Material.ForceField
	root.Color=Color3.fromRGB(210,218,226)
	root.Transparency=.55
	root.Parent=model
	model.PrimaryPart=root
	local hp=Instance.new("Humanoid")
	hp.RequiresNeck=false
	hp.BreakJointsOnDeath=false
	hp.MaxHealth=500
	hp.Health=500
	hp.Parent=model
	model:SetAttribute("EntityKind","Summon")
	model:SetAttribute("MadaraGunbaiBarrier",true)
	model:SetAttribute("SummonArmor",150)
	for _,key in {"TeamId","RoundId","ObitoRealm"} do model:SetAttribute(key,owner:GetAttribute(key)) end
	model.Parent=workspace
	owner:SetAttribute("MadaraGuardActive",true)
	owner:SetAttribute("GunbaiGuardUntil",finish)
	Fighters.LockCast(fighter,finish)
	local closed=false
	local function close()
		if closed then return end
		closed=true
		owner:SetAttribute("MadaraGuardActive",nil)
		if owner:GetAttribute("GunbaiGuardUntil")==finish then owner:SetAttribute("GunbaiGuardUntil",nil) end
		if fighter.castLockUntil==finish then Fighters.LockCast(fighter,0) end
		model:Destroy()
	end
	hp.Died:Once(close)
	task.delay(math.max(0,finish-workspace:GetServerTimeNow()),close)
	return close
end
return Barrier
