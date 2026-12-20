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
local moving,swinging,paused=0,0,0
while target.Parent and os.clock()-started<8 do
	game:GetService("RunService").RenderStepped:Wait()
	if not camera.CanMove() then paused+=1 end
	if shoulder and (shoulder:IsA("AnimationConstraint") or shoulder:IsA("Motor6D")) and actor:GetAttribute("CombatState")=="Attacking" then
		local pose=shoulder.Transform
		if previous and previous~=pose then jointFrames+=1 end
		previous=pose
	end
	-- The fighter keeps moving through its own swing: nothing plants it.
	if actor:GetAttribute("CombatState")=="Attacking" then
		swinging+=1
		if hp.MoveDirection.Magnitude>.9 then moving+=1 end
	end
end
script:SetAttribute("SwingsPlayed",animation.GetLogicalPlayCount()-plays)
script:SetAttribute("ArmPoseChanges",jointFrames)
script:SetAttribute("PausedFrames",paused)
script:SetAttribute("SwingFrames",swinging)
script:SetAttribute("MovingSwingFrames",moving)
camera.MoveDirection=direction
melee.Cancel(true)
script:SetAttribute("Count",(actor:GetAttribute("CombatAttackSerial") or 0)-counter)
if script:GetAttribute("StartClose") and script:GetAttribute("MoveStick") then
	assert(swinging>0 and moving>0,"the stick must keep moving the fighter during its swing")
end
script:SetAttribute("Completed",true)
