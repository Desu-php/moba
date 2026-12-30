--!strict
-- The server sends a key on the visible block rig. Clients build a primitive
-- silhouette immediately, then exchange it for one mesh per moving segment.
local Tags = game:GetService("CollectionService")
local Http = game:GetService("HttpService")
local Library = require(script.Parent.CostumeLibrary)
local Palettes = require(game:GetService("ReplicatedStorage").Shared.Config.RosterTints)
local Media = script.Parent:WaitForChild("RosterMedia")
local Costume = {}
local tag = "RosterR15Costume"

type Piece = {body: string, part: BasePart, offset: CFrame}
type Pieces = {[string]: {Piece}}
type Asset = {
	source: Instance, fallback: Pieces?, detailed: Pieces?, waiting: {[Instance]: Model}, requested: boolean, failed: boolean?,
}
local cache: {[string]: Asset} = {}
local watch: {[string]: {string}} = {
	Sasuke = {"SasukeMode", "SasukeEyeRank"},
	Itachi = {"ItachiEye", "ItachiMS"},
	Neji = {"NejiEye"},
	Obito = {"ObitoEye", "ObitoMangekyo", "ObitoEyeRank"},
	Guy = {"GuyNunchakuBonus"},
}

local function variant(model: Model, key: string): string
	if key == "Guy" then return if model:GetAttribute("GuyNunchakuBonus") then "Nunchaku" else "" end
	if key == "Sasuke" then
		local mode = (model:GetAttribute("SasukeMode") or 0) :: number
		if mode == 2 and ((model:GetAttribute("SasukeEyeRank") or 0) :: number) >= 4 then return "Face4" end
		return "Face" .. mode
	end
	if key == "Itachi" and model:GetAttribute("ItachiEye") then
		return if model:GetAttribute("ItachiMS") then "Face2" else "Face1"
	end
	if key == "Neji" and model:GetAttribute("NejiEye") then return "Face1" end
	if key == "Obito" and model:GetAttribute("ObitoEye") then
		if ((model:GetAttribute("ObitoEyeRank") or 0) :: number) >= 5 then return "Face3" end
		return if model:GetAttribute("ObitoMangekyo") then "Face2" else "Face1"
	end
	return if watch[key] then "Face0" else ""
end

local function insert(groups: Pieces, name: string, body: string, part: BasePart, offset: CFrame)
	if not groups[name] then groups[name] = {} end
	table.insert(groups[name], {body=body, part=part, offset=offset})
end

local function fallback(source: Instance): Pieces
	local groups: Pieces = {}
	local rows = Http:JSONDecode((source:FindFirstChild("Fallback") :: StringValue).Value)
	for _, row in rows do
		local part = Instance.new("Part")
		part.Name = row[3]
		-- Roblox constrains a Ball part to equal dimensions. A sphere mesh
		-- keeps the drawn aspect of thin eyes, hair caps and cloak emblems.
		if row[4] == "Ball" then
			local sphere = Instance.new("SpecialMesh")
			sphere.MeshType = Enum.MeshType.Sphere
			sphere.Parent = part
		else
			part.Shape = (Enum.PartType :: any)[row[4]]
		end
		part.Color = Color3.fromHex(row[5])
		part.Size = Vector3.new(row[6][1],row[6][2],row[6][3])
		part.Material = Enum.Material.SmoothPlastic
		insert(groups,row[1],row[2],part,(CFrame.new :: any)(table.unpack(row[7])))
	end
	return groups
end

local rest = CFrame.new(1.04,1.03,.82)*CFrame.Angles(0,0,.66)*CFrame.Angles(0,math.pi/2,0)
local function bladeGrip(model: Model, batch: Folder): Part
	local grip = Instance.new("Part")
	grip.Name = "Kubikiribocho"
	grip.Size = Vector3.new(.12,.12,.12)
	grip.Transparency = 1
	grip:SetAttribute("Rest",rest)
	grip:SetAttribute("AppearanceTransparency",1)
	Library.mount(grip,model:FindFirstChild("UpperTorso") :: BasePart,rest,batch)
	local function pin(name: string, z: number): Attachment
		local a = Instance.new("Attachment")
		a.Name, a.Position, a.Parent = name, Vector3.new(0,-.52,-z), grip
		return a
	end
	local arc = Instance.new("Trail")
	arc.Name = "Arc"
	arc.Attachment0, arc.Attachment1 = pin("Heel",1.67),pin("Tip",5.4)
	arc.Color = ColorSequence.new(Color3.fromRGB(237,246,254),Color3.fromRGB(99,197,235))
	arc.Transparency,arc.Lifetime,arc.Enabled = NumberSequence.new(.45,1),.12,false
	arc.Parent = grip
	return grip
end

