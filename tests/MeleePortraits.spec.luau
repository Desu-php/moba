--!strict
local Portraits = require("../src/client/Controllers/MeleePortraits")
local Layout = require("../src/client/Controllers/TouchLayout")
local HUD = require("../src/client/Controllers/HUDLayout")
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
print("PASS Melee portraits", #screens, "screen sizes and stable slots")
