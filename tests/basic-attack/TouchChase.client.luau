-- In Studio Play, drive the real attack order and movement controller.
-- MoveStick substitutes the direction sampled from the left thumb.
assert(game:GetService("RunService"):IsStudio() and game:GetService("RunService"):IsClient())
assert(game:GetService("UserInputService").PreferredInput == Enum.PreferredInput.Touch)
local p=game.Players.LocalPlayer
local controllers=p.PlayerScripts:WaitForChild("Client"):WaitForChild("Controllers")
local melee=require(controllers:WaitForChild("MeleeController"))
local target=assert(workspace:WaitForChild("ChaseOpponent",120))
local actor=assert(p.Character)
local counter=actor:GetAttribute("CombatAttackSerial") or 0
local animation=require(controllers.AnimationController)
local plays=animation.GetLogicalPlayCount()
local shoulder=actor:FindFirstChild("RightShoulder",true)
local camera=require(controllers.CameraController)
local direction=camera.MoveDirection
local combat=require(controllers.CombatController)
local targeting=require(controllers.AbilityTargeting)
local root=actor.HumanoidRootPart
local hp=actor.Humanoid
local deadline=os.clock()+1.5
while os.clock()<deadline and (not camera.CanMove() or targeting.PickMelee(root.Position,22,"Main",nil,nil)~=target) do
	task.wait()
end
script:SetAttribute("Selected",targeting.PickMelee(root.Position,22,"Main",nil,nil)==target)
script:SetAttribute("Control",camera.CanMove())
if script:GetAttribute("MoveStick") then
	camera.MoveDirection=function() return Vector3.xAxis end
	task.wait()
end
melee.Cancel(true)
melee.Begin("Main",target:GetAttribute("TapOnly") ~= true)
local started=os.clock()
local jointFrames=0
local previous=nil
local planted,resumed,paused,still=0,0,0,0
local firstAt,releaseAt=nil,nil
while target.Parent and os.clock()-started<8 do
	game:GetService("RunService").RenderStepped:Wait()
	local now=os.clock()
	if not camera.CanMove() then paused+=1 end
	if shoulder and (shoulder:IsA("AnimationConstraint") or shoulder:IsA("Motor6D")) and actor:GetAttribute("CombatState")=="Attacking" then
		local pose=shoulder.Transform
		if previous and previous~=pose then jointFrames+=1 end
		previous=pose
	end
	if combat.WindingUp() then
		firstAt=firstAt or now
		if hp.MoveDirection.Magnitude<.01 then planted+=1 end
		if math.abs(root.AssemblyLinearVelocity.X)<.5 then still+=1 end
	elseif firstAt and not releaseAt and hp.MoveDirection.X>.9 then
		releaseAt=now
	elseif releaseAt and hp.MoveDirection.X>.9 then
		resumed+=1
	end
end
script:SetAttribute("SwingsPlayed",animation.GetLogicalPlayCount()-plays)
script:SetAttribute("ArmPoseChanges",jointFrames)
script:SetAttribute("PausedFrames",paused)
script:SetAttribute("PlantedFrames",planted)
script:SetAttribute("StillFrames",still)
script:SetAttribute("ResumedFrames",resumed)
if firstAt and releaseAt then script:SetAttribute("ResumeAfter",releaseAt-firstAt) end
camera.MoveDirection=direction
melee.Cancel(true)
script:SetAttribute("Count",(actor:GetAttribute("CombatAttackSerial") or 0)-counter)
if script:GetAttribute("StartClose") and script:GetAttribute("MoveStick") then
	assert(planted>0 and still>0 and resumed>0,"the stick must pause during windup and resume during recovery")
end
script:SetAttribute("Completed",true)
