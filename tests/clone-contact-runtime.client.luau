-- Optional companion. Start in PlayerScripts before clone-contact-runtime.server.
local run=game:GetService("RunService")
assert(run:IsStudio() and run:IsClient())
local player=game:GetService("Players").LocalPlayer
local views=require(player.PlayerScripts.Client.Controllers.NpcViews)
local untilAt=os.clock()+20
local recovery,moving,drift=0,0,0
local seen: Model?=nil
local first: number?=nil
local foot: Vector3?=nil
repeat
	run.RenderStepped:Wait()
	local group=workspace:FindFirstChild("HeroSummons")
	local unit=if group then group:FindFirstChild("ShadowClone") else nil
	if not unit or not unit:IsA("Model") or unit:GetAttribute("CloneForm")~="Normal" then continue end
	seen=seen or unit
	if unit~=seen then break end
	local rig=views.get(unit)
	if rig==unit or not rig.PrimaryPart then continue end
	local at=unit:GetAttribute("SummonSwingAt")
	if typeof(at)~="number" then continue end
	first=first or at
	if first~=at then break end
	local age=workspace:GetServerTimeNow()-at
	local duration=(unit:GetAttribute("SummonSwingDuration") or 0) :: number
	if age>=((unit:GetAttribute("SummonSwingWindup") or 0) :: number) and age<duration-.02 then
		local p=rig.PrimaryPart.Position
		foot=foot or p
		drift=math.max(drift,((p-foot)*Vector3.new(1,0,1)).Magnitude)
		assert(unit:GetAttribute("SummonMoving")~=true,"running animation during recovery")
		recovery+=1
	elseif age>duration and unit:GetAttribute("SummonMoving")==true then
		moving+=1
	end
until moving>=3 or os.clock()>untilAt
script:SetAttribute("PlantedFrames",recovery)
script:SetAttribute("MovingAfter",moving)
script:SetAttribute("Drift",drift)
assert(recovery>1 and drift<.15 and moving>1,"missing planted swing or pursuit after recovery")
script:SetAttribute("Completed",true)
