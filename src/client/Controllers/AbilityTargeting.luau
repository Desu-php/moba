--!strict
local Itachi=require(game:GetService("ReplicatedStorage").Shared.Abilities.ItachiDefinitions)
local Neji=require(game:GetService("ReplicatedStorage").Shared.Abilities.NejiDefinitions)
local Zabuza=require(game:GetService("ReplicatedStorage").Shared.Abilities.ZabuzaDefinitions)
local Visibility=require(game:GetService("ReplicatedStorage").Shared.Combat.EnemyVisibility)
-- Preview only: server services still decide legality, resources and hits.
local Players = game:GetService("Players")
local Camera = require(script.Parent.CameraController)
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Units = require(Shared.Abilities.WorldUnits)
local Definitions = require(Shared.Abilities.NarutoDefinitions)
local Spells = require(Shared.Abilities.GamakichiSpells)
local Kcm = require(Shared.Abilities.NarutoKcmGameplay)
local Ranged = require(Shared.Abilities.NarutoRangedState)
local Guy=require(Shared.Abilities.GuyDefinitions)
local Madara=require(Shared.Abilities.MadaraDefinitions)
local Obito=require(Shared.Abilities.ObitoDefinitions)
local Kakashi=require(Shared.Abilities.KakashiDefinitions)
local Nagato=require(Shared.Abilities.NagatoDefinitions)
local Sasuke=require(Shared.Abilities.SasukeDefinitions)
local SasukePresentation=require(Shared.Abilities.SasukePresentation)
local Extras=require(Shared.Abilities.NarutoExtraCatalog)
local Targeting = {}
local folder: Folder? = nil
local ring: {Part} = {}
local line: Part? = nil
local marker: Part? = nil
local growthRing: {Part} = {}
local highlight: Highlight? = nil
local validColor, invalidColor = Color3.fromRGB(94,225,205), Color3.fromRGB(255,104,98)
-- NarutoRangedState starts both explosions at 636 WC; HY expands by 4 for 58 pulses.
local rangedRadius, hyMaximumRadius = 636, 636 + 4*58
local actors: {[Model]: boolean} = {}
local function actorAdded(item: Instance)
	if item:IsA("Humanoid") and item.Parent and item.Parent:IsA("Model") and item.Parent:GetAttribute("EntityKind")~="Cosmetic" then actors[item.Parent] = true end
end
for _, item in workspace:GetDescendants() do actorAdded(item) end
workspace.DescendantAdded:Connect(actorAdded)
workspace.DescendantRemoving:Connect(function(item)
	if item:IsA("Humanoid") and item.Parent and item.Parent:IsA("Model") then actors[item.Parent] = nil end
end)

function Targeting.EnemyNearby(origin: Vector3, radius: number): boolean
	local player = Players.LocalPlayer
	local team = player:GetAttribute("TeamId")
	for model in actors do
		if Visibility.hidden(Players.LocalPlayer.Character,model) or model == player.Character or (team ~= nil and team == model:GetAttribute("TeamId")) then continue end
		local root = model:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and (root.Position - origin).Magnitude <= radius + ((model:GetAttribute("MeleeBodyReach") or 0) :: number) then return true end
	end
	return false
end

function Targeting.IsTargeted(id: string): boolean
 if Itachi.Spells[id] then return Itachi.Spells[id].target~="Self" end
 if Neji.Spells[id] then return Neji.Spells[id].target~="Self" end
 if Zabuza.Spells[id] then return Zabuza.Spells[id].target~="Self" end
 if Guy.Spells[id] then return Guy.Spells[id].target~="Self" end
 if Madara.Spells[id] then return Madara.Spells[id].target~="Self" end
 if Obito.Spells[id] then return Obito.Spells[id].target~="Self" end
 if Kakashi.Spells[id] then return Kakashi.Spells[id].target~="Self" end
 if Nagato.Spells[id] then return Nagato.Spells[id].target~="Self" end
 if Extras[id] then return Extras[id].target~="Self" end
	return id=="KuramaBomb" or (Sasuke.Spells[id]~=nil and Sasuke.Spells[id].target~="Self") or id == "RasenshurikenThrow" or id=="RasenRangan" or id=="SageRasenganStrike" or id=="ChoOdama" or id == "CloneCommand" or id == "GamakichiOil" or id == "GamakichiChop" or id == "KcmDash" or id == "RikudoHY" or id == "RikudoHZ"
