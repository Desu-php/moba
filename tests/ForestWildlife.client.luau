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
			local parts = model.Wildlife:GetChildren()
			assert(#parts>=10 and #parts<=55,kind)
			local poses = {}
			for _,time in {9,10.14,11} do
				animate(time,.06)
				local changed = false
				for _,part in parts do
					assert(part.Anchored and not part.CanCollide and not part.CanQuery and not part.CanTouch)
					assert((part.Position-root.Position).Magnitude<15,kind)
					if poses[part] and part.CFrame~=poses[part] then changed=true end
					poses[part] = part.CFrame
				end
				assert(time==9 or changed,kind)
			end
			if slot==2 then model:Destroy() end
		end
	end
end,debug.traceback)
stage:Destroy()
assert(ok,err)
print("PASS Forest wildlife: 8 leaders, 4 juvenile forms, strikes, recovery and collision isolation")
