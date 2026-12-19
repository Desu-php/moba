-- Requires Touch preferred input. Exercise real movement, aim, remotes and hit resolution.
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsClient())
assert(game:GetService("UserInputService").PreferredInput == Enum.PreferredInput.Touch)
local p=game.Players.LocalPlayer
local con=p.PlayerScripts.Client.Controllers
local aim=require(con.BasicAimController)
local combat=require(con.CombatController)
local m=p.Character
local enemy=assert(workspace:WaitForChild("ChaseOpponent",30))
local start=os.clock()
aim.SetHeld(true)
run:BindToRenderStep("ChaseQA", Enum.RenderPriority.Character.Value+2, function()
	m.Humanoid:Move(Vector3.xAxis,false)
end)
local count = 0
while enemy.Parent and os.clock()-start<8 do
	if combat.TryHeldAttack() then
		count+=1
		script:SetAttribute("Count",count)
	end
	task.wait(.05)
end
run:UnbindFromRenderStep("ChaseQA")
aim.SetHeld(false)
m.Humanoid:Move(Vector3.zero)
