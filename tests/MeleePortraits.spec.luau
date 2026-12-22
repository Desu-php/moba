--!strict
local Portraits = require("../src/client/Controllers/MeleePortraits")
local Layout = require("../src/client/Controllers/TouchLayout")
local HUD = require("../src/client/Controllers/HUDLayout")
local Map = require("../src/client/Controllers/TacticalMapRules")
local slots: {[number]: string} = {}
Portraits.assign(slots, {"A", "B", "C"})
Portraits.assign(slots, {"C", "A", "B"})
assert(slots[1] == "A" and slots[2] == "B" and slots[3] == "C", "target order must remain stable")
Portraits.assign(slots, {"C", "A"})
assert(slots[1] == "A" and slots[2] == nil and slots[3] == "C", "loss of vision must clear only the hidden enemy")
Portraits.assign(slots, {"E", "F", "A", "C", "D", "E", "G"})
assert(slots[1] == "A" and slots[2] == "E" and slots[3] == "C" and slots[4] == "F" and slots[5] == "D")
assert(slots[6] == nil, "limit portrait pool to one enemy team")
Portraits.assign(slots, {})
assert(next(slots) == nil, "no references to enemies outside view")
local screens = {
	{568,320},{640,360},{667,375},{705,338},{730,354},{750,381},{812,375},{852,393},
	{932,430},{820,720},{900,720},{1024,768},{1180,820},{1366,1024},{390,844},
}
for _, screen in screens do
	local w, h = screen[1], screen[2]
	local s = Layout.metrics(w,h)
	local size, pitch, bottom = Portraits.metrics(w, h, s)
	assert(size >= 42 and pitch > size and h-bottom-size >= 76, "portrait overlaps a neighbor, shop or clock")
	assert(8+4*pitch+size <= w, "fifth target must remain on the screen")
	for index = 1, 9 do
		local _, y = Layout.mobileSlot(index)
		assert((y+Layout.Size/2)*s <= bottom, "portrait overlaps a skill hit box")
		if index > 7 then continue end
		for count = 1, 10 do
			for marker = 1, count do
				local _, dy, diameter = HUD.bookMarker(marker,count,Layout.DiscSize)
				assert((y - dy + diameter/2 + 1)*s <= bottom, "portrait overlaps a book marker")
			end
		end
	end
	assert((math.max(Layout.SiegeY,Layout.FarmY)+Layout.Size/2)*s <= bottom)
end
assert(Portraits.metrics(0,0,0) == 0)
local hp, maxHP, ratio = Portraits.health(979.12,1000)
assert(hp == 979 and maxHP == 1000 and math.abs(ratio-.97912) < 1e-6)
assert(Portraits.health(.08,500) == 1, "a living unit never reads as zero HP")
assert(Portraits.health(0,0) == 0)
assert(Portraits.health(201,200) == 200, "replication can update max HP after current HP")
assert(Portraits.CardHeight >= 42, "unlock needs a thumb-sized target")
table.insert(screens, {512,302})
table.insert(screens, {544,312})
for _,screen in screens do
	local w,h = screen[1],screen[2]
	local scale = Layout.metrics(w,h)
	local size,pitch,bottom = Portraits.metrics(w,h,scale)
	local map = Map.size(w,h,true)
	for side = 1,5 do
		local strip = HUD.matchStrip(w,h,true,side)
		local x,y,width = Portraits.cardMetrics(w,h,strip.y+strip.height,map,size,pitch,bottom)
		assert(width >= 134 and y > strip.y+strip.height, "card covers the score or lacks room")
		assert(x > map+6 and x+width < w-120, "card covers minimap or quick buy")
		local edge = y + Portraits.CardHeight
		assert(edge < h)
		assert(size == 0 or edge < h-bottom-size or x+width < w-8-size-4*pitch, "unlock covers a portrait")
		for i = 1,9 do
			local dx,dy = Layout.mobileSlot(i)
			assert(edge < h-(dy+Layout.Size/2)*scale or x+width < w-(dx+Layout.Size/2)*scale, "unlock overlaps a skill")
		end
	end
end
print("PASS Melee portraits", #screens, "screen sizes, locked target, HP and stable slots")
