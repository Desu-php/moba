--!strict
local HeroViews = require(script.Parent.HeroViews)
-- Continuous Blender renders. The mouth sits at pixel (12,144) of each cel.
-- See assets/katon/export_casts.py. Advance by server time, never by FPS.
local Media = require(script.Parent.LocalRigMedia)
local Assets = game:GetService("AssetService")
local Players = game:GetService("Players")
local Visibility = require(script.Parent.KamuiVisibility)
local Flow = {}
local tile = Vector2.new(480,288)
local pageSize = Vector2.new(960,864)
local centers: {[string]: number} = {
	FireBreath=8.23, FireLine=9.17, FireFront=9.81, ObitoRanbu=10.8,
}
type Pages = {Content}
type Strip = {part: Part, gui: BillboardGui, plane: Frame, image: ImageLabel, layers: {ImageLabel}, track: string}
local cache: {[string]: Pages} = {}
local requested: {[string]: boolean} = {}
local pending: {string} = {}
local working = false
-- Never rebind an uploaded label to a different technique. IsLoaded can
-- briefly describe the old texture while the new one is being uploaded.
local spare: {[string]: {Strip}} = {}

-- Freeze each page in the local DataModel just once. One temporary image
-- at a time, never one per caster or per frame. The small layered sprites
-- keep running if a device refuses the allocation or while it is loading.
local function decode(source: Instance): Content
	local rgba = Media.readAsset(source)
	assert(buffer.len(rgba)==pageSize.X*pageSize.Y*4, "Invalid Katon page")
	local editable = assert(Assets:CreateEditableImage({Size=pageSize}))
	editable:WritePixelsBuffer(Vector2.zero,pageSize,rgba)
	local ok,status,content = pcall(function()
		return Assets:CreateDataModelContentAsync(Content.fromObject(editable))
	end)
	editable:Destroy()
	assert(ok and status==Enum.CreateContentResult.Success and content, "Cannot bake Katon page")
	return content
end

local function load()
	local media = script.Parent:FindFirstChild("KatonMedia")
	local casts = media and media:FindFirstChild("Casts")
	while #pending>0 and casts do
		local id = table.remove(pending,1) :: string
		local pages: Pages = {}
		for i=0,4 do
			local source = casts:FindFirstChild(id..i)
			if not source then break end
			local ok,page = pcall(decode,source)
			if not ok then break end
			table.insert(pages,page)
			-- Playback can start on the first six frames. Do not stall the
			-- opening breath on the remaining pages or a later memory limit.
			cache[id]=pages
			task.wait()
		end
	end
	working=false
end

function Flow.ready(id: string, count: number?): boolean
	if cache[id] then return #cache[id]>=(count or 1) end
	if centers[id] and not requested[id] then
		requested[id]=true
		table.insert(pending,id)
		if not working then working=true; task.defer(load) end
	end
	return false
end

local function makeLabel(plane: Frame): ImageLabel
	local image=Instance.new("ImageLabel")
	image.Name="Queued"
	image.AnchorPoint=Vector2.one*.5
	image.Position=UDim2.fromScale(.5,.5)
	image.Size=UDim2.fromOffset(2,2)
	image.BackgroundTransparency=1
	image.ImageRectSize=tile
	image.Parent=plane
	image.ImageTransparency=1
	return image
end

local function create(id: string): Strip
	local anchor=Instance.new("Part")
	anchor.Name="Jet"
	anchor.Anchored=true
	anchor.CanTouch,anchor.CanQuery,anchor.CanCollide,anchor.CastShadow=false,false,false,false
	anchor.Size=Vector3.one*.05
	anchor.Transparency=1
	local gui=Instance.new("BillboardGui")
	gui.Name="Flame"
	gui.LightInfluence=0
	gui.ClipsDescendants=false
	gui.MaxDistance=480
	gui.Parent=anchor
	local plane=Instance.new("Frame")
	plane.Name="Plane"
	plane.BackgroundTransparency=1
	plane.AnchorPoint=Vector2.one*.5
	plane.Position=UDim2.fromScale(.5,.5)
	plane.Parent=gui
	local image=makeLabel(plane)
	image.Name="BlenderFlow"
	return {part=anchor,gui=gui,plane=plane,image=image,layers={image},track=id}
end

function Flow.release(strip: Strip)
	local stock=spare[strip.track] or {}
	spare[strip.track]=stock
	if #stock<4 and strip.part.Parent then
		strip.image.ImageTransparency=1
		strip.part.Parent=nil
		table.insert(stock,strip)
	else strip.part:Destroy() end
end

-- Readability follows the screen silhouette. A character hidden by fog or
-- invisibility must never change the opacity and reveal their position.
local function overlapsHero(cam: Camera, caster: Model, source: Vector3, delta: Vector2, height: number): boolean
	local length=delta.Magnitude
	local axis=delta/length
	for _,hero in HeroViews.models() do
		if not hero or hero==caster or not hero.Parent then continue end
		local root=hero.PrimaryPart
		if not root then continue end
		local p,onScreen=cam:WorldToViewportPoint(root.Position)
		if not onScreen then continue end
		local relative=Vector2.new(p.X-source.X,p.Y-source.Y)
		local t=relative:Dot(axis)/length
		if t<0 or t>1.25 then continue end
		local radius=math.max(9,height*math.min(.43,.07+.35*t))
		if math.abs(relative:Cross(axis))>radius then continue end
		local hp=hero:FindFirstChildOfClass("Humanoid")
		if hp and hp.Health>0 and not Visibility.hidden(hero) then return true end
	end
	return false