local function assemble(model: Model, folder: Instance, key: string, asset: Asset)
	local detailed = asset.detailed ~= nil
	local stage = variant(model,key)
	local replace = folder:GetAttribute("RosterDetailed") ~= detailed
	if not replace and folder:GetAttribute("RosterVariant") == stage then return end
	local pieces = asset.detailed or asset.fallback :: Pieces
	local batch = Instance.new("Folder")
	local grip = if replace and pieces.Blade then bladeGrip(model,batch) else nil
	for name, group in pieces do
		local dynamic = name:sub(1,4) == "Face" or name == "Nunchaku"
		if (dynamic and name ~= stage) or (not dynamic and not replace) then continue end
		for _, spec in group do
			local part = spec.part:Clone()
			local blade = name == "Blade"
			local body = model:FindFirstChild(if blade then "UpperTorso" else spec.body) :: BasePart
			if dynamic then part:SetAttribute("VariantPiece",true) end
			if not dynamic and (body.Name == "Head" or body.Name:find("Upper")) then
				part:SetAttribute("ShadowSilhouette",true)
			end
			Library.mount(part,body,if blade then rest*spec.offset else spec.offset,batch,if blade then grip else nil)
		end
	end
	for _, old in folder:GetChildren() do
		if old:GetAttribute("RosterPiece") and (replace or old:GetAttribute("VariantPiece")) then old:Destroy() end
	end
	for _, part in batch:GetChildren() do
		part:SetAttribute("RosterPiece",true)
		part.Parent = folder
	end
	batch:Destroy()
	folder:SetAttribute("RosterDetailed",detailed)
	folder:SetAttribute("RosterVariant",stage)
	folder:SetAttribute("AppearanceParts",#folder:GetChildren())
	folder:SetAttribute("AppearanceDescendants",#folder:GetDescendants())
end

local function prepare(key: string, asset: Asset)
	local templates: Library.Templates = {}
	local offsets: {[string]: CFrame} = {}
	local ok, message = pcall(Library.load,asset.source,templates,offsets)
	if not ok or not templates.Head or not templates.UpperTorso then
		for _, part in templates do part:Destroy() end
		asset.failed = true
		warn("R15 primitive costume in use",key,message)
	else
		local groups: Pieces = {}
		for name, part in templates do
			local body = if name:sub(1,4) == "Face" then "Head"
				elseif name == "Blade" or name == "Nunchaku" then "RightHand" else name
			part.Name = if name:sub(1,4) == "Face" then "Face" else "Costume" .. name
			insert(groups,name,body,part,offsets[name])
		end
		asset.detailed = groups
		for folder, model in asset.waiting do
			if folder.Parent == model and model:IsDescendantOf(workspace) then assemble(model,folder,key,asset) end
		end
		if asset.fallback then
			for _, group in asset.fallback do for _, piece in group do piece.part:Destroy() end end
			asset.fallback = nil
		end
	end
	table.clear(asset.waiting)
end

local bound: {[Instance]: boolean} = setmetatable({},{__mode="k"}) :: any
function Costume.dress(model: Model, folder: Instance): boolean
	if folder.Parent ~= model or not model:IsDescendantOf(workspace) then return false end
	local key = folder:GetAttribute("CostumeKey")
	if typeof(key) ~= "string" or not Palettes[key] then return false end
	for name in Palettes[key] do if not model:FindFirstChild(name) then return false end end
	local asset = cache[key]
	if not asset then
		local source = Media:FindFirstChild(key) :: Instance
		asset = {source=source, fallback=fallback(source), detailed=nil, waiting={}, requested=false} :: Asset
		cache[key] = asset
	end
	assemble(model,folder,key,asset)
	if not bound[folder] then
		bound[folder] = true
		local connections: {RBXScriptConnection} = {}
		local function refresh()
			if folder.Parent == model and model:IsDescendantOf(workspace) then assemble(model,folder,key,asset) end
		end
		for _, attribute in watch[key] or {} do
			table.insert(connections,model:GetAttributeChangedSignal(attribute):Connect(refresh))
		end
		folder.Destroying:Once(function()
			asset.waiting[folder] = nil
			for _, signal in connections do signal:Disconnect() end
		end)
	end
	if not asset.requested then
		asset.requested = true
		task.defer(prepare,key,asset)
	end
	if not asset.detailed and not asset.failed then asset.waiting[folder] = model end
	return true
end

local function track(folder: Instance)
	local model = folder.Parent
	if not model or not model:IsA("Model") or not model:IsDescendantOf(workspace) then return end
	if Costume.dress(model,folder) then return end
	local added: RBXScriptConnection
	added = model.ChildAdded:Connect(function()
		if Costume.dress(model,folder) then added:Disconnect() end
	end)
	folder.Destroying:Once(function() added:Disconnect() end)
end

function Costume.Start()
	Tags:GetInstanceAddedSignal(tag):Connect(track)
	for _, folder in Tags:GetTagged(tag) do track(folder) end
end

return Costume