end
local function exclusions(forPointer: boolean?): {Instance}
	local player = Players.LocalPlayer
	local excluded: {Instance} = {}
	if forPointer then
		Camera.IgnoreOccluders(excluded)
		-- The camera can sit outside the arena while aiming back at a fountain.
		local map = workspace:FindFirstChild("Map")
		local ground = if map then map:FindFirstChild("Ground") else nil
		local guards = if ground then ground:FindFirstChild("BaseBoundaries") else nil
		if guards then table.insert(excluded, guards) end
	end
	if player.Character then table.insert(excluded, player.Character) end
	if folder then table.insert(excluded, folder) end
	for _,other in Players:GetPlayers() do
		local m=other.Character
		if m and (m:GetAttribute("ZabuzaHidden") or Visibility.hidden(player.Character,m)) and m:GetAttribute("TeamId")~=player:GetAttribute("TeamId") then table.insert(excluded,m) end
	end
	local summons = workspace:FindFirstChild("HeroSummons")
	if summons then for _, model in summons:GetChildren() do
		if model:IsA("Model") and (model:GetAttribute("TeamId") == player:GetAttribute("TeamId") or Visibility.hidden(player.Character,model)) then table.insert(excluded, model) end
	end end
	return excluded
end
function Targeting.Pick(point: Vector2?): RaycastResult?
	local ray = Camera.GetAimRay(point)
	if not ray then return nil end
	local params = RaycastParams.new(); params.FilterDescendantsInstances = exclusions(true)
	return workspace:Raycast(ray.Origin, ray.Direction*500, params)
end
local function modelAt(hit: RaycastResult?): Model?
	local item = if hit then hit.Instance :: Instance else nil
	while item and item ~= workspace do
		if item:IsA("Model") and item:FindFirstChildOfClass("Humanoid") then return item end
		item = item.Parent
	end
	return nil
end
function Targeting.PickModel(point: Vector2?): Model? return modelAt(Targeting.Pick(point)) end
local function terrainParams(): RaycastParams
	local ignored = exclusions()
	for actor in actors do table.insert(ignored, actor) end
	local params = RaycastParams.new(); params.FilterDescendantsInstances = ignored; params.RespectCanCollide = true
	return params
