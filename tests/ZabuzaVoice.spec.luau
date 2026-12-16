--!strict
local audio=require("../src/client/Controllers/ZabuzaVoice")
local definitions=require("../src/shared/Abilities/ZabuzaDefinitions")
assert(audio.uri:match("^rbxassetid://%d+$"))
local ranges:{{number}}={}
for _,id in definitions.Ids do
 local range=assert(audio.regions[id],id)
 assert(range[1]>0 and range[1]<range[2] and range[2]<audio.duration,id)
 table.insert(ranges,range)
end
table.sort(ranges,function(a,b) return a[1]<b[1] end)
for i=2,#ranges do assert(ranges[i][1]-ranges[i-1][2]>.1) end
assert(#ranges==7 and not audio.regions.Splash and not audio.regions.Ambush)
for _,id in {"Demon","Fog"} do assert(not audio.regions[id]) end
print("PASS Zabuza voice regions and one-shot cast coverage")
