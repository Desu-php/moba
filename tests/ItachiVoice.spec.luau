--!strict
local audio=require("../src/client/Controllers/ItachiVoice")
local definitions=require("../src/shared/Abilities/ItachiDefinitions")
assert(audio.uri:match("^rbxassetid://%d+$"))
local unique:{[{number}]:boolean}={}
local ranges:{{number}}={}
for _,id in definitions.Ids do
 if id=="ItachiWater" then continue end -- Separate splash sound.
 local range=assert(audio.regions[id],id)
 assert(range[1]>0 and range[1]<range[2] and range[2]<53.28,id)
 if not unique[range] then table.insert(ranges,range);unique[range]=true end
end
table.sort(ranges,function(a,b) return a[1]<b[1] end)
for i=2,#ranges do assert(ranges[i][1]-ranges[i-1][2]>.1) end
assert(#ranges==18)
assert(audio.regions.ItachiPhoenix~=audio.regions.ItachiJump)
print("PASS Itachi audio regions, boundaries and cast coverage")
