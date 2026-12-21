--!strict
-- The fan's local origin is the grip. The baked surface has a nonzero
-- bounding-box centre, while the primitive version starts at the grip itself.
local Motion = {}
Motion.rest = CFrame.new(1.09, 1.576, 1.585) * CFrame.Angles(0, 0, math.rad(153))
Motion.held = CFrame.new(0, 0, -.49) * CFrame.Angles(-math.pi/2, 0, 0)

function Motion.update(_model: Model, rig: Model, _now: number, key: string)
	local folder = rig:FindFirstChild("HeroAppearance")
	local fan = folder and folder:FindFirstChild("Gunbai")
	if not fan then return end
	local moving = key == "GunbaiGuard" or key == "HeavyPunch" or key:match("^Punch%d$") ~= nil
	local mount = rig:FindFirstChild(if moving then "RightHand" else "UpperTorso")
	local weld = fan:FindFirstChild("FormVisualWeld")
	if not mount or not mount:IsA("BasePart") or not weld or not weld:IsA("Weld") or weld.Part0 == mount then return end
	weld.Part0 = mount
	weld.C0 = if moving then Motion.held * (fan:GetAttribute("GripOffset") :: CFrame) else fan:GetAttribute("CosmeticOffset") :: CFrame
end

return Motion
