-- Run in Studio on a Play client. Does not require a hero, a match or live camps.
local config = require(game.ReplicatedStorage.Shared.Config.JungleConfig)
local skin = require(game.Players.LocalPlayer.PlayerScripts.Client.Controllers.ForestCreatures)
local kinds = {"Leech","Centipede","Toad","Tiger","Spider","Viper","CaveSerpent","Gorilla"}
local count = 0
for i,camp in config.Camps do
	local slot = if i>12 then i-6 else (i-1)%6+1
	assert(camp.Kind==kinds[slot],camp.Id)
	assert(camp.First==(if i==13 then 300 elseif i==14 then 720 else 0))
	if i<=12 then count+=config.Profiles[camp.Kind].count end
end
assert(count==32 and #config.Camps==14)
local stage = Instance.new("Folder")
stage.Name = "FaunaPreview"
stage.Parent = workspace
local rigs = {}
local function verify(rig)
	local art = rig.model.Wildlife
	rig.animate(9,.06)
	local detailed = art:GetAttribute("Detailed")
	local parts = art:GetChildren()
	local kind = rig.model.Name
	local source = game.Players.LocalPlayer.PlayerScripts.Client.Controllers.WildlifeMedia[kind]
	local lash = kind=="Toad" or kind=="Spider"
	if detailed then
		assert(#parts==#source.Surfaces:GetChildren()+(if lash then 1 else 0),kind)
	else
		assert(#parts>=10 and #parts<=55,kind)
	end
	assert(art:FindFirstChild("head0") and (art:FindFirstChild("lash0")~=nil)==lash,kind)
	local poses = {}
	for _,time in {9,9.88,10.14,11} do
		rig.model:SetAttribute("CampWindupUntil",if time==9.88 then 10 else nil)
		rig.animate(time,.06)
		local changed = false
		for _,part in parts do
			assert(part.Anchored and part.Massless and not part.CanCollide and not part.CanQuery and not part.CanTouch)
			assert((part.Position-rig.root.Position).Magnitude<15,kind)
			if part.Name=="lash0" then
				assert((part.Transparency==0)==(time==10.14),kind)
			else
				assert(part:IsA("MeshPart")==detailed,kind)
			end
			if poses[part] and part.CFrame~=poses[part] then changed=true end
			poses[part] = part.CFrame
		end
		assert(time==9 or changed,kind)
	end
	return detailed
end
local ok,err = xpcall(function()
	for i,kind in kinds do
		local p = config.Profiles[kind]
		for slot=1,math.min(2,p.count) do
			local model = Instance.new("Model")
			model.Name = kind
			model:SetAttribute("PackSlot",slot)
			model:SetAttribute("StrikeDistance",p.reach or 5.5)
			model:SetAttribute("StrikeAt",10)
			model.Parent = stage
			local root = Instance.new("Part")
			root.Anchored = true
			root.Transparency = 1
			root.CanCollide = false
			root.CFrame = CFrame.new(((i-1)%4-1.5)*12,303,if i>4 then -9 else 8)*CFrame.Angles(0,math.rad(148),0)
			root.Parent = model
			local animate = skin(model,root,kind)
			local rig = {model=model, root=root, animate=animate}
			table.insert(rigs,rig)
			verify(rig)
		end
	end
	assert(#rigs==12)
	-- Test the first visible tick after the bake and the subsequent warm
	-- cache. For a deliberate API-denied run set the attribute before Play.
	local expectDetails = workspace:GetAttribute("TestPrimitiveWildlife")~=true
	local deadline = os.clock()+30
	repeat
		task.wait(.1)
		local ready = 0
		for _,rig in rigs do
			rig.animate(11,.06)
			if rig.model.Wildlife:GetAttribute("Detailed") then ready+=1 end
		end
	until not expectDetails or ready==#rigs or os.clock()>=deadline
	for _,rig in rigs do
		assert(verify(rig)==expectDetails,rig.model.Name.." unexpected detail level")
		rig.model.Wildlife:Destroy()
		rig.animate = skin(rig.model,rig.root,rig.model.Name)
		assert(verify(rig)==expectDetails,rig.model.Name.." cache mismatch")
	end
end,debug.traceback)
stage:Destroy()
assert(ok,err)
print("PASS Forest wildlife: 8 leaders, 4 juvenile forms, strikes, recovery, collision isolation and template reuse")
