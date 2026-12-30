--!strict
-- The same modal transition interrupts input even when both edges happen
-- between simulation frames. Subscribers live for the mounted controller.
local Overlay = {}
local keys = {"StatsOpen","ShopOpen","HeroSelectionOpen","DeveloperConsoleOpen","Spectating"}

function Overlay.blocked(player: Player): boolean
	for _,key in keys do
		if player:GetAttribute(key) == true then return true end
	end
	return false
end

function Overlay.watch(player: Player, interrupt: () -> ())
	for _,key in keys do
		player:GetAttributeChangedSignal(key):Connect(interrupt)
	end
end

return Overlay
