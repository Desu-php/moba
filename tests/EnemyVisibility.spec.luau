--!nonstrict
local V=require("../src/shared/Combat/EnemyVisibility")
local target={EntityKind="Hero"}
function target:GetAttribute(k) return self[k] end
local viewer={NejiEye=true,NejiEyeRank=1}
function viewer:GetAttribute(k) return self[k] end
-- A zero-distance dummy lets the regular Byakugan code perform its range check.
local point=setmetatable({Magnitude=0},{__sub=function(a) return a end})
function viewer:GetPivot() return {Position=point} end
target.GetPivot=viewer.GetPivot
assert(not V.hidden(nil,target))
target.BrushHidden=true
assert(V.hidden(nil,target) and not V.hidden(viewer,target))
for _,key in {"KakashiConcealed","ItachiHidden","ItachiSealed","KakashiBuried","KakashiDimension","NagatoHidden"} do
 target[key]=true
 assert(V.hidden(viewer,target),key)
 target[key]=nil
 assert(not V.hidden(viewer,target),key)
end
target.BrushHidden=nil
target.ItachiHidden=true
target.KakashiConcealed=true
target.ItachiHidden=nil
assert(V.hidden(nil,target))
target.KakashiConcealed=nil
assert(not V.hidden(nil,target))
target.ItachiClone="WaterDecoy"
assert(not V.hidden(nil,target))
print("PASS enemy visibility, overlapping concealment, true sight and decoy")
