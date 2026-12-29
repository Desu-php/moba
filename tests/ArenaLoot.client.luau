--!nonstrict
-- Only the player who won the contested pickup sends gameplay requests.
local rs=game:GetService("ReplicatedStorage")
local player=game:GetService("Players").LocalPlayer
local function await(name,check)
 local deadline=os.clock()+60
 repeat
  if check() then return true end
  task.wait(.05)
 until os.clock()>=deadline
 error("timeout "..name)
end
local state=assert(rs:WaitForChild("SurvivalState",60))
await("claim",function() return state:GetAttribute("LootTester") end)
if state:GetAttribute("LootTester")~=player.UserId then return end
local gui=player.PlayerGui:WaitForChild("ArenaHUD",10)
local profile=player:WaitForChild("HeroState",10)
local folder=state:WaitForChild("ArenaLoot",10)
local ack=state:WaitForChild("LootChecked",10)
local round=state:GetAttribute("RoundId")
local slot=player.PlayerGui:WaitForChild("AbilityHUD",10).Abilities.Item1
await("single item",function() return profile:GetAttribute("Own_Mirror") and slot.Visible and slot:FindFirstChild("Icon") end)
assert(not slot.Parent.Item2.Visible,"multiple artifact slots")
local function find(id)
 for _,node in folder:GetChildren() do
  if node:IsA("Vector3Value") and node:GetAttribute("Item")==id then return node end
 end
end
rs.ThrowTool:FireServer("Mirror",Vector3.zero,round)
for _,pair in {{"JoninVest","Mirror"},{"Mirror","JoninVest"}} do
 await("compare "..pair[1],function()
  return gui.Compare.Visible and profile:GetAttribute("Own_"..pair[2]) and find(pair[1])
 end)
 if game:GetService("UserInputService").PreferredInput==Enum.PreferredInput.Touch and gui.AbsoluteSize.X>=gui.AbsoluteSize.Y then
  assert(gui.Compare.AbsolutePosition.X+gui.Compare.AbsoluteSize.X<gui.AbsoluteSize.X*.4,"hero obscured")
 end
 task.wait(.4)
 local node=assert(find(pair[1]))
 folder.Exchange:FireServer(node,pair[2],round)
 folder.Exchange:FireServer(node,pair[2],round)
 await("accepted "..pair[1],function() return profile:GetAttribute("Own_"..pair[1]) end)
end
print("[LootDuel] client single slot, two comparisons and duplicate exchange requests")
ack:FireServer("exchange")
if ack:GetAttribute("Finish") then
 await("finish",function() return state:GetAttribute("Phase")=="Finished" end)
 local podium=player.PlayerGui.MatchResults.Shade.Results.Podium
 await("awards",function()
  if not podium.Visible or workspace:FindFirstChild("LocalArtifacts") then return false end
  local n=0
  for _,child in podium.Winners:GetChildren() do if child.Name=="Award" then n+=1 end end
  return n==8
 end)
 ack:FireServer("podium")
end
