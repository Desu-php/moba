--!strict
-- Run before the first wave in the minion fixture or in an empty lobby.
local scripts = game:GetService("Players").LocalPlayer:WaitForChild("PlayerScripts")
local controllers = scripts:WaitForChild("Client"):WaitForChild("Controllers")
local Flight = require(controllers:WaitForChild("MinionProjectile"))
local Shared = game:GetService("ReplicatedStorage").Shared
local minions = require(Shared.Config.MinionConfig)
local limit = require(Shared.Config.VFXConfig).MaxEffects
local layer = workspace:WaitForChild("LocalMinionProjectiles")
local origin, target = Vector3.new(0,4,0), Vector3.new(0,4,-16)
local travel = minions.ProjectileDuration
local rig = Instance.new("Model")
assert(#layer:GetChildren() == 0, "run before combat begins")
for _,zetsu in {false,true} do
	local name = if zetsu then "RootThorn" else "Kunai"
	local reach = if zetsu then 1.65 else 1.62
	Flight.fly(rig,origin,target,travel,-.01,travel,zetsu)
	assert(#layer:GetChildren() == 0, "premature throw")
	Flight.fly(rig,origin,target,travel,0,travel,zetsu)
	local weapon = layer:FindFirstChild(name) :: Model
	assert(weapon and (weapon:GetPivot().Position-origin).Magnitude < .001, "release at animated hand")
	assert(#weapon:GetChildren() <= 7, "bounded details")
	for _,piece in weapon:GetChildren() do
		assert(piece:IsA("Part") and piece.Anchored and not piece.CanCollide and not piece.CanTouch
			and not piece.CanQuery, "projectile must stay cosmetic")
	end
	Flight.fly(rig,origin+Vector3.xAxis*4,target,travel,travel/2,travel,zetsu)
	local mid = weapon:GetPivot().Position
	assert(mid.Y >= origin.Y and math.abs(mid.X) < .001 and mid.Z < -6 and mid.Z > -8, "wrist recoil moved the release")
	Flight.fly(rig,origin,target,travel,travel-.00001,travel,zetsu)
	local frame = weapon:GetPivot()
	assert((frame.Position + frame.LookVector*reach - target).Magnitude < .01, "tip misses contact")
	Flight.fly(rig,origin,target,travel,travel,travel,zetsu)
	assert(weapon.Parent == nil, "lingering after contact")
	Flight.fly(rig,origin,target,1,.95,travel,zetsu)
	assert(layer:FindFirstChild(name) == weapon, "reuse on second throw")
	Flight.reset(rig)
	Flight.reset(rig)
	Flight.fly(rig,origin,origin,1,.95,travel,zetsu)
	assert(#layer:GetChildren() == 0, "cancel or zero-length throw left a projectile")
end
rig:Destroy()

local crowd: {Model} = {}
for i=1,minions.MaxActiveNPCs do crowd[i] = Instance.new("Model") end
for cycle=1,2 do
	for i,unit in crowd do
		Flight.fly(unit,origin,target,cycle,cycle-travel/2,travel,i%2==0)
	end
	assert(#layer:GetChildren() == limit, "too many or too few simultaneous throws")
	for _,unit in crowd do Flight.reset(unit) end
	assert(#layer:GetChildren() == 0, "pool failed to clear")
end
for _,unit in crowd do unit:Destroy() end
print("[MinionProjectile] PASS both weapons, release, contact, cancellation, reuse and cap")
