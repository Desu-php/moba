--!strict
local Run=game:GetService("RunService")
local Afterimage={}
function Afterimage.play(model:Model,focus:Vector3,axis:Vector3,warp:boolean)
	local root=model:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then return end
	local folder=Instance.new("Folder");folder.Name=if warp then "KamuiAfterimage" else "EarthDiveAfterimage"
	local fragments:{ {part:BasePart,cf:CFrame,size:Vector3,alpha:number} }={}
	local display=model:FindFirstChild("DisplayedHeroAppearance")
	local offset=if warp then focus-root.Position else Vector3.zero
	for _,p in model:GetDescendants() do
		if not p:IsA("BasePart") or p==root or not p.Archivable or p.LocalTransparencyModifier>=1 then continue end
		if display and p.Parent~=model and not p:IsDescendantOf(display) then continue end
		local saved=p:GetAttribute("KakashiVisibleAlpha")
		local alpha=if typeof(saved)=="number" then saved else p.Transparency
		if alpha>=.97 then continue end
		local copy=p:Clone()
		for _,child in copy:GetChildren() do
			if not (child:IsA("DataModelMesh") or child:IsA("Decal") or child:IsA("SurfaceAppearance")) then child:Destroy() end
		end
		copy.Anchored=true;copy.CanCollide=false;copy.CanQuery=false;copy.CanTouch=false;copy.CastShadow=false
		copy.CFrame=p.CFrame+offset
		copy.Transparency=alpha;copy.Parent=folder
		table.insert(fragments,{part=copy,cf=copy.CFrame,size=p.Size,alpha=alpha})
		if #fragments>=90 then break end
	end
	folder.Parent=workspace
	local at=os.clock()
	local connection:RBXScriptConnection
	connection=Run.PreRender:Connect(function()
		local t=math.clamp((os.clock()-at)/(if warp then .36 else .32),0,1)
		if t>=1 or not model.Parent then connection:Disconnect();folder:Destroy();return end
		for _,f in fragments do
			local cf=f.cf
			if warp then
				local offset=cf.Position-focus
				local twist=CFrame.fromAxisAngle(axis,t*t*(2.9+.26*math.min(offset.Magnitude,6)))
				local scale=math.max(.02,1-t^1.25)
				f.part.CFrame=CFrame.new(focus+twist:VectorToWorldSpace(offset)*scale)*twist*cf.Rotation
				f.part.Size=f.size*scale
			else
				f.part.CFrame=cf-Vector3.yAxis*4*t*t
			end
			f.part.Transparency=f.alpha+(1-f.alpha)*t^1.5
		end
	end)
end
return Afterimage