end
function Targeting.Geometry(id: string): (BasePart?, number, number)
	local player = Players.LocalPlayer
	local model = player.Character
	if id == "GamakichiOil" or id == "GamakichiChop" or id=="AodaBind" then
		model = nil
		local summons = workspace:FindFirstChild("HeroSummons")
		if summons then for _, child in summons:GetChildren() do
			if child:IsA("Model") and (if id=="AodaBind" then child:GetAttribute("NativeAoda") else child:GetAttribute("NativeGamakichi")) == true and child:GetAttribute("SummonOwner") == player.UserId then model = child; break end
		end end
	end
	local root = if model then model:FindFirstChild("HumanoidRootPart") else nil
	local range = if id=="KuramaBomb" then 2500 elseif id == "GamakichiOil" then Spells.Oil.Range elseif id == "GamakichiChop" then Spells.Chopping.Range
		elseif id=="RasenshurikenThrow" then 2000 elseif id=="SageRasenganStrike" then 400 elseif id=="RasenRangan" or id=="ChoOdama" then 600 elseif id == "KcmDash" then Kcm.Dash.RangeWarcraft elseif id == "RikudoHY" or id == "RikudoHZ" then Ranged.RangeWarcraft else Definitions.Clones.RangeWarcraft
	local radius = if id=="KuramaBomb" then 1000 elseif id == "GamakichiChop" then Spells.Chopping.Radius elseif id == "GamakichiOil" then Spells.Oil.Radius
		elseif id == "RikudoHY" or id == "RikudoHZ" then rangedRadius else 0
	if Sasuke.Spells[id] then range=Sasuke.Spells[id].range;radius=SasukePresentation.radius(id,Sasuke.Spells[id].radius) end
 if Itachi.Spells[id] then range=Itachi.Spells[id].range;radius=Itachi.Spells[id].radius end
 if Neji.Spells[id] then range=Neji.Spells[id].range;radius=Neji.Spells[id].radius end
 if Zabuza.Spells[id] then range=Zabuza.Spells[id].range;radius=Zabuza.Spells[id].radius end
 if Guy.Spells[id] then
  local state=game:GetService("Players").LocalPlayer:FindFirstChild("HeroState")
  range=Guy.range(id,if state then (state:GetAttribute("Rank_GuySenpu") or 1) :: number else 1)
  radius=Guy.Spells[id].radius
 end
 if Madara.Spells[id] then range=Madara.Spells[id].range;radius=Madara.Spells[id].radius end
 if Obito.Spells[id] then range=Obito.Spells[id].range;radius=Obito.Spells[id].radius end
 if Kakashi.Spells[id] then range=Kakashi.Spells[id].range;radius=Kakashi.Spells[id].radius end
 if id=="KakashiNinken" then
		local state=Players.LocalPlayer:FindFirstChild("HeroState")
		range=Kakashi.packRange(if state then (state:GetAttribute("Rank_KakashiPack") or 0) :: number else 0)
	end
 if Nagato.Spells[id] then range=Nagato.Spells[id].range;radius=Nagato.Spells[id].radius end
 if Extras[id] then range=Extras[id].range;radius=Extras[id].radius end
	return if root and root:IsA("BasePart") then root else nil, Units.toStuds(range), Units.toStuds(radius)
end
-- Probe actual visible surfaces just outside the pointer. A wall blocks each ray
-- independently and a ground-targeted cast never enters this path.
local function assistedHit(id: string, point: Vector2?): RaycastResult?
	local ray = Camera.GetAimRay(point)
	if not ray then return nil end
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = exclusions(true)
	local direct = workspace:Raycast(ray.Origin, ray.Direction * 500, params)
	local origin, range = Targeting.Geometry(id)
	if not origin then return direct end
	local basis = CFrame.lookAt(ray.Origin, ray.Origin + ray.Direction)
	local team = Players.LocalPlayer:GetAttribute("TeamId")
	local function validRoot(hit: RaycastResult?): BasePart?
		local model = modelAt(hit)
		if not model then return nil end
		local hp = model:FindFirstChildOfClass("Humanoid")
		local root = model:FindFirstChild("HumanoidRootPart")
		local kind = model:GetAttribute("EntityKind")
		if not hp or hp.Health <= 0 or not root or not root:IsA("BasePart") then return nil end
		if kind ~= "Hero" and kind ~= "Minion" and kind ~= "Summon" then return nil end
		if (model:GetAttribute("ZabuzaHidden") or Visibility.hidden(Players.LocalPlayer.Character,model)) and model:GetAttribute("TeamId")~=team then return nil end
		if id ~= "BanshoTenin" and team ~= nil and team == model:GetAttribute("TeamId") then return nil end
		if model:GetAttribute("NagatoHidden") or model:FindFirstChildOfClass("ForceField") or model:GetAttribute("CombatDisabled") or model:GetAttribute("IsDestroyed") then return nil end
		if (root.Position - (origin :: BasePart).Position).Magnitude > range then return nil end
		return root
	end
	if validRoot(direct) then return direct end
	for _, degrees in {0.5, 1} do
		local spread = math.tan(math.rad(degrees))
		local best: RaycastResult? = nil
		local bestError = math.huge
		for index = 0, 7 do
			local angle = index * math.pi / 4
			local offset = basis.RightVector * math.cos(angle) + basis.UpVector * math.sin(angle)
			local hit = workspace:Raycast(ray.Origin, (ray.Direction + offset * spread).Unit * 500, params)
			local root = validRoot(hit)
			if not root then continue end
			local errorAngle = 1 - ray.Direction:Dot((root.Position - ray.Origin).Unit)
			if errorAngle < bestError then bestError, best = errorAngle, hit end
		end
		if best then return best end
	end
	return direct
