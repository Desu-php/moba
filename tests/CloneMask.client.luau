-- Run on the enemy client with CloneMask.server.luau.
if not game:GetService("RunService"):IsStudio() then return end
local me = game.Players.LocalPlayer
local ack = game.ReplicatedStorage:WaitForChild("SurvivalState"):WaitForChild("CloneMaskQA")
repeat task.wait(.1) until ack:GetAttribute("Viewer")
if ack:GetAttribute("Viewer")~=me.UserId then return end
local controllers = me.PlayerScripts.Client.Controllers
local target = require(controllers.AbilityTargeting)
local views = require(controllers.HeroViews)
local owner = game.Players:GetPlayerByUserId(ack:GetAttribute("Owner"))
local function plate(m)
	local root=m:FindFirstChild("HumanoidRootPart")
	return root and root:FindFirstChild("EnemyVitals")
end
repeat task.wait(.1) until owner.Character and plate(owner.Character) and target.MeleeEligible(owner.Character)
target.SetMeleeLock(owner.Character)
assert(target.MeleeLock()==owner.Character)
ack:FireServer(1)
local function ready()
	local copies = views.enemyCopies()
	local ref = plate(owner.Character)
	if #copies<2 or not ref or target.MeleeLock() then return false end
	local candidates = target.MeleeHeroes(me.Character.HumanoidRootPart.Position,90)
	local seen = 0
	for _,m in copies do
		local copy = plate(m)
		if not copy or copy.Size~=ref.Size or copy.UnitName.Text~=ref.UnitName.Text or copy.MP.Visible then return false end
		if table.find(candidates,m) then seen+=1 end
	end
	if seen<1 then return false end
	if ack:GetAttribute("Mode")~="Arena" then
		local map = me.PlayerGui:FindFirstChild("TacticalMap")
		if not map or not map.Enabled then return false end
		local count = 0
		for _,pin in map:GetDescendants() do
			if pin.Name=="Hero" and pin:IsA("Frame") and pin.Visible then count+=1 end
		end
		if count<#copies+2 then return false end
	end
	return true
end
repeat task.wait(.1) until ready()
-- Exercise the same client filters as the two eye techniques. Only the
-- isolated viewer changes these local preview flags, never the live place.
local preview = require(controllers.KamuiVisibility)
local byakugan = require(game.ReplicatedStorage.Shared.Abilities.NejiDefinitions)
local copy = assert(views.enemyCopies()[1])
me.Character:SetAttribute("NejiEye",true)
assert(byakugan.sees(me.Character,owner.Character) and byakugan.sees(me.Character,copy))
me.Character:SetAttribute("NejiEye",nil)
me.Character:SetAttribute("ObitoDimension",true)
me:SetAttribute("KamuiAiming",true)
assert(preview.selectable(owner.Character) and preview.selectable(copy))
me:SetAttribute("KamuiAiming",nil)
me.Character:SetAttribute("ObitoDimension",nil)
ack:FireServer(2)
