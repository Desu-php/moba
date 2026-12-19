--!strict
local Shared = game:GetService("ReplicatedStorage").Shared
local ForestTrees = require(Shared.ForestTrees)
local Rules = require(Shared.Abilities.MadaraDefinitions)
local Flame = require(script.Parent.SasukeFlameFX)
local Ink = require(script.Parent.AimGuide)
local Grove = {}
local up = Vector3.yAxis

-- A leaf cluster on the actual fork leaves gaps between the 24 growth sites.
function Grove.crown(parent: Folder, scale: number, flower: boolean)
	local size = Vector3.new(7.5, 3.3, 6.7) * (scale / .4) * (if flower then .72 else 1)
	ForestTrees.crown(parent, "Leaves", CFrame.identity, size,
		if flower then Color3.fromRGB(68, 116, 62) else Color3.fromRGB(81, 136, 63))
	local leaves = parent:FindFirstChild("Leaves") :: MeshPart
	leaves.CastShadow = false
	leaves.Transparency = .24
	return function(fork: CFrame, growth: number, bud: number)
		leaves.CFrame = fork * CFrame.new(Vector3.new(6, 12, 5) * growth)
		leaves.Size = size * bud
		return leaves.Position
	end
end

local function anchor(name: string, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name, part.Size = name, size
	part.Anchored, part.Transparency, part.CastShadow = true, 1, false
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	return part
end

local function newFire()
	local roots = anchor("KatonRoots", Vector3.new(5, .2, 5))
	local crown = anchor("KatonCrown", Vector3.new(3, .2, 3))
	crown.Parent = roots
	local blaze = Instance.new("Fire")
	blaze.Color = Color3.fromRGB(255, 137, 28)
	blaze.SecondaryColor = Color3.fromRGB(255, 66, 10)
	blaze.Heat = 6
	blaze.Parent = crown
	local glow = Flame.Light(roots, 2.4, false)
	glow.Color = Color3.fromRGB(255, 108, 27)
	local layers = Flame.Attach(roots, 4.2, false, false)
	local tongues = assert(roots:FindFirstChild("FlameTongues")) :: ParticleEmitter
	tongues.LightEmission = .7
	tongues.Brightness = 2.4
	tongues.Speed = NumberRange.new(4, 9)
	tongues.Rate = 12
	local upper = tongues:Clone()
	upper.Rate = 11
	upper.Speed = NumberRange.new(3, 6)
	upper.Parent = crown
	for _,layer in layers do
		if layer.Name == "RisingEmbers" or layer.Name == "Soot" then layer.Parent = crown end
	end
	table.insert(layers, upper)
	return {roots=roots, blaze=blaze, crown=crown, layers=layers, glow=glow}
end

type FireKit = typeof(newFire())
local stock: {FireKit} = {}
local function acquire(): FireKit
	local n = #stock
	if n == 0 then return newFire() end
	local kit = stock[n]
	table.remove(stock)
	return kit
end
local burnInk = Ink.new("MokutonHeat")
local heat = Color3.fromRGB(255, 103, 34)
local lights = 0
function Grove.begin()
	lights = 0
	burnInk.begin()
end
local function mark(point: Vector3)
	burnInk.disc(point + up*.16, Rules.BurnRadius, heat, .91, true)
end
function Grove.finish()
	if lights > 0 then burnInk.finish() else burnInk.hide() end
end

-- Save the original vertex tint multipliers once, also for the primitive fallback.
function Grove.appearance(folder: Folder, point: Vector3)
	local parts: {{part: BasePart, color: Color3, material: Enum.Material, hot: Color3}} = {}
	for _,p in folder:GetChildren() do
		if not p:IsA("BasePart") or p.Transparency == 1 then continue end
		local hot = if p.Name == "Leaves" then Color3.fromRGB(209, 58, 15)
			elseif p.Name == "Petal" then Color3.fromRGB(255, 112, 17)
			elseif p.Name == "Receptacle" then Color3.fromRGB(255, 228, 95)
			elseif p.Name == "Runner" then Color3.fromRGB(132, 54, 24)
			else Color3.fromRGB(71, 39, 29)
		table.insert(parts, {part=p, color=p.Color, material=p.Material, hot=hot})
	end

	local phase = math.floor(point.X*3 + point.Z*7)%16
	local fire: FireKit? = nil
	local faded, burning = false, false
	local function release()
		local f = fire
		if not f then return end
		fire = nil
		for _,layer in f.layers do layer.Enabled = false; layer:Clear() end
		if #stock < 24 then
			f.roots.Parent = nil
			table.insert(stock, f)
		else
			f.roots:Destroy()
		end
	end
	local function update(covered: boolean, lit: boolean, visible: boolean, head: Vector3, age: number)
		if faded ~= covered or burning ~= lit then
			for _,piece in parts do
				local part = piece.part
				if faded ~= covered and part.Name ~= "Runner" then
					part.LocalTransparencyModifier = if covered then .8 else 0
				end
				if burning ~= lit then
					part.Color = if lit then piece.hot else piece.color
					if part.Name == "Petal" or part.Name == "Receptacle" then
						part.Material = if lit then Enum.Material.Neon else piece.material
					end
				end
			end
			faded, burning = covered, lit
		end
		if not lit or not visible then release(); return end
		mark(point)
		local f = fire or acquire()
		if not fire then
			fire = f
			f.roots.Position = point + up*.65
			f.crown.Position = head
			f.roots.Parent = folder
			for _,layer in f.layers do
				layer.Enabled = true
				layer:Emit(if layer.Name == "RisingEmbers" then 12 elseif layer.Name == "Soot" then 1 else 4)
			end
		end
		local pulse = math.sin(age*11+phase)
		f.glow.Enabled = lights < 4
		lights += 1
		if f.glow.Enabled then f.glow.Brightness = 1.65 + .3*pulse end
		-- Keep the root fire and perimeter legible when a hero is under the crown.
		f.blaze.Size = if covered then 2 else 7.8 + .7*pulse
		if f.crown.Position ~= head then f.crown.Position = head end
	end
	return update, release
end

return Grove
