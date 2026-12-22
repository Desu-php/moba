--!strict
-- Local ground ink. The owning effect supplies the ground point and lifetime.
local Ink = require(script.Parent.AimGuide)
local Footprint = require(game:GetService("ReplicatedStorage").Shared.Abilities.KatonFootprint)
local Boundary = {}
local spare: {Ink.Canvas} = {}
local amber = Color3.fromRGB(255,155,54)
local ash = Color3.fromRGB(215,177,140)
local scarlet = Color3.fromRGB(255,76,52)
type Handle = {
	parent: Instance, id: string, color: Color3, canvas: Ink.Canvas?,
	frame: Footprint.Frame?, ground: Vector3?, dir: Vector3?,
}

local function paint(draw: Ink.Canvas, frame: Footprint.Frame, ground: Vector3, dir: Vector3,
		width: number, color: Color3, alpha: number)
	local side = dir:Cross(Vector3.yAxis)
	local lane = frame.lane
	if lane then
		local first,last = ground+dir*lane.start,ground+dir*lane.finish
		if lane.start==lane.finish then
			draw.disc(first,lane.radius,color,1,true)
			return
		end
		local edge = side*lane.radius
		draw.line(first+edge,last+edge,width,color,alpha)
		draw.line(first-edge,last-edge,width,color,alpha)
		draw.arc(first,-dir,lane.radius,math.pi*.5,width,color,alpha,width)
		draw.arc(last,dir,lane.radius,math.pi*.5,width,color,alpha,width)
	end
	for _,arc in frame.arcs do
		local c = arc.circle
		local center = ground+dir*c.x+side*c.y
		if arc.half==math.pi then
			-- A single occluded ground disc replaces an entire ring of parts.
			draw.disc(center,c.r,color,1,true)
		else
			local axis = dir*math.cos(arc.angle)+side*math.sin(arc.angle)
			draw.arc(center,axis,c.r,arc.half,width,color,alpha,width)
		end
	end
end

function Boundary.preview(draw: Ink.Canvas, id: string, origin: Vector3, dir: Vector3, width: number, color: Color3): number
	local effect = if id=="GreatFireFront" then "FireFront" elseif id=="GreatFireLine" then "FireLine" else "FireBreath"
	local frame = Footprint.at(effect,math.huge)
	paint(draw,frame,origin,dir,width,color,.12)
	return frame.reach
end

function Boundary.new(parent: Instance, id: string): Handle
	local color = if id=="Ash" then ash elseif id=="ObitoBarrier" then scarlet else amber
	return {parent=parent,id=id,color=color,canvas=table.remove(spare) or Ink.new("DamageBoundary",true)}
end

function Boundary.update(h: Handle, ground: Vector3, direction: Vector3, age: number)
	local draw = h.canvas
	if not draw then return end
	local frame = Footprint.at(h.id,age)
	local dir = if h.id=="Ash" or h.id=="ObitoBarrier" then Vector3.zAxis else direction
	if frame==h.frame and ground==h.ground and dir==h.dir then return end
	h.frame,h.ground,h.dir = frame,ground,dir
	draw.begin()
	paint(draw,frame,ground,dir,.18,h.color,.43)
	draw.finish(h.parent)
end

function Boundary.release(h: Handle)
	local draw = h.canvas
	if not draw then return end
	h.canvas=nil
	-- Never cache a layer destroyed along with its owner.
	if draw.layer.Parent and #spare<2 then
		draw.hide()
		table.insert(spare,draw)
	else
		draw.layer:Destroy()
	end
end
return Boundary
