--!strict
local Run=game:GetService("RunService")
local Shared=game.ReplicatedStorage.Shared
local Pose=require(Shared.AodaPose)
local Reaction=require(Shared.Combat.HitReaction)
local M={};local started=false
local cached:{[Model]:{skin:MeshPart,bones:{Bone}}}=setmetatable({},{__mode="k"}) :: any
function M.Start()
 if started then return end;started=true
 Run.RenderStepped:Connect(function(dt)
  local folder=workspace:FindFirstChild("HeroSummons");if not folder then return end
  local now=workspace:GetServerTimeNow()
  for _,model in folder:GetChildren() do
   if not model:IsA("Model") or model:GetAttribute("NativeAoda")~=true then continue end
   local root=model:FindFirstChild("HumanoidRootPart")
   if not root or not root:IsA("BasePart") then continue end
   local rec=cached[model]
   if not rec then
    local skin=model:FindFirstChild("AodaSkin")
    if not skin or not skin:IsA("MeshPart") then continue end
    local bones:{Bone}={}
    for _,b in skin:GetDescendants() do if b:IsA("Bone") then table.insert(bones,b) end end
    rec={skin=skin,bones=bones};cached[model]=rec
   end
   local scale=(model:GetAttribute("AodaScale") or 1) :: number
   local first,second,blend,reach=Pose.sample(model,now,scale)
   local coil=((model:GetAttribute("AodaConstrictUntil") or 0) :: number)>now
   local biteAge=now-((model:GetAttribute("AodaStrikeAt") or -100) :: number)
   -- Follow the collision pose through contact without the normal locomotion delay.
   local alpha=if not coil and biteAge>=.09 and biteAge<.4 then 1 else 1-math.exp(-(if coil then 14 else 30)*dt)
   for _,bone in rec.bones do
    local one,two=first[bone.Name],second[bone.Name]
    if one and two then
     local goal=Pose.transform(bone.Name,one,two,blend,reach,scale)
     bone.Transform=bone.Transform:Lerp(goal,alpha)
    end
   end
   rec.skin.CFrame=root.CFrame*Reaction.Offset(model,"Root",now)*(rec.skin:GetAttribute("AodaOffset") :: CFrame)
  end
 end)
end
return M
