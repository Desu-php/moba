--!strict
if not game:GetService("RunService"):IsStudio() then return end
local state=game.ReplicatedStorage:WaitForChild("SurvivalState")
repeat task.wait(.1) until state:GetAttribute("ArenaQA")==true and state:GetAttribute("Phase")=="Finished"
task.wait(1)
local gui=game.Players.LocalPlayer.PlayerGui.MatchResults
assert(gui.Enabled and gui.Shade.Results.Visible and gui.Shade.Results.Replay.Visible and gui.Shade.Results.ChangeMode.Visible and gui.Shade.Results.Village.Visible and gui.Shade.Results.Podium.Winners:FindFirstChild("Rank3"))
state.ArenaReturn:FireServer("Replay",state:GetAttribute("RoundId"))
task.spawn(function()
 local ack=state:WaitForChild("BadgeQA",45)
 if not ack then return end
 local me=game.Players.LocalPlayer
 local I18n=require(me.PlayerScripts.Client.Localization)
 repeat task.wait(.1) until state:GetAttribute("ViewerQA")~=nil
 if me.UserId~=state:GetAttribute("ViewerQA") then return end
 local owner=assert(game.Players:GetPlayerByUserId(state:GetAttribute("OwnerQA")))
 local function verify(expected:string):boolean
  local hero=owner.Character
  local group=workspace:FindFirstChild("HeroSummons")
  if not hero or not group then return false end
  local body=hero:FindFirstChild("HumanoidRootPart")
  local ref=body and body:FindFirstChild("EnemyVitals")
  local function caption(plate)
   local tag=plate:FindFirstChild("ArenaBadge")
   return if tag and tag.Visible then tag.Text else ""
  end
  if not ref or caption(ref)~=expected then return false end
  local n=0
  for _,m in group:GetChildren() do
   if m:GetAttribute("SummonOwner")~=owner.UserId or not m:GetAttribute("NativeNarutoClone") then continue end
   local root=m:FindFirstChild("HumanoidRootPart")
   local plate=root and root:FindFirstChild("EnemyVitals")
   if not plate or caption(plate)~=expected or plate.Size~=ref.Size or plate.UnitName.Text~=ref.UnitName.Text
    or plate.MP.Visible~=ref.MP.Visible or plate.MP.Fill.Size~=ref.MP.Fill.Size then return false end
   n+=1
  end
  return n>=2
 end
 for step,expected in {"","◆ Легендарный шиноби ×10","◆ Бог шиноби ×15",""} do
  repeat task.wait(.1) until verify(I18n.text(expected)) or not ack.Parent
  if not ack.Parent then return end
  ack:FireServer(step)
 end
end)
repeat task.wait(.1) until state:GetAttribute("RoundId")==2 and state:GetAttribute("Phase")=="Finished"
task.wait(.5)
state.ArenaReturn:FireServer("Village",2)
