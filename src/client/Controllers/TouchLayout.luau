--!strict
-- Centres measured inward from the lower-right corner of the device-safe area.
-- Additional seals fill a second arc without moving the attack button.
local arc = {{135,37},{123,108},{39,135},{207,37},{184,104},{143,166},{77,195}}
local Layout = { Width=262, Height=100, AttackX=52, AttackY=51, AttackSize=82, Size=56 }

function Layout.metrics(w: number,h: number): (number,number)
	local scale = math.min(1.28, math.max(.76,h/444), w/656)
	local left = w*.23
	local right = w-242*scale
	return scale, (left+right)/2
end

function Layout.slot(index: number): (number,number)
	local center = arc[index]
	return center[1], center[2]
end

-- Move by detents relative to the last change. A small reversal must not
-- undo a deliberate choice. At the top edge a held stick keeps scrolling.
function Layout.select(index: number, count: number, travel: number, step: number): (number,number)
	local steps = math.modf(travel/step)
	local nextIndex = 1 + (index-1+steps)%count
	return nextIndex, steps*step
end

return table.freeze(Layout)
