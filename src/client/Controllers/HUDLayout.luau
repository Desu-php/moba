--!strict
-- Design units at 1080p. Keep the two side panels balanced about the skill row.
local Layout = {
	DeckHeight = 90, DeckStep = 60, DeckGap = 10,
	ConsoleWidth = 516, ConsoleHeight = 116, FoxHeight = 131,
	SkillLeft = 156, SkillSize = 56, SkillStep = 66,
	InventoryInset = 144, InventoryGap = 12,
	ItemSize = 36, ForestHeight = 164,
}
function Layout.consoleWidth(count: number): number
	local row = count * Layout.SkillStep - (Layout.SkillStep - Layout.SkillSize)
	return math.max(Layout.ConsoleWidth, Layout.SkillLeft + row + Layout.InventoryGap + Layout.InventoryInset)
end

-- Index is the position among visible skills. Locked slots never reserve a gap
-- or change a shortcut, even if a form temporarily hides a skill in the middle.
function Layout.skill(index: number, count: number): (number, number, number, number)
	local center = Layout.consoleWidth(count)/2 + (index - (count+1)/2) * Layout.SkillStep
	return center - Layout.SkillSize/2, 3, Layout.SkillSize, Layout.SkillSize
end
-- Clockwise in deck order. Short books sit on the upper left. Longer ones
-- wrap around both sides, leaving the bottom free for the key or rank.
function Layout.bookMarker(index: number, count: number, diameter: number): (number, number, number)
	local radius = math.min(24.5, diameter/2+1.5)
	local step = if count <= 3 then 43 elseif count == 4 then 40 else 250/(count-1)
	local start = if count <= 3 then 224-(count-1)*step/2 elseif count == 4 then 146 else 145
	local angle = math.rad(start+(index-1)*step)
	local size = math.min(15, math.floor(2*radius*math.sin(math.rad(step/2))-2))
	return radius*math.cos(angle), radius*math.sin(angle), size
end
-- A single row keeps keys stable while the player aims. Short books reserve
-- just enough width for the heading, long books grow equally on both sides.
function Layout.bookWidth(count: number, titleLength: number): number
	return math.max(count*Layout.DeckStep+14, math.clamp(42+titleLength*8,136,336))
end
function Layout.bookSlot(index: number, count: number, width: number): (number,number)
	return (width-count*Layout.DeckStep)/2+(index-1)*Layout.DeckStep, 20
end
function Layout.itemOffset(index: number): (number,number)
	return -Layout.InventoryInset + 11 + ((index-1)%3)*41, 7 + math.floor((index-1)/3)*40
end
-- Portraits grow outwards from the clock. Keep the score legible in a full
-- match, moving below the Roblox menu and wallet only on very narrow screens.
function Layout.matchStrip(width: number, height: number, touch: boolean, sideCount: number)
	local h = if touch then math.clamp(math.round(height/20),24,30) else math.clamp(math.round(height/32),28,48)
	local score = math.min(h+2,math.max(24,math.floor(width/16)))
	local center = 4*score -- one score on either side of a double-width clock
	local left = 180
	local right = if touch then 166 elseif width < 850 then 120 else 172
	local y = 4
	if width-left-right < center+2*sideCount*18 then
		left, right, y = 4, 120, 56 -- leave the quick-buy cards on the right
	end
	local step = math.clamp(math.floor((width-left-right-center)/math.max(1,2*sideCount)),3,h+2)
	local span = center+2*step*sideCount
	local x = math.clamp(math.floor((width-span)/2),left,math.max(left,width-span-right))
	return {x=x,y=y,width=span,height=h,step=step,score=score}
end
function Layout.panelScale(width: number, height: number, panelWidth: number): number
	-- Small screens keep a readable key label and space on either side for buffs.
	return math.max(.1, math.min(.32 + height/1588, height/924, (width-24)/(panelWidth+238)))
end
return table.freeze(Layout)
