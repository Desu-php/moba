--!strict
local Timing = require(game.ReplicatedStorage.Shared.Abilities.NagatoDefinitions)
local Fighters = require(script.Parent.FighterStateService)
local Cast = {}

function Cast.play(fighter: Fighters.Fighter, started: number, alive: () -> boolean, birth: () -> CFrame,
	visual: BindableEvent, reveal: (CFrame) -> (), cancel: (() -> ())?)
	local source = fighter.character
	local life, round = source:GetAttribute("LifeId"), source:GetAttribute("RoundId")
	source:SetAttribute("SummonGestureAt", started)
	local finish = started + Timing.SummonRecovery
	source:SetAttribute("SummonGestureUntil", finish)
	Fighters.LockCast(fighter, finish)

	local function valid(): boolean
		if alive() and source.Parent and source:GetAttribute("SummonGestureAt") == started
			and source:GetAttribute("LifeId") == life and source:GetAttribute("RoundId") == round
			and fighter.humanoid.Health > 0 and fighter.logic.mode ~= "Stunned"
			and not (fighter.sleep and fighter.sleep.active) then return true end
		if source:GetAttribute("SummonGestureAt") == started then source:SetAttribute("SummonGestureUntil", 0) end
		if cancel then cancel() end
		return false
	end

	task.delay(math.max(0, started + Timing.SummonContact - workspace:GetServerTimeNow()), function()
		if not valid() then return end
		local location = birth()
		local params = RaycastParams.new()
		params.RespectCanCollide = true
		local omit: {Instance} = {source}
		local pets = workspace:FindFirstChild("HeroSummons")
		if pets then table.insert(omit, pets) end
		params.FilterDescendantsInstances = omit
		local hit = workspace:Raycast(location.Position + Vector3.yAxis * 3, -Vector3.yAxis * 40, params)
		visual:Fire({kind="Nagato", id="SummoningSeal", character=source, radius=6, duration=.85,
			position=if hit then hit.Position else location.Position})
		task.delay(.14, function()
			if valid() then reveal(location) end
		end)
	end)
end

return Cast
