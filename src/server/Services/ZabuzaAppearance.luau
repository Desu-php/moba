--!strict
-- U006 costume on the standard R15 rig, including a separate blade mount.
local Appearance={}
local version="Zabuza-R15-v1"
local skin=Color3.fromHex("C39D86")
local ink=Color3.fromHex("161A25")
local navy=Color3.fromHex("303748")
local wrap=Color3.fromHex("E2DFDD")
local steel=Color3.fromHex("9BAAB9")
local light=Color3.fromHex("D5E3E8")
local camo=Color3.fromHex("9AA9B3")
function Appearance.Apply(model:Model)
	local head=model:FindFirstChild("Head")
	local torso=model:FindFirstChild("UpperTorso")
	if not head or not head:IsA("BasePart") or not torso or not torso:IsA("BasePart") then return end
	local old=model:FindFirstChild("HeroAppearance")
	if old and old:GetAttribute("AppearanceVersion")==version then return end
	local folder=Instance.new("Folder")
	folder.Name="HeroAppearance"
	local function mount(p:BasePart,body:BasePart,offset:CFrame):Weld
		p.Anchored=false;p.CanCollide=false;p.CanTouch=false;p.CanQuery=false;p.Massless=true
		p:SetAttribute("HeroCosmetic",true);p:SetAttribute("CosmeticBody",body.Name);p:SetAttribute("CosmeticOffset",offset)
		p.CFrame=body.CFrame*offset
		local weld=Instance.new("Weld");weld.Name="FormVisualWeld";weld.Part0=body;weld.Part1=p;weld.C0=offset;weld.Parent=p
		p.Parent=folder
		return weld
	end
	local function piece(body:BasePart,name:string,size:Vector3,color:Color3,offset:CFrame,shape:Enum.PartType?):Part
		local p=Instance.new("Part");p.Name=name;p.Size=size;p.Color=color;p.Material=Enum.Material.SmoothPlastic
		p.CastShadow=false;p.Shape=shape or Enum.PartType.Block;mount(p,body,offset);return p
	end
	for _,item in model:GetChildren() do
		if item:IsA("Accessory") or item:IsA("Clothing") or item:IsA("ShirtGraphic") then item:Destroy()
		elseif item:IsA("BasePart") then
			item.Transparency=if item==head or item.Name=="HumanoidRootPart" then 1 else 0
			item.Color=if item.Name:find("LowerArm") or item.Name:find("LowerLeg") then camo elseif item.Name:find("Arm") or item.Name:find("Hand") then skin elseif item.Name:find("UpperLeg") then navy else ink
		end
	end
	for _,item in head:GetChildren() do if item:IsA("Decal") then item:Destroy() end end
	local function classicHead(name:string,color:Color3,size:Vector3,offset:CFrame,scale:Vector3)
		local p=piece(head,name,size,color,offset)
		local mesh=Instance.new("SpecialMesh");mesh.MeshType=Enum.MeshType.Head;mesh.Scale=scale;mesh.Parent=p
	end
	classicHead("Face",skin,Vector3.new(2,1,1),CFrame.identity,Vector3.one*1.25)

 local cf,v,rot=CFrame.new,Vector3.new,CFrame.Angles

 local ball=Enum.PartType.Ball
 -- Slanted forehead plate, four waves, narrow eyes and layered cloth mask.
 local slant=rot(0,0,.22)
 piece(head,"Hair",v(1.53,.71,1.47),ink,cf(0,.51,.08),ball)
 piece(head,"Nape",v(1.4,.99,.71),ink,cf(0,.25,.42),ball)
 for i=-3,3 do
  local spike=piece(head,"Tuft",v(.31,.4+.06*(i%3),.64),ink,cf(.188*i,.746-.018*i*i,.02)*rot(.22,.11*i,-.12*i))
  local mesh=Instance.new("SpecialMesh");mesh.MeshType=Enum.MeshType.Wedge;mesh.Parent=spike
 end
 piece(head,"Band",v(1.44,.34,1.38),navy,cf(0,.39,0)*slant)
 local plate=cf(.22,.44,-.703)*slant
 piece(head,"Protector",v(.83,.298,.057),steel,plate)
 for i=-1,2 do
  piece(head,"Mist",v(.037,.147,.027),ink,plate*cf((i-.5)*.1,0,-.04)*rot(0,0,-.44),ball)
 end
 for i=0,3 do
  piece(head,"Bandage",v(1.39,.225,1.36),if i%2==1 then wrap else light,cf(0,-.165-i*.137,0)*rot(0,0,if i%2==1 then .056 else -.056))
 end
 for _,s in {-1,1} do
  local x=.267*s
  piece(head,"Stud",v(.055,.055,.026),ink,plate*cf(.32*s,0,-.036),ball)
  piece(head,"Lid",v(.38,.137,.036),ink,cf(x,.032,-.639)*rot(0,0,s*.22),ball)
  piece(head,"Sclera",v(.335,.094,.035),light,cf(x,.018,-.656)*rot(0,0,s*.22),ball)
  piece(head,"Iris",v(.09,.10,.033),ink,cf(x,.019,-.674),ball)
  piece(head,"Temple",v(.13,.47,.38),ink,cf(.652*s,.158,-.412)*rot(-.29,0,0),ball)
  piece(torso,"Collar",v(.88,.27,.16),wrap,cf(.398*s,.66,-.464)*rot(0,0,.2*s))
  local side=if s==1 then "Right" else "Left"
  for _,limb in {"LowerArm","LowerLeg"} do
   local body=model:FindFirstChild(side..limb)
   if not body or not body:IsA("BasePart") then continue end
   for j=0,2 do
    local y=body.Size.Y*(j-1)*.27
    piece(body,"Camo",v(.12,.105,.34),navy,cf(body.Size.X*.45*s,y,(j%2-.5)*.23)*rot(-.48,0,.14*s),ball)
    piece(body,"Camo",v(.3,.113,.08),navy,cf((j%2-.5)*.2,y,-body.Size.Z*.494)*rot(0,0,.44*s),ball)
   end
  end
 end
 local lower=model:FindFirstChild("LowerTorso")
 if lower and lower:IsA("BasePart") then
  piece(lower,"Sash",v(2.08,.33,1.08),navy,cf(0,.1,0))
  piece(lower,"Buckle",v(.41,.24,.08),steel,cf(0,.1,-.54))
 end
 piece(torso,"Harness",v(.24,2.16,.079),navy,cf(0,.08,-.519)*rot(0,0,-.76))
 local grip=piece(torso,"Kubikiribocho",v(.154,.157,1.86),ink,cf(1.04,.87,.76)*rot(0,0,.78)*rot(0,math.pi/2,0))
 grip:SetAttribute("Rest",(grip:FindFirstChild("FormVisualWeld") :: Weld).C0)
 local function blade(name:string,y:number,z:number,h:number,w:number,color:Color3)
  return piece(grip,name,v(.135,h,w),color,cf(0,y,-z))
 end
 blade("Guard",0,.74,1.29,.15,navy)
 blade("Pommel",0,-.89,.23,.13,steel)
 for j=1,4 do blade("Binding",0,j*.37-1,.179,.095,wrap) end
 -- Open choil and a through-hole near the tip. Keep the negative space visible from either side.
 blade("Heel",.2,1.21,.78,.80,steel)
 blade("Spine",0,2.75,1.18,2.28,steel)
 blade("Edge",-.568,2.75,.086,2.28,light)
 for _,s in {-1,1} do
  blade("Eye",s*.427,4.23,.326,.68,steel)
 end
 blade("Point",0,4.85,1.18,.56,steel)
 local function taper(y:number,z:number,h:number,w:number,angle:number)
  local p=Instance.new("WedgePart")
  p.Name="BladeBevel";p.Size=v(.135,h,w);p.Color=steel;p.Material=Enum.Material.SmoothPlastic
  p.CastShadow=false;mount(p,grip,cf(0,y,-z)*rot(angle,0,0))
 end
 taper(0,5.445,.63,1.18,-math.pi/2)
 for _,s in {-1,1} do
  for _,t in {-1,1} do
   -- Four chamfers leave an open octagonal eye through the blade.
   local angle=if s<0 then (if t<0 then 0 else math.pi/2) else (if t<0 then -math.pi/2 else math.pi)
   taper(s*.19,4.23+t*.266,.148,.148,angle)
  end
 end
 blade("Bevel",-.57,4.51,.082,1.22,light)
 local function pin(name:string,z:number)
  local a=Instance.new("Attachment");a.Name=name;a.Position=v(0,-.52,-z);a.Parent=grip;return a
 end
 local t=Instance.new("Trail")
 t.Name="Arc";t.Attachment0=pin("Heel",1.67);t.Attachment1=pin("Tip",5.4)
 t.Color=ColorSequence.new(light,Color3.fromRGB(99,197,235))
 t.Transparency=NumberSequence.new(.45,1);t.Lifetime=.12;t.Enabled=false;t.Parent=grip
 folder:SetAttribute("AppearanceForm","Zabuza");folder:SetAttribute("AppearanceVersion",version)
	folder:SetAttribute("AppearanceParts",#folder:GetChildren())
	folder:SetAttribute("AppearanceDescendants",#folder:GetDescendants())
	if old then old:Destroy() end
	folder.Parent=model
	model:SetAttribute("HeroVisualForm" ,"Zabuza");model:SetAttribute("HeroAppearanceVersion",version)
end
return Appearance