end

function Flow.draw(e:any, mouth:Vector3, tip:Vector3, age:number, fade:number): boolean
	local cam=workspace.CurrentCamera
	if not cam or not Flow.ready(e.id) then return false end
	local strip: Strip? = e.flow
	if not strip then
		-- Remove the provisional sprites on the switch, leaving the ground
		-- indicators and independent dark/impact layers with their owner.
		local stock=spare[e.id]
		strip=(stock and table.remove(stock)) or create(e.id)
		strip.part.Parent=e.folder
		e.flow=strip
	end
	local s=strip :: Strip
	local gui=s.gui
	s.part.Position=mouth
	local a=cam:WorldToViewportPoint(mouth)
	local b=cam:WorldToViewportPoint(tip)
	-- A long channel cast towards the mobile camera can cross its near
	-- plane. Keep the visible part pointing down the same screen ray.
	if a.Z>.1 and b.Z<a.Z*.4 then
		tip=mouth:Lerp(tip,.6*a.Z/(a.Z-b.Z))
		b=cam:WorldToViewportPoint(tip)
	end
	local dx,dy=b.X-a.X,b.Y-a.Y
	local length=math.sqrt(dx*dx+dy*dy)
	if length<1 or a.Z<.01 or b.Z<.01 then gui.Enabled=false;return true end
	-- Perspective-correct placement: the projected centre must split the
	-- projected segment at 6.08 / reach even for casts towards the camera.
	local reach=centers[e.id]
	local f=6.08/reach
	local t=f*a.Z/((1-f)*b.Z+f*a.Z)
	local center=mouth:Lerp(tip,t)
	local width=length*12.8/reach
	local scale=math.clamp((tip-mouth).Magnitude/math.max(.01,((tip-mouth):Cross(cam.CFrame.LookVector)).Magnitude),1,1.28)
	local height=width*.6*scale
	-- A camera-facing plane at mid-range cuts through the floor, especially
	-- on shots travelling away from us. Pull it towards the eye on the
	-- same ray. Screen-space size and the emitter's projection stay fixed.
	local ray=center-cam.CFrame.Position
	local depth=math.max(.01,ray:Dot(cam.CFrame.LookVector))
	local near=math.max(.1,math.min(a.Z,b.Z)-(tip-mouth).Magnitude*.23)
	gui.StudsOffsetWorldSpace=center-mouth-ray*math.clamp(1-near/depth,0,.94)
	if e.black then
		local z=(mouth+gui.StudsOffsetWorldSpace-cam.CFrame.Position):Dot(cam.CFrame.LookVector)
		e.coronaCenter=cam.CFrame.Position+(tip-cam.CFrame.Position)*(z/b.Z)
		e.coronaScale=length*z*2*math.tan(math.rad(cam.FieldOfView*.5))/math.max(1,cam.ViewportSize.Y)/reach
	end
	gui.Size=UDim2.fromOffset(width,width)
	s.plane.Size=UDim2.fromScale(1,height/width)
	s.plane.Rotation=math.deg(math.atan2(dy,dx))
	local frame=math.floor(age*24)%30
	local pages=cache[e.id]
	-- Reassigning ImageContent on the visible label empties it during
	-- the GPU upload. Give each page its own label and keep the previous
	-- cel on screen until the next one is resident.
	for i,page in pages do
		local label=s.layers[i]
		if not label then
			label=makeLabel(s.plane)
			s.layers[i]=label
		end
		if label.ImageContent~=page then label.ImageContent=page end
		-- Prime queued pages at minimum size. Fully transparent labels
		-- can be skipped by the renderer even when IsLoaded is true.
		if label~=s.image or (Players.LocalPlayer and not e.usingFlow) then
			label.Size=UDim2.fromOffset(2,2)
			label.ImageTransparency=.98
		end
	end
	gui.Enabled=true
	local nextImage=s.layers[1+math.floor(frame/6)%#pages]
	if not Players.LocalPlayer or nextImage.IsLoaded then
		if s.image~=nextImage then
			s.image.Size=UDim2.fromOffset(2,2)
			s.image.ImageTransparency=.98
			s.image.Name="Queued"
			s.image=nextImage
			s.image.Name="BlenderFlow"
		end
		s.image.Size=UDim2.fromScale(1,1)
		s.image.ImageRectOffset=Vector2.new(frame%2*tile.X,math.floor(frame%6/2)*tile.Y)
	elseif not e.usingFlow then
		return false
	end
	if Players.LocalPlayer then
		if not e.nextSight or age>=e.nextSight then
			e.nextSight=age+.075
			e.dimTarget=if overlapsHero(cam,e.model,a,Vector2.new(dx,dy),height) then .48 else 0
		end
		local dt=math.max(0,age-(e.lastDraw or 0))
		e.lastDraw=age
		local dim=e.dim or 0
		e.dim=dim+(e.dimTarget-dim)*(1-math.exp(-dt*18))
		fade+=(1-fade)*e.dim
	end
	s.image.ImageTransparency=fade
	return true
end
return Flow
