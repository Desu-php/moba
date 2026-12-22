--!nocheck
-- Run in the Studio client command bar after MinionVisualClient passes.
-- Only the four original samples communicate with the server.
assert(game:GetService("RunService"):IsStudio() and game:GetService("RunService"):IsClient())
local config = require(game.ReplicatedStorage.Shared.Config.MinionConfig)
local wave = workspace.NPCs.SurvivalMinions
local seeds = wave:GetChildren()
assert(#seeds==4, "use the isolated minion fixture")
local views = workspace.LocalNpcViews
local camera = workspace.CurrentCamera
local old,focus = camera.CFrame,camera.Focus
local run = game:GetService("RunService")
local function waitFor(count)
	local deadline = os.clock()+6
	repeat run.PreRender:Wait() until #views:GetChildren()==count or os.clock()>deadline
	assert(#views:GetChildren()==count,"expected "..count.." visible, found "..#views:GetChildren())
end
local result = {}
for cycle=1,2 do
	local temporary = {}
	camera.Focus = CFrame.new(0,3,0)
	camera.CFrame = CFrame.lookAt(Vector3.new(0,79,20),Vector3.new(0,3,0))
	for i=1,config.MaxActiveNPCs-#seeds do
		local unit = seeds[(i-1)%#seeds+1]:Clone()
		unit.PrimaryPart.Anchored = true
		unit:SetAttribute("NpcToken",nil)
		unit:SetAttribute("MinionAttackAt",nil)
		unit:PivotTo(CFrame.new((i%13-6)*5,3,(math.floor((i-1)/13)-3.5)*5))
		unit.Parent = wave
		table.insert(temporary,unit)
	end
	waitFor(config.MaxActiveNPCs)
	local frames = {}
	local start = workspace:GetServerTimeNow()
	for _,unit in temporary do
		local ranged = unit:GetAttribute("MinionType")=="Ranged"
		unit:SetAttribute("MinionAttackAt",start+(if ranged then config.Windup.Ranged else config.Windup.Melee))
	end
	repeat table.insert(frames,run.PreRender:Wait()*1000) until workspace:GetServerTimeNow()-start>1.2
	table.sort(frames)
	local parts,joints = 0,0
	for _,item in views:GetDescendants() do
		if item:IsA("BasePart") then parts+=1
		elseif item:IsA("AnimationConstraint") or item:IsA("Motor6D") then joints+=1 end
	end
	for _,unit in temporary do unit:Destroy() end
	camera.CFrame,camera.Focus = old,focus
	waitFor(#seeds)
	local row = {parts=parts,joints=joints,p95=frames[math.ceil(#frames*.95)],frames=#frames}
	table.insert(result,row)
	assert(joints==15*config.MaxActiveNPCs,"missing R15 joints")
end
return result
