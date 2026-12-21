-- Client in the same solo Studio test as check-roster-server.luau.
-- Set allowFallback for a separate API-off run.
local allowFallback = false
assert(game:GetService("RunService"):IsStudio())
local scene = workspace:WaitForChild("R15Review",10)
local shared = game.ReplicatedStorage.Shared
local rig = require(shared.Combat.RigJoints)
local tints = require(shared.Config.RosterTints)
local started = os.clock()
local checked, meshes, parts = 0,0,0
local stages = {
	Sasuke = {{"SasukeMode",1,"Face1"},{"SasukeMode",2,"Face2"},{"SasukeEyeRank",4,"Face4"},{"SasukeMode",3,"Face3"}},
	Neji = {{"NejiEye",true,"Face1"}},
	Obito = {{"ObitoEye",true,"Face1"},{"ObitoMangekyo",true,"Face2"},{"ObitoEyeRank",5,"Face3"}},
	Itachi = {{"ItachiEye",true,"Face1"},{"ItachiMS",true,"Face2"}},
	Guy = {{"GuyNunchakuBonus",true,"Nunchaku"}},
}
for key, palette in tints do
	local m = assert(scene:WaitForChild(key,5))
	local f = assert(m:WaitForChild("HeroAppearance",5))
	assert(#rig.Collect(m)==15,key)
	for name, hex in palette do
		assert(m[name].Transparency==0 and m[name].Color:ToHex():upper()==hex,key.." "..name)
	end
	repeat task.wait() until f:GetAttribute("RosterDetailed") or os.clock()-started>25 or allowFallback
	local detailed = f:GetAttribute("RosterDetailed")
	assert(detailed or (allowFallback and detailed==false),key.." failed to load")
	if detailed then meshes+=1 end
	local head = f:FindFirstChild("CostumeHead")
	local count = 0
	for _, part in f:GetChildren() do
		if not part:IsA("BasePart") or not part:GetAttribute("RosterPiece") then continue end
		assert(part.Massless and not part.Anchored and not part.CanCollide and not part.CanTouch and not part.CanQuery)
		assert(m:FindFirstChild(part:GetAttribute("CosmeticBody")) and typeof(part:GetAttribute("CosmeticOffset"))=="CFrame")
		assert(part:FindFirstChildOfClass("Weld") or part:FindFirstChildOfClass("WeldConstraint"))
		count+=1
	end
	assert(count>0 and count<76,key.." piece count "..count)
	assert(not detailed or head,key)
	for _, step in stages[key] or {} do
		m:SetAttribute(step[1],step[2])
		task.wait()
		assert(f:GetAttribute("RosterVariant")==step[3],key.." "..step[3])
		assert(not head or head.Parent==f,"variant replaced head assembly")
	end
	if key=="Zabuza" then
		local grip = f.Kubikiribocho
		assert(grip.FormVisualWeld.Part0==m.UpperTorso and grip.Arc.Attachment1.Parent==grip)
	end
	if key=="Guy" then m:SetAttribute("GuyNunchakuBonus",false) end
	checked+=1
	parts+=count
end
assert(checked==11)
return string.format("PASS %d costumes, %d detailed, %d mounted parts, 15 joints each",checked,meshes,parts)
