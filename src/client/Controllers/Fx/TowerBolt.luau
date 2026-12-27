--!strict
local Core = require(script.Parent.Core)
local Clip = require(script.Parent.TowerMotion)
local Rules = require(game.ReplicatedStorage.Shared.Game.TowerRules)
local Config = require(game.ReplicatedStorage.Shared.Config.TowerConfig)
local Visibility = require(script.Parent.Parent.KamuiVisibility)
local Bolt = {}
local white = Color3.fromRGB(255,254,232)
local colors = {
	Blue = {Color3.fromRGB(16,54,111), Color3.fromRGB(26,184,244), Color3.fromRGB(155,252,255)},
	Red = {Color3.fromRGB(110,20,48), Color3.fromRGB(255,75,48), Color3.fromRGB(255,202,105)},
}
type Track = {{number}}
local function sample(track: Track, t: number): (number,number,number,number,number)
	local frame = math.clamp(t,0,1)*(#track-1)
	local i = math.min(math.floor(frame)+1,#track-1)
	local a,b,u = track[i],track[i+1],frame-i+1
	return a[1]+(b[1]-a[1])*u,a[2]+(b[2]-a[2])*u,a[3]+(b[3]-a[3])*u,
		a[4]+(b[4]-a[4])*u,a[5]+(b[5]-a[5])*u
end

function Bolt.charge(t: number): number
	local _,_,_,size = sample(Clip.Charge,t)
	return size
end

-- PartType.Ball forces a uniform diameter. Scale the built-in sphere mesh
-- on a unit carrier instead. Core pools these separately from plain parts.
local shape = Instance.new("Part")
shape.Size = Vector3.one
shape.Anchored = true
shape.CanCollide,shape.CanTouch,shape.CanQuery,shape.CastShadow = false,false,false,false
local mesh = Instance.new("SpecialMesh")
mesh.MeshType = Enum.MeshType.Sphere
mesh.Parent = shape

local function oval(fx: Core.Scope, name: string, track: Track, phase: number, frame: CFrame,
	color: Color3, optional: boolean, fade: number)
	local part = fx:part(name,optional,shape) :: Part?
	if not part then return end
	local x,y,z,length,width = sample(track,phase)
	part.Material = if color == white then Enum.Material.Neon else Enum.Material.SmoothPlastic
	local surface = part:FindFirstChildOfClass("SpecialMesh") :: SpecialMesh
	surface.Scale = Vector3.new(width,width,length)
	part.CFrame = frame*CFrame.new(y,z,-x)
	part.Color = color
	part.Transparency = fade
end

function Bolt.play(owner: Folder, kind: string, tower: Model, at: number, origin: Vector3, destination: Vector3,
	teamId: string, body: BasePart?, speed: number): number
	local palette = if teamId=="Blue" then colors.Blue else colors.Red
	local position, previous = origin,0
	local duration = if kind=="Shot" then Config.MaxFlight elseif kind=="Impact" then .2
		elseif kind=="Destroyed" then Config.Visual.RuinFlashLifetime else Config.Visual.FountainDuration
	Core.play(owner,at,duration,function(age,fx)
		local t = age/duration
		if kind=="Shot" then
			local actor = if body then body.Parent else nil
			if not tower.Parent or tower:GetAttribute("IsDestroyed") or (body and not actor)
				or (actor and actor:IsA("Model") and Visibility.hidden(actor)) then
				owner.Parent=nil
				return
			end
			if body then destination=body.Position end
			local offset = destination-position
			if offset.Magnitude < .001 then owner.Parent=nil; return end
			local direction = offset.Unit
			local reached
			position,reached = Rules.step(position,destination,speed,age-previous)
			previous=age
			if reached then owner.Parent=nil; return end
			local up = if math.abs(direction.Y)>.995 then Vector3.zAxis else Vector3.yAxis
			local frame = CFrame.lookAlong(position,direction,up)
			local phase = (age%.4)/.4
			oval(fx,"TowerCore",Clip.Pearl,phase,frame,white,false,0)
			oval(fx,"TowerBody",Clip.Chakra,phase,frame,palette[2],false,0)
			oval(fx,"TowerMantle",Clip.Mantle,phase,frame,palette[1],false,0)
			oval(fx,"TowerWake",Clip.Wake,phase,frame,palette[2],true,.1)
			oval(fx,"TowerRibbonL",Clip["Ribbon-1"],phase,frame,palette[3],true,0)
			oval(fx,"TowerRibbonR",Clip.Ribbon1,phase,frame,palette[3],true,0)
		elseif kind=="Impact" then
			local frame = CFrame.new(destination)
			oval(fx,"TowerHit",Clip.Burst,t,frame,white,false,t*t)
			for i=1,6 do
				oval(fx,"TowerRay"..i,Clip.Petal,t,frame*CFrame.Angles(0,i*math.pi/3,.0),
					if i%2==0 then palette[2] else palette[3],true,t*t)
			end
		else
			local part = fx:part("Tower"..kind,false) :: Part
			part.Shape,part.Material = Enum.PartType.Ball,Enum.Material.Neon
			part.Position = origin:Lerp(destination,t)
			part.Size = Vector3.one*(if kind=="Destroyed" then 3+9*t else .85)
			part.Color,part.Transparency = palette[2],t
		end
	end)
	return at+duration
end
return Bolt