end

local function assistsEnemy(id: string): boolean
	return id == "RasenshurikenThrow" or id == "GamakichiOil"
		or id == "RasenRangan" or id == "SageRasenganStrike"
		or (Itachi.Spells[id]~=nil and Itachi.Spells[id].target=="Enemy") or (Neji.Spells[id]~=nil and Neji.Spells[id].target=="Enemy") or (Zabuza.Spells[id]~=nil and Zabuza.Spells[id].target=="Enemy") or (Guy.Spells[id]~=nil and Guy.Spells[id].target=="Enemy") or (Madara.Spells[id]~=nil and Madara.Spells[id].target=="Enemy") or (Obito.Spells[id]~=nil and Obito.Spells[id].target=="Enemy") or (Kakashi.Spells[id]~=nil and Kakashi.Spells[id].target=="Enemy") or (Nagato.Spells[id]~=nil and Nagato.Spells[id].target=="Enemy")
		or (Extras[id] ~= nil and Extras[id].target == "Unit")
		or (Sasuke.Spells[id] ~= nil and Sasuke.Spells[id].target == "Enemy")
end

function Targeting.Evaluate(id: string, point: Vector2?): (any, string?, Vector3?)
	local hit = if assistsEnemy(id) then assistedHit(id, point) else Targeting.Pick(point); if not hit then return nil, "Наведите курсор на цель или землю", nil end
	local model = modelAt(hit)
	local area = (Itachi.Spells[id]~=nil and Itachi.Spells[id].target=="Point") or (Neji.Spells[id]~=nil and Neji.Spells[id].target=="Point") or (Zabuza.Spells[id]~=nil and Zabuza.Spells[id].target=="Point") or (Guy.Spells[id]~=nil and Guy.Spells[id].target=="Point") or (Madara.Spells[id]~=nil and Madara.Spells[id].target=="Point") or (Obito.Spells[id]~=nil and Obito.Spells[id].target=="Point") or (Kakashi.Spells[id]~=nil and Kakashi.Spells[id].target=="Point") or (Nagato.Spells[id]~=nil and Nagato.Spells[id].target=="Point") or (Extras[id]~=nil and Extras[id].target=="Point") or id=="KuramaBomb" or (Sasuke.Spells[id]~=nil and Sasuke.Spells[id].target=="Point") or id=="ChoOdama" or id == "GamakichiChop" or id == "RikudoHY" or id == "RikudoHZ"
	local target: any = if area then hit.Position elseif id == "KcmDash" or id=="Amenotejikara" or (Obito.Spells[id] and Obito.Spells[id].target=="Either") then model or hit.Position else model
	if not target then return nil, "Наведите курсор на врага", hit.Position end
	local origin, range = Targeting.Geometry(id); if not origin then return nil, "Источник способности недоступен", hit.Position end
	local position = hit.Position
	if id=="KakashiKamui" then
		if not model and hit.Normal.Y>.65 then position+=Vector3.yAxis*2.25 end
		target=position
	elseif area and id~="KakashiRaiden" then
		-- Aiming at a torso anchors the area to the floor under it, not to its side normal.
		local ground = workspace:Raycast(position+Vector3.new(0,12,0),Vector3.new(0,-36,0),terrainParams())
		if not ground then return nil, "Наведите курсор на землю", position end
		if id=="ObitoWood" and ground.Normal.Y<.5 then return nil,"Выберите поверхность земли",position end
		position = ground.Position; target = position
	end
	if typeof(target) == "Instance" then
		local targetModel = target :: Model
		local hp = targetModel:FindFirstChildOfClass("Humanoid")
		local root = targetModel:FindFirstChild("HumanoidRootPart")
		local ownTeam = Players.LocalPlayer:GetAttribute("TeamId")
		local caster = Players.LocalPlayer.Character
		if not hp or hp.Health <= 0 or not root or not root:IsA("BasePart") or targetModel:FindFirstChildOfClass("ForceField")
			or (targetModel:GetAttribute("TeamId")~=ownTeam and (targetModel:GetAttribute("ZabuzaHidden") or Visibility.hidden(caster,targetModel)))
			or (id=="ObitoBarrier" and targetModel:GetAttribute("TeamId")~=ownTeam) or targetModel:GetAttribute("ObitoPhase") or (id~="ObitoTravel" and caster and caster:GetAttribute("ObitoRealm")~=targetModel:GetAttribute("ObitoRealm")) or targetModel:GetAttribute("NagatoHidden") == true or targetModel:GetAttribute("CombatDisabled") == true or targetModel:GetAttribute("IsDestroyed") == true
			or ((id=="ChameleonAlly" or id=="KakashiRescue") and (targetModel:GetAttribute("EntityKind")~="Hero" or targetModel:GetAttribute("TeamId")~=ownTeam)) or (id~="ObitoVortex" and id~="ObitoBarrier" and id~="ChameleonAlly" and id~="KakashiRescue" and id~="BanshoTenin" and id~="AodaBind" and ownTeam ~= nil and targetModel:GetAttribute("TeamId") == ownTeam) then return nil, "Недоступная цель", hit.Position end
		local kind = targetModel:GetAttribute("EntityKind")
		if id ~= "CloneCommand" and kind ~= "Hero" and kind ~= "Minion" and kind ~= "Summon" then return nil, "Выберите бойца", hit.Position end
		position = root.Position
	end
	if Obito.Spells[id] then range=Units.toStuds(Obito.castRange(id,typeof(target)=="Instance")) end
	if (position-origin.Position).Magnitude > range then return nil, "Слишком далеко", position end
 local character=Players.LocalPlayer.Character
 if id=="Amenotejikara" and typeof(target)=="Vector3" and character and ((character:GetAttribute("AmenotejikaraSelectingUntil") or 0) :: number)<=workspace:GetServerTimeNow() then
  local delta=position-origin.Position;if delta.Magnitude>Units.toStuds(900) then position=origin.Position+delta.Unit*Units.toStuds(900);target=position end
 end
	-- Only these techniques use server terrain visibility checks. Clone orders,
	-- Sleep and ranged ultimates must not acquire a new client-only LOS restriction.
	if id == "KcmDash" or id == "GamakichiOil" or id == "GamakichiChop" then
		local destination = if id == "KcmDash" then position else position+Vector3.new(0,.1,0)
		if workspace:Raycast(origin.Position, destination-origin.Position, terrainParams()) then return nil, "Путь перекрыт", position end
	end
	if id == "KcmDash" then
		if math.abs(position.Y-origin.Position.Y)>12 then return nil, "Слишком большой перепад высоты", position end
		local destination = position
		if typeof(target) == "Instance" then
			local flat = (origin.Position-destination)*Vector3.new(1,0,1)
			if flat.Magnitude>.01 then destination += flat.Unit*3 end
		end
		local params = RaycastParams.new(); params.RespectCanCollide = true
		local ignored: {Instance} = {}; if Players.LocalPlayer.Character then table.insert(ignored,Players.LocalPlayer.Character :: Model) end
		if typeof(target) == "Instance" then table.insert(ignored,target) end
		params.FilterDescendantsInstances = ignored
		local ground = workspace:Raycast(destination+Vector3.new(0,6,0),Vector3.new(0,-18,0),params)
		if not ground or ground.Normal.Y<.5 then return nil, "Выберите устойчивую поверхность", position end
		local humanoid = if origin.Parent then origin.Parent:FindFirstChildOfClass("Humanoid") else nil
		destination = Vector3.new(destination.X,ground.Position.Y+(if humanoid then humanoid.HipHeight else 2)+origin.Size.Y/2,destination.Z)
		local movement = destination-origin.Position
		if movement.Magnitude>.01 and workspace:Blockcast(origin.CFrame,origin.Size*.8,movement,params) then return nil, "Путь перекрыт", destination end
		position = destination
	end
	return target, nil, position
