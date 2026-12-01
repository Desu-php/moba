--!strict
local Players = game:GetService("Players")
local Sight = {}

-- Use the same team sight rule for the map marker and the server-side strike.
function Sight.canSpot(observer: Model, target: Model): boolean
	local team = observer:GetAttribute("TeamId")
	local humanoid = target:FindFirstChildOfClass("Humanoid")
	if not team or not humanoid or humanoid.Health <= 0 or target:GetAttribute("RoundId") ~= observer:GetAttribute("RoundId")
		or target:GetAttribute("ObitoDimension") or target:GetAttribute("ObitoPhase") or target:GetAttribute("KakashiConcealed")
		or target:GetAttribute("NagatoHidden") or target:GetAttribute("KakashiBuried") then return false end
	local to = target:GetPivot().Position + Vector3.yAxis
	local function sees(ally: Model?): boolean
		local h = if ally then ally:FindFirstChildOfClass("Humanoid") else nil
		if not ally or not h or h.Health <= 0 or ally:GetAttribute("TeamId") ~= team
			or ally:GetAttribute("ObitoDimension") or ally:GetAttribute("KakashiDimension") then return false end
		local from = ally:GetPivot().Position + Vector3.yAxis
		if (from-to).Magnitude > 85 then return false end
		local ray = RaycastParams.new()
		ray.FilterDescendantsInstances = {ally, target}
		ray.RespectCanCollide = true
		return workspace:Raycast(from, to-from, ray) == nil
	end
	for _, player in Players:GetPlayers() do
		if sees(player.Character) then return true end
	end
	local npcs = workspace:FindFirstChild("NPCs")
	local map = workspace:FindFirstChild("Map")
	for _, folder in {if npcs then npcs:FindFirstChild("SurvivalMinions") else nil, if map then map:FindFirstChild("Towers") else nil} do
		if not folder then continue end
		for _, unit in folder:GetChildren() do
			if unit:IsA("Model") and sees(unit) then return true end
		end
	end
	return false
end
return Sight
