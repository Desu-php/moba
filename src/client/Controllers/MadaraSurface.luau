--!strict
local Media=require(script.Parent.LocalRigMedia)
local data=script.Parent:WaitForChild("MadaraStormMedia")
local templates:{[string]:MeshPart}={}
local ready=Instance.new("BindableEvent")
local loading,finished=false,false
local Surface={}
local function prepare()
	local textures=data:WaitForChild("Textures")
	local body=Media.readTexture(textures:WaitForChild("3mdrbody"))
	local eyes=Media.readTexture(textures:WaitForChild("3mdreye_rin"))
	for _,folder in data:WaitForChild("Meshes"):GetChildren() do
		local part=Media.readMesh(folder,if folder.Name:find("_Eye") then eyes else body)
		part.DoubleSided=true
		templates[folder.Name]=part
		task.wait()
	end
end
function Surface.fit(rig:Instance)
	if not finished then
		if loading then ready.Event:Wait() else
			loading=true
			local ok=pcall(prepare)
			if not ok then
				for _,part in templates do part:Destroy() end
				table.clear(templates)
			end
			finished=true;ready:Fire()
		end
	end
	if not rig.Parent then return end
	local centers=data:WaitForChild("Centers")
	for name,template in templates do
		local driver=rig:FindFirstChild(string.split(name,"_")[1])
		if not driver or not driver:IsA("BasePart") or driver:FindFirstChild("Surface"..name) then continue end
		local part=template:Clone();part.Name="Surface"..name
		part.Anchored=driver.Anchored
		part.CFrame=driver.CFrame*CFrame.new((centers:FindFirstChild(name) :: Vector3Value).Value)
		part.Transparency=driver.Transparency
		if not part.Anchored then
			local weld=Instance.new("WeldConstraint");weld.Part0,weld.Part1=driver,part;weld.Parent=part
		end
		driver.LocalTransparencyModifier=1
		driver:GetPropertyChangedSignal("Transparency"):Connect(function()
			if part.Parent then part.Transparency=driver.Transparency end
		end)
		part.Parent=driver
	end
end
return Surface