end
function Targeting.Clear()
	if folder then folder:Destroy(); folder = nil end
	table.clear(ring); table.clear(growthRing); line = nil; marker = nil; highlight = nil
	Players.LocalPlayer:SetAttribute("AimTargetValid", nil)
end
local function part(name: string): Part
	local p = Instance.new("Part"); p.Name = name; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
	p.Material = Enum.Material.Neon; p.CastShadow = false; p.Transparency = .35; p.Parent = folder; return p
end
function Targeting.Preview(id: string): string?
	if not folder then
		local created = Instance.new("Folder"); created.Name = "LocalAbilityAim"; created.Parent = workspace; folder = created
		for _ = 1,32 do table.insert(ring, part("Range")) end
		for _ = 1,32 do table.insert(growthRing, part("ExpansionLimit")) end
		line = part("Direction"); marker = part("Area"); marker.Shape = Enum.PartType.Cylinder
		highlight = Instance.new("Highlight"); highlight.DepthMode = Enum.HighlightDepthMode.Occluded; highlight.FillTransparency = .85; highlight.Parent = folder
	end
	local target, reason, position
	if Camera.CanAim() then target, reason, position = Targeting.Evaluate(id)
	else reason = "Наведите курсор на поле" end
	local terrain = terrainParams()
	local root, range, radius = Targeting.Geometry(id)
	local color = if reason then invalidColor else validColor
 if not reason and Sasuke.Spells[id] then color=if id=="Kirin" or string.find(id,"Chidori") then Color3.fromRGB(126,216,255) elseif id=="SasukeFireball" or id=="PhoenixFlowers" then Color3.fromRGB(255,159,70) else Color3.fromRGB(191,128,255) end
	Players.LocalPlayer:SetAttribute("AimTargetValid", reason == nil)
	if root then
		local floor = workspace:Raycast(root.Position,Vector3.new(0,-20,0),terrain)
		local center = if floor then floor.Position+Vector3.new(0,.08,0) else root.Position-Vector3.new(0,2.6,0)
		for i,p in ring do
			local a,b = (i-1)*math.pi/16, i*math.pi/16
			local first = center+Vector3.new(math.cos(a),0,math.sin(a))*range
			local last = center+Vector3.new(math.cos(b),0,math.sin(b))*range
			p.Size = Vector3.new(.13,.13,(last-first).Magnitude); p.CFrame = CFrame.lookAt((first+last)/2,last); p.Color = color
		end
		if line then
			line.Transparency = if position then .4 else 1
			if position and (position-root.Position).Magnitude > .01 then
				line.Size = Vector3.new(.13,.13,(position-root.Position).Magnitude); line.CFrame = CFrame.lookAt((root.Position+position)/2, position); line.Color = color
			end
		end
	end
	if marker then
		marker.Transparency = if position then .8 else 1
		if position then marker.Size = Vector3.new(.06,math.max(1,radius*2),math.max(1,radius*2)); marker.CFrame = CFrame.new(position+Vector3.new(0,.08,0))*CFrame.Angles(0,0,math.pi/2); marker.Color = color end
	end
	local cone = id=="SasukeFireball" or id=="PhoenixFlowers" or id=="EntonMagatama"
	local boundary=not cone and (Sasuke.Spells[id]~=nil or Madara.Spells[id]~=nil or id=="ObitoWood") and radius>0 and id~="ChidoriEiso" and id~="Enton"
	local boundaryParams=if boundary then terrain else nil
	for i,p in growthRing do
		p.Transparency = if (id == "RikudoHY" or boundary) and position then .25 else 1
		if (id == "RikudoHY" or boundary) and position then
			local a,b = (i-1)*math.pi/16, i*math.pi/16
			local size=if boundary then radius else Units.toStuds(hyMaximumRadius)
			local first = position+Vector3.new(math.cos(a),0,math.sin(a))*size
			local last = position+Vector3.new(math.cos(b),0,math.sin(b))*size
			if boundary then local aHit=workspace:Raycast(first+Vector3.new(0,5,0),Vector3.new(0,-25,0),boundaryParams);local bHit=workspace:Raycast(last+Vector3.new(0,5,0),Vector3.new(0,-25,0),boundaryParams);if aHit then first=aHit.Position+Vector3.new(0,.1,0) end;if bHit then last=bHit.Position+Vector3.new(0,.1,0) end end
			p.Size=Vector3.new(.1,.1,(last-first).Magnitude); p.CFrame=CFrame.lookAt((first+last)/2,last); p.Color=color
		end
	end
 if cone and root and position and marker then
  marker.Transparency=1
  local delta=(position-root.Position)*Vector3.new(1,0,1)
  if delta.Magnitude>.01 then
   local dir=delta.Unit;local side=dir:Cross(Vector3.yAxis)
   local function edge(index:number):Vector3
     local half=index<=16;local t=if half then index/16 else (32-index)/16
     local along=if id=="SasukeFireball" then 1125*t else 1000*t
     local width=0
     if id=="SasukeFireball" then
      for _,circle in {{100,100},{300,300},{675,450}} do width=math.max(width,math.sqrt(math.max(0,circle[2]^2-(along-circle[1])^2))) end
     else local angle=math.rad(if id=="PhoenixFlowers" then 25 else 50);width=math.sin(angle)*along;along*=math.cos(angle) end
     local pos=root.Position+dir*Units.toStuds(along)+side*Units.toStuds(width*(if half then 1 else -1))
     local hit=workspace:Raycast(pos+Vector3.yAxis*5,-Vector3.yAxis*25,terrain)
     return if hit then hit.Position+Vector3.yAxis*.1 else pos-Vector3.yAxis*2.5
    end
   local a=edge(0)
   for i,p in growthRing do
    local b=edge(i)
    p.Transparency=.4;p.Color=color;p.Size=Vector3.new(.1,.1,math.max(.01,(b-a).Magnitude));p.CFrame=CFrame.lookAt((a+b)/2,b)
    a=b
   end
  end
 elseif (id=="Enton" or id=="ObitoWoodSpear") and root and position and marker then
  local delta=position-root.Position
  if id=="ObitoWoodSpear" then delta*=Vector3.new(1,0,1) end
  local distance=if id=="ObitoWoodSpear" then range else math.min(range,delta.Magnitude)
  if distance>.01 and delta.Magnitude>.01 then
   local finish=root.Position+delta.Unit*distance;local hit=workspace:Raycast(root.Position,finish-root.Position,terrain);if hit then finish=hit.Position end
   marker.Shape=Enum.PartType.Block;marker.Size=Vector3.new(radius*2,.06,math.max(.1,(finish-root.Position).Magnitude));marker.CFrame=CFrame.lookAt((root.Position+finish)/2,finish);marker.Transparency=.78
  end
 elseif id=="KakashiKamui" and position and marker then
  marker.Shape=Enum.PartType.Ball;marker.Size=Vector3.one*.38;marker.CFrame=CFrame.new(position);marker.Transparency=.18
  if line then line.Transparency=1 end
 elseif marker then marker.Shape=Enum.PartType.Cylinder end
	if highlight then highlight.Adornee = if typeof(target) == "Instance" then target else nil; highlight.FillColor = color; highlight.OutlineColor = color end
	return reason
end
return Targeting
