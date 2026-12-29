--!strict
-- The mask only shades terrain. TeamSight and the combat rules decide which
-- units are visible. Looking elsewhere never contributes a vision source.
local FogOfWar = {}
type View = {frame: CFrame, x: number, y: number}
type Source = {position: Vector3, radius: number, model: Model}
type Disc = {x: number, z: number, inner: number, outer: number, scale: number}
local pool: {Disc} = {}
local discs: {Disc} = {}
local nearest: {Disc} = {}
local starts: {number} = {}
local function byRadiusX(a: Disc, b: Disc): boolean
	if a.outer ~= b.outer then return a.outer < b.outer end
	return a.x < b.x
end

-- Intersect a screen scanline with the combat floor. Our unrolled tactical
-- cameras have horizontal RightVector, so all pixels on a row share a depth.
-- Sorting gives linear scanlines per radius, even when waves overlap.
function FogOfWar.raster(pixels: buffer, width: number, height: number, view: View, floorY: number, sources: {Source}): boolean
	local frame = view.frame
	local eye, right = frame.Position, frame.RightVector
	local h, sin, cos = eye.Y-floorY, -frame.LookVector.Y, frame.UpVector.Y
	if h <= 0 or sin <= view.y*cos then return false end
	local top, bottom = h/(sin-view.y*cos), h/(sin+view.y*cos)
	local far, near = top*(cos+view.y*sin), bottom*(cos-view.y*sin)
	local count = 0
	table.clear(discs)
	for _, source in sources do
		local delta = source.position - eye
		local x = delta.X*right.X + delta.Z*right.Z
		local z = delta.X*right.Z - delta.Z*right.X
		local radius = source.radius
		local feather = math.min(8, radius*.35)
		local outer = radius + feather
		if radius <= 0 or math.abs(x) > top*view.x + outer or z < near-outer or z > far+outer then continue end
		local inner2 = (radius-feather)^2
		-- A single ally often covers the whole phone screen. The farthest
		-- point in a convex footprint is always one of its four corners.
		if (math.abs(x)+top*view.x)^2 + (z-far)^2 <= inner2
			and (math.abs(x)+bottom*view.x)^2 + (z-near)^2 <= inner2 then return false end
		count += 1
		local disc = pool[count]
		if not disc then
			disc = {x=0,z=0,inner=0,outer=0,scale=0}
			pool[count] = disc
		end
		disc.x, disc.z, disc.inner, disc.outer = x, z, inner2, outer*outer
		discs[count] = disc
		disc.scale = 1 / (disc.outer - inner2)
	end

	buffer.fill(pixels, 0, 255)
	if count == 0 then return true end
	table.sort(discs,byRadiusX)
	local mid = (width-1)*.5
	local shaded = false
	for row=0,height-1 do
		local v = (1-(2*row+1)/height)*view.y
		local depth = h/(sin-v*cos)
		local z, step = depth*(cos+v*sin), 2*view.x*depth/width
		local base = row*width*4
		local n = 0
		for i,disc in discs do
			-- Along this line every pair of equal-radius sources has a
			-- single nearest-source boundary. Keep the ordered boundaries
			-- and pop intervals hidden by a closer ally.
			if (disc.z-z)^2 < disc.outer then
				local cut = -math.huge
				while n > 0 do
					local prev = nearest[n]
					if disc.x == prev.x then
						cut = if (disc.z-z)^2 >= (prev.z-z)^2 then math.huge else -math.huge
					else
						cut = (disc.x+prev.x + ((disc.z-z)^2-(prev.z-z)^2)/(disc.x-prev.x))*.5
					end
					if cut > starts[n] then break end
					n -= 1
				end
				if cut < math.huge then
					n += 1
					starts[n] = if n == 1 then -math.huge else cut
					nearest[n] = disc
				end
			end
			if i == count or discs[i+1].outer ~= disc.outer then
				local first = 0
				for j=1,n do
					local last = if j == n then width-1 else math.min(width-1,math.floor(mid+starts[j+1]/step))
					local d = nearest[j]
					local dz = (d.z-z)^2-d.inner
					for x=first,last do
						local t = (((x-mid)*step-d.x)^2+dz)*d.scale
						local offset = base+x*4+3
						if t <= 0 then buffer.writeu8(pixels,offset,0)
						elseif t < 1 then
							local alpha = t*t*(3-2*t)*255
							if alpha < buffer.readu8(pixels,offset) then buffer.writeu8(pixels,offset,alpha) end
						end
					end
					first = math.max(0,last+1)
					if first == width then break end
				end
				n = 0
			end
		end
		if not shaded then
			for offset=base+3,base+width*4-1,4 do
				if buffer.readu8(pixels,offset) > 0 then shaded = true; break end
			end
		end
	end
	return shaded
end

local opacity = .54
local width, height = 80, 44
local columns, rows = 19, 32

