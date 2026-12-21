--!nocheck
-- Live client observer: exercise movement, M1 and Enton during its 12-second window.
assert(game:GetService("RunService"):IsStudio())
local p=game.Players.LocalPlayer;local m=p.Character
local began=os.clock();local last;local motion=0;local attacks={};local contacts=0;local bow=false;local visible=false
local previousAt=workspace:GetServerTimeNow()
local connection
connection=game:GetService("RunService").RenderStepped:Connect(function()
 if p.Character~=m then connection:Disconnect();return end
 local root=m:FindFirstChild("HumanoidRootPart");local folder=m:FindFirstChild("SasukeAvatar")
 if root and folder and m:GetAttribute("SusanooForm")==2 then
  local grip=folder:FindFirstChild("SusanooRightGrip")
  if grip then
   local relative=root.CFrame:ToObjectSpace(grip.CFrame)
   if last then local step=(relative.Position-last.Position).Magnitude;if step>motion then motion=step;workspace:SetAttribute("OrdinaryMotionStepContext",string.format("dt %.3f phase %.3f cast %s form age %.2f",workspace:GetServerTimeNow()-previousAt,workspace:GetServerTimeNow()-(m:GetAttribute("CombatLastAttackAt") or 0),tostring(m:GetAttribute("SasukeCastPose")),workspace:GetServerTimeNow()-(m:GetAttribute("SusanooFormAt") or 0))) end end;last=relative;previousAt=workspace:GetServerTimeNow()
   local now=workspace:GetServerTimeNow();local at=m:GetAttribute("CombatLastAttackAt") or 0;local hit=m:GetAttribute("CombatAttackHitAt") or 0;local ends=m:GetAttribute("CombatAttackEndsAt") or 0
   if now>=at and now<ends then
    attacks[m:GetAttribute("CombatAttackSerial") or 0]=true
    if math.abs(now-hit)<.07 then contacts+=1 end
   end
   if m:GetAttribute("SasukeCastPose")=="Enton" and (m:GetAttribute("SasukeCastPoseUntil") or 0)>now then bow=true end
   for _,part in m:GetChildren() do if part:IsA("BasePart") and part.Name=="UpperTorso" and part.Transparency<1 and part.LocalTransparencyModifier<1 then visible=true end end
  end
 end
 if os.clock()-began>12 then
  connection:Disconnect();local count=0;for _ in attacks do count+=1 end
  workspace:SetAttribute("OrdinaryMotionAttacks",count);workspace:SetAttribute("OrdinaryMotionContacts",contacts)
  workspace:SetAttribute("OrdinaryMotionMaxStep",motion);workspace:SetAttribute("OrdinaryMotionBow",bow)
  workspace:SetAttribute("OrdinaryMotionBodyVisible",visible)
  workspace:SetAttribute("OrdinaryMotionStatus",if count>=2 and contacts>=2 and motion>.08 and motion<3 and bow and visible then "PASS" else "FAIL")
 end
end)
