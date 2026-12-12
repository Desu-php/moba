-- Run on the Studio Play client after the server fixture has replicated.
local folder=workspace:WaitForChild("HeroSummons",5)
local tracked={}
for _,m in folder:GetChildren() do
	if not m:GetAttribute("MotionFixture") then continue end
	local node=m:FindFirstChild("NagatoCreature") or m
	local joints={}
	for _,j in node:GetDescendants() do
		if j:IsA("Motor6D") or j:IsA("Bone") then joints[j]=j.Transform end
	end
	tracked[m]=joints
end
local failed={}
local count=0
local at=workspace:GetServerTimeNow()
for m in tracked do
	for _,name in {"NagatoStrikeAt","NagatoDragonCastAt","AodaStrikeAt","SummonSwingAt","KakashiBiteAt","DragonBiteAt"} do
		m:SetAttribute(name,at)
	end
	m:SetAttribute("NagatoMouthUntil",at+3.2)
end
local changed={}
for i=1,60 do
	game:GetService("RunService").PreRender:Wait()
	for m,joints in tracked do
		for j,rest in joints do
			local cf=j.Transform
			assert(cf.Position.Magnitude<100 and math.abs(cf.XVector:Cross(cf.YVector):Dot(cf.ZVector)-1)<.001,m.Name)
			if rest~=cf then changed[m]=true end
		end
	end
end
for m in tracked do
	if not changed[m] then table.insert(failed,m.Name) end
	count+=1
end
assert(count==24 and #failed==0,"Checked "..count..", motion missing on "..table.concat(failed,", "))
return count
