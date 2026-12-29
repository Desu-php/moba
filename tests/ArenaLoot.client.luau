--!strict
if not game:GetService("RunService"):IsStudio() then return end
local p=game.Players.LocalPlayer
local state=game.ReplicatedStorage:WaitForChild("SurvivalState")
local folder=state:WaitForChild("ArenaLoot")
local gui=p.PlayerGui:WaitForChild("ArenaHUD")
local slot=p.PlayerGui:WaitForChild("AbilityHUD").Abilities.Item1
local profile=p:WaitForChild("HeroState")
repeat task.wait(.1) until profile:GetAttribute("Own_Mirror") and slot:FindFirstChild("Icon")
assert(slot.Visible and not slot.Parent.Item2.Visible)
game.ReplicatedStorage.ThrowTool:FireServer("Mirror",Vector3.zero,state:GetAttribute("RoundId"))
for _,pair in {{"JoninVest","Mirror"},{"Mirror","JoninVest"}} do
 repeat task.wait(.1) until gui.Compare.Visible and profile:GetAttribute("Own_"..pair[2])
 local rect=gui.Compare
 if game:GetService("UserInputService").PreferredInput==Enum.PreferredInput.Touch and gui.AbsoluteSize.X>=gui.AbsoluteSize.Y then
  assert(rect.AbsolutePosition.X+rect.AbsoluteSize.X<gui.AbsoluteSize.X*.4,"hero obscured")
 end
 task.wait(1.6)
 for _,node in folder:GetChildren() do
  if node:GetAttribute("Item")==pair[1] then
   folder.Exchange:FireServer(node,pair[2],state:GetAttribute("RoundId"))
   break
  end
 end
end
repeat task.wait(.1) until state:GetAttribute("Phase")=="Finished"
task.wait(1)
local results=p.PlayerGui.MatchResults.Shade.Results
assert(results.Podium.Visible and not workspace:FindFirstChild("LocalArtifacts"))
local n=0
for _,child in results.Podium.Winners:GetChildren() do if child.Name=="Award" then n+=1 end end
assert(n==8)
warn("LootClient PASS")
