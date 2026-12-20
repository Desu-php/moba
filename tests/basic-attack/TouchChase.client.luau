-- In Studio Play, start the normal battle HUD first. No synthetic Move()
-- and no calls to the combat remote: the production order owns pursuit.
assert(game:GetService("RunService"):IsStudio() and game:GetService("RunService"):IsClient())
assert(game:GetService("UserInputService").PreferredInput == Enum.PreferredInput.Touch)
local p=game.Players.LocalPlayer
local controllers=p.PlayerScripts:WaitForChild("Client"):WaitForChild("Controllers")
local melee=require(controllers:WaitForChild("MeleeController"))
local target=assert(workspace:WaitForChild("ChaseOpponent",120))
local actor=assert(p.Character)
local counter=actor:GetAttribute("CombatAttackSerial") or 0
melee.Cancel(true)
melee.Begin("Main",target:GetAttribute("TapOnly") ~= true)
local started=os.clock()
while target.Parent and os.clock()-started<8 do task.wait(.05) end
melee.Cancel(true)
script:SetAttribute("Count",(actor:GetAttribute("CombatAttackSerial") or 0)-counter)
script:SetAttribute("Completed",true)
