--!strict
local Collection = game:GetService("CollectionService")
local Media = require(script.Parent.LocalRigMedia)
local libraries = script.Parent:WaitForChild("MadaraPropMedia")
local Fallback = require(script.Parent.MadaraPropFallback)
local tag = "MadaraStormProp"
local templates: {[string]: MeshPart} = {}
local waiting: {[string]: {BasePart}} = {}
local libraryFor: {[string]: Instance} = {}
local requested: {[Instance]: boolean} = {}
local finished: {[Instance]: boolean} = {}
local queue: {Instance} = {}
local loading = false
for _, library in libraries:GetChildren() do
	for _, geometry in library:GetChildren() do
		if geometry.Name ~= "Pixels" then libraryFor[geometry.Name] = library end
	end
end

local function mount(driver: BasePart, template: MeshPart)
	if not driver:IsDescendantOf(workspace) or driver:FindFirstChild("StormSurface") then return end
	local part = template:Clone()
	part.Name = "StormSurface"
	part.Size = driver.Size
	part.CFrame = driver.CFrame
	part.Transparency = (driver:GetAttribute("PropTransparency") or 0) :: number
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = driver, part
	weld.Parent = part
	part.Parent = driver
	local low = driver:FindFirstChild("LowDetail")
	if low then low:Destroy() end
end

local function prepare(library: Instance)
	local texture = Media.readTexture(library:WaitForChild("Pixels"))
	for _, geometry in library:GetChildren() do
		if geometry.Name == "Pixels" then continue end
		local template = Media.readMesh(geometry, texture)
		template.DoubleSided = true
		templates[geometry.Name] = template
		for _, driver in waiting[geometry.Name] or {} do mount(driver, template) end
		waiting[geometry.Name] = nil
		task.wait()
	end
end

local function request(library: Instance)
	if requested[library] then return end
	requested[library] = true
	table.insert(queue, library)
	if loading then return end
	loading = true
	task.defer(function()
		while #queue > 0 do
			local nextLibrary = table.remove(queue, 1) :: Instance
			local ok, reason = pcall(prepare, nextLibrary)
			if not ok then warn("Madara prop texture", nextLibrary.Name, reason) end
			finished[nextLibrary] = true
			for _, geometry in nextLibrary:GetChildren() do waiting[geometry.Name] = nil end
		end
		loading = false
	end)
end

local function track(item: Instance)
	if not item:IsA("BasePart") or not item:IsDescendantOf(workspace) then return end
	if item.Parent and item.Parent.Name=="Gunbai" then
		local owner=item:FindFirstAncestorOfClass("Model")
		if owner then
			local function visibility(part:Instance)
				if part:IsA("BasePart") then
					part.LocalTransparencyModifier=if owner:GetAttribute("KakashiConcealed") then 1 else 0
				end
			end
			item.DescendantAdded:Connect(visibility)
			local changed=owner:GetAttributeChangedSignal("KakashiConcealed"):Connect(function()
				for _,part in item:GetDescendants() do visibility(part) end
			end)
			item.Destroying:Once(function() changed:Disconnect() end)
		end
	end
	local key = item.Name
	local template = templates[key]
	if template then mount(item, template); return end
	local library = libraryFor[key]
	if not library or finished[library] then Fallback.show(item); return end
	task.delay(.25,Fallback.show,item)
	local list = waiting[key] or {}
	waiting[key] = list
	table.insert(list, item)
	request(library)
end

local function start()
	Collection:GetInstanceAddedSignal(tag):Connect(track)
	for _, item in Collection:GetTagged(tag) do track(item) end
end
return {Start = start}