-- Devices without editable image access use a small number of horizontal
-- gradients fed by the same mask. Only update strips whose samples changed.
local function strips(gui: ScreenGui, tint: Color3)
	local gradients: {UIGradient} = {}
	local lines: {Frame} = {}
	local previous: {string} = {}
	for y=0,rows-1 do
		local line = Instance.new("Frame")
		line.BorderSizePixel = 0
		line.BackgroundColor3 = tint
		line.BackgroundTransparency = 1-opacity
		lines[y+1] = line
		local gradient = Instance.new("UIGradient")
		gradient.Parent = line
		line.Parent = gui
		gradients[y+1] = gradient
	end
	-- Round shared edges once so non-integral row heights never leave seams.
	local function resize()
		local h = gui.AbsoluteSize.Y
		for i,line in lines do
			local y = math.floor((i-1)*h/rows)
			line.Position = UDim2.fromOffset(0,y)
			line.Size = UDim2.new(1,0,0,math.floor(i*h/rows)-y)
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	resize()
	return function(pixels: buffer)
		for i,gradient in gradients do
			local base = (i-1)*columns*4
			local bytes = buffer.readstring(pixels,base,columns*4)
			if previous[i] == bytes then continue end
			previous[i] = bytes
			local points: {NumberSequenceKeypoint} = {}
			for x=0,columns-1 do
				points[x+1] = NumberSequenceKeypoint.new(x/(columns-1),1-buffer.readu8(pixels,base+x*4+3)/255)
			end
			gradient.Transparency = NumberSequence.new(points)
		end
	end
end

local function layer(parent: PlayerGui)
	local tint = Color3.fromRGB(8,19,40)
	local gui = Instance.new("ScreenGui")
	gui.Name = "FogOfWar"
	gui.DisplayOrder = -100
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.Enabled = false
	local label = Instance.new("ImageLabel")
	local image: EditableImage? = nil
	local ok = pcall(function()
		local texture = game:GetService("AssetService"):CreateEditableImage({Size=Vector2.new(width,height)})
		if not texture then return end
		image = texture
		label.ImageContent = Content.fromObject(texture)
		label.BackgroundTransparency = 1
		label.ImageColor3 = tint
		label.ImageTransparency = 1-opacity
		label.Size = UDim2.fromScale(1,1)
		label.Parent = gui
	end)
	local fallback: ((buffer)->())? = nil
	local pixels = buffer.create(width*height*4)
	local function useStrips()
		label:Destroy()
		if image then image:Destroy(); image=nil end
		fallback = strips(gui,tint)
		pixels = buffer.create(columns*rows*4)
	end
	if not ok or not image then useStrips() end
	gui.Parent = parent
	local function draw(view: View, floorY: number, sources: {Source})
		local texture = image
		if texture then
			gui.Enabled = FogOfWar.raster(pixels,width,height,view,floorY,sources)
			if not gui.Enabled then return end
			if pcall(texture.WritePixelsBuffer,texture,Vector2.zero,texture.Size,pixels) then return end
			useStrips()
		end
		-- Gradient endpoints sit on the viewport edges, not pixel centres.
		local stripView = {frame=view.frame, x=view.x*columns/(columns-1), y=view.y}
		gui.Enabled = FogOfWar.raster(pixels,columns,rows,stripView,floorY,sources)
		if gui.Enabled and fallback then fallback(pixels) end
	end
	local function destroy()
		gui:Destroy()
		if image then image:Destroy() end
	end
	return {gui=gui,draw=draw,destroy=destroy}
end

local started = false
function FogOfWar.Start()
	if started then return end
	started = true
	local storage = game:GetService("ReplicatedStorage")
	local player = game:GetService("Players").LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui
	local cameraRules = require(storage.Shared.Combat.CombatCameraRules)
	local sight = require(storage.Shared.Combat.TeamSight)
	local mask: typeof(layer(playerGui))? = nil
	local lastView: View? = nil
	local lastSources: {Source}? = nil
	require(script.Parent.RoundController).Watch(function()
		sight.reset()
		if mask then mask.destroy(); mask=nil end
		lastView, lastSources = nil, nil
	end)
	game:GetService("RunService"):BindToRenderStep("CombatFog",Enum.RenderPriority.Camera.Value+2,function()
		local observer = player.Character
		local state = storage:FindFirstChild("SurvivalState")
		local map = workspace:FindFirstChild("Map")
		local ground = if map then map:FindFirstChild("Ground") else nil
		local arena = if ground then ground:FindFirstChild("Arena") else nil
		local view = cameraRules.view(workspace.CurrentCamera)
		if not observer or not state or state:GetAttribute("Phase") ~= "InProgress"
			or not arena or not arena:IsA("BasePart") or not view or not observer:GetAttribute("TeamId")
			or observer:GetAttribute("RoundId") ~= state:GetAttribute("RoundId")
			or player:GetAttribute("Spectating") or player:GetAttribute("HeroSelectionOpen")
			or observer:GetAttribute("KakashiDimension")
			or (observer:GetAttribute("ObitoRealm") and not player:GetAttribute("KamuiAiming")) then
			if mask then mask.gui.Enabled=false end
			lastView, lastSources = nil, nil
			return
		end
		-- Both modules publish new snapshots on change. Keep the mask
		-- locked to fast pans but skip uploads between still snapshots.
		local sources = sight.sources(observer)
		if view == lastView and sources == lastSources then return end
		lastView, lastSources = view, sources
		local active = mask or layer(playerGui)
		mask = active
		active.draw(view,arena.Position.Y+arena.Size.Y*.5,sources)
	end)
end

return table.freeze(FogOfWar)
