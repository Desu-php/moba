--!strict
-- Reference space: 1920x1080. Scale with height; never stretch on ultrawide.
local Layout = { ConsoleWidth = 900, ConsoleHeight = 164, TopWidth = 920, TopHeight = 48, DeckHeight=126,
	SkillLeft = 240, InventoryInset = 196, InventoryGap = 14 }
local stride = 75
function Layout.skill(index: number): (number, number, number, number)
	return Layout.SkillLeft+(index-1)*stride,24,72,90
end
-- Locked groups can leave holes. Reserve space through the last visible hotkey.
function Layout.consoleWidth(lastSlot: number): number
	return math.max(Layout.ConsoleWidth,Layout.SkillLeft+lastSlot*stride+Layout.InventoryGap+Layout.InventoryInset)
end
function Layout.itemOffset(index: number): (number,number)
	return -Layout.InventoryInset+((index-1)%3)*62,24+math.floor((index-1)/3)*52
end
function Layout.scale(width: number, height: number, consoleWidth: number?): number
	return math.min(height / 1080, (width - 32) / (consoleWidth or Layout.ConsoleWidth), (width - 240) / Layout.TopWidth)
end
return table.freeze(Layout)
