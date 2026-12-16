--!strict
local Views=require(script.Parent.NpcViews)
local Afterimage={}
function Afterimage.play(model:Model,focus:Vector3,axis:Vector3,warp:boolean)
	local root=model:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then return end
	local camera=workspace.CurrentCamera
	if camera and (camera.CFrame.Position-(if warp then focus else root.Position)).Magnitude>290 then return end
	local folder=Instance.new("Folder");folder.Name=if warp then "KamuiAfterimage" else "EarthDiveAfterimage"
	local fragments:{ {source:BasePart,part:BasePart,cf:CFrame,size:Vector3,alpha:number} }={}
	local display=model:FindFirstChild("DisplayedHeroAppearance")
	local offset=if warp then focus-root.Position else Vector3.zero
	for _,p in model:GetDescendants() do
		if not p:IsA("BasePart") or p==root or not p.Archivable or p.LocalTransparencyModifier>=1 then continue end
		if display and p.Parent~=model and not p:IsDescendantOf(display) then continue end
		local saved=p:GetAttribute("KakashiVisibleAlpha")
		local alpha=if typeof(saved)=="number" then saved else p.Transparency
		if alpha>=.97 then continue end
		local copy=Views.fragment(p)
		copy.CFrame=p.CFrame+offset
		copy.Transparency=alpha;copy.Parent=folder
		table.insert(fragments,{source=p,part=copy,cf=copy.CFrame,size=p.Size,alpha=alpha})
		if #fragments>=90 then break end
	end
	folder.Parent=workspace
	local at=os.clock()
	Views.afterimage(folder,function()
		local t=math.clamp((os.clock()-at)/(if warp then .36 else .32),0,1)
		if t>=1 or not model.Parent or not folder.Parent then
			for _,f in fragments do Views.releaseFragment(f.source,f.part) end
			return false
		end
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
		return true
	end)
end
return Afterimage
