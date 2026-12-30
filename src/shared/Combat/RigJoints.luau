--!strict
-- Both Roblox avatar joint generations use Transform. Never rewrite RigAttachments.
export type Joint = Motor6D | AnimationConstraint
export type Entry = { joint: Joint, key: string }
local Rig = {}
local names: { [string]: string } = {
	LowerTorso = "Root", UpperTorso = "Waist", Head = "Neck",
	LeftUpperArm = "LeftShoulder", LeftLowerArm = "LeftElbow", LeftHand = "LeftWrist",
	RightUpperArm = "RightShoulder", RightLowerArm = "RightElbow", RightHand = "RightWrist",
	LeftUpperLeg = "LeftHip", LeftLowerLeg = "LeftKnee", LeftFoot = "LeftAnkle",
	RightUpperLeg = "RightHip", RightLowerLeg = "RightKnee", RightFoot = "RightAnkle",
}
function Rig.Collect(model: Model): { Entry }
	local entries: { Entry } = {}; local seen: { [Instance]: boolean } = {}
	local descendants = model:GetDescendants()
	-- Prefer modern constraints if a migration rig happens to contain both types.
	for _, class in { "AnimationConstraint", "Motor6D" } do
		for _, item in descendants do
			if item.ClassName ~= class then continue end
			local joint: Joint; local child: Instance?
			if item:IsA("AnimationConstraint") then
				joint = item; child = if item.Attachment1 then item.Attachment1.Parent else nil
			elseif item:IsA("Motor6D") then joint = item; child = item.Part1
			else continue end
			if not child or not child:IsA("BasePart") or child.Parent ~= model or not names[child.Name] or seen[child] then continue end
			seen[child] = true; table.insert(entries, { joint = joint, key = names[child.Name] })
		end
	end
	return entries
end
-- Build a disconnected skeleton without copying the Character, gameplay tags or active effects.
function Rig.copyBody(source: Model, rig: Model)
 local parts: {[BasePart]: BasePart} = {}
 -- Copy individual R15 body parts, never a Character, its scripts or its active costume.
 for _,part in source:GetChildren() do
  if not part:IsA("BasePart") or (part.Name~="HumanoidRootPart" and part.Name~="Head"
   and not part.Name:match("Torso$") and not part.Name:match("Arm$") and not part.Name:match("Hand$")
   and not part.Name:match("Leg$") and not part.Name:match("Foot$")) then continue end
  local limb=part:Clone()
  if not limb then continue end
  for _,tag in limb:GetTags() do limb:RemoveTag(tag) end
  for _,item in limb:GetDescendants() do
   if not (item:IsA("Attachment") or item:IsA("AnimationConstraint") or item:IsA("Motor6D")
    or item:IsA("DataModelMesh") or item:IsA("SurfaceAppearance")) then item:Destroy() end
  end
  for attr in limb:GetAttributes() do limb:SetAttribute(attr,nil) end
  limb.LocalTransparencyModifier=0
  limb.Parent=rig
  parts[part]=limb
  if part.Name=="HumanoidRootPart" then rig.PrimaryPart=limb end
 end
 local function remap(a: Attachment?): Attachment?
  if not a then return nil end
  if a:IsDescendantOf(rig) then return a end
  local parent=parts[a.Parent :: BasePart]
  return if parent then parent:FindFirstChild(a.Name) :: Attachment? else nil
 end
 for _,j in rig:GetDescendants() do
  if j:IsA("Motor6D") then
   local a,b=j.Part0,j.Part1
   if not a or not b then j:Destroy();continue end
   local first,second=parts[a] or a,parts[b] or b
   if not first:IsDescendantOf(rig) or not second:IsDescendantOf(rig) then j:Destroy();continue end
   j.Part0,j.Part1=first,second
   j.Transform=CFrame.identity
  elseif j:IsA("AnimationConstraint") then
   j.Attachment0=remap(j.Attachment0)
   j.Attachment1=remap(j.Attachment1)
   if not j.Attachment0 or not j.Attachment1 then j:Destroy();continue end
   j.Transform=CFrame.identity
  end
 end
end
function Rig.cosmetic(rig: Model)
 for _,item in rig:GetDescendants() do
  if item:IsA("BasePart") then
   item.Anchored=item==rig.PrimaryPart
   item.Massless=true
   item.CanCollide=false
   item.CanQuery=false
   item.CanTouch=false
  end
 end
end
return Rig
