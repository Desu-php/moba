--!strict
local Art = require("../src/server/Services/TowerAppearance")
for _,team in {"Blue","Red"} do
    local previousBeacon = -math.huge
    for tier=1,3 do
        local count: {[string]:number} = {}
        local crests: {[number]:boolean} = {}
        local beaconY = 0
        local crest = if team=="Blue" then "ShinobiSeal" else "CloudCrest"
        Art.describe(team,tier,(tier-1)*2,function(name,color,_,shape,_,y,_,w,h,d,face,_,_,_)
            count[name] = (count[name] or 0)+1
            assert(w>=.05 and h>=.05 and d>=.05 and color:match("^%x%x%x%x%x%x$"),name)
            if name==crest then crests[face]=true end
            if name=="Crystal" then
                assert(shape=="Block" or shape=="Ball")
                beaconY=y
            end
        end)
        assert(count.Plinth==1 and count.Crystal==1 and beaconY>previousBeacon)
        previousBeacon=beaconY
        for i=1,3 do assert(count["RankBand"..i]==(if i<=tier then 1 else nil)) end
        for _,face in {0,90,180,270} do assert(crests[face]) end
        assert(if team=="Blue" then count.GlazedTile and not count.CollarPanel else count.CollarPanel and not count.GlazedTile)
    end
end
print("PASS faction tower geometry for both teams and all three tiers")

