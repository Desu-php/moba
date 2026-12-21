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
-- Render visibility must never grant a combat lock. Test both team ID and
-- character identity (which can arrive before the player's team).
target.ItachiClone=nil
target.TeamId="Blue"
for _,key in {"KakashiConcealed","ItachiHidden","ZabuzaHidden","KakashiBuried","NagatoHidden"} do
 target[key]=if key=="ZabuzaHidden" then 471 else true
 local alpha=V.presentation(target,nil,target)
 assert(alpha>0 and alpha<1,key)
 assert(V.presentation(viewer,"Blue",target)==alpha,key)
 assert(V.presentation(viewer,"Red",target)==1,key)
 assert(V.presentation(nil,nil,target)==1,key)
 target.ItachiSealed=true
 assert(V.presentation(target,"Blue",target)==1,key)
 target.ItachiSealed=nil
 assert(V.presentation(target,"Blue",target)==alpha,key)
 target[key]=nil
 assert(V.presentation(viewer,"Red",target)==0,key)
end
target.TeamId=nil
target.ItachiHidden=true
assert(V.presentation(viewer,nil,target)==1)
target.TeamId="Blue"
target.BrushHidden=true
assert(V.presentation(viewer,"Red",target)==1) -- Byakugan sees brush only
target.ItachiHidden=nil
assert(V.presentation(viewer,"Red",target)==0)
viewer.NejiEye=nil
assert(V.presentation(viewer,"Red",target)==1)
assert(V.presentation(viewer,"Blue",target)==0)
target.BrushHidden=nil
target.ObitoRealm="realm"
assert(V.presentation(viewer,"Blue",target)==1)
target.ObitoRealm=nil
assert(V.presentation(viewer,"Blue",target)==0)
viewer.TeamId,viewer.RoundId,target.RoundId="Red",8,8
for _,key in {"KakashiConcealed","ItachiHidden","ZabuzaHidden","BrushHidden"} do
 target[key]=if key=="ZabuzaHidden" then 471 else true
 assert(V.hidden(viewer,target) and V.revealable(target),key)
 target.RevealedTo="Red"
 assert(V.revealed(viewer,target) and not V.hidden(viewer,target))
 assert(V.presentation(viewer,"Red",target)==0)
 assert(V.presentation(nil,nil,target)==1)
 assert(V.presentation(nil,"Red",target)==0)
 assert(V.presentation(target,"Blue",target)==(if key=="BrushHidden" then 0 else .52))
 target.RoundId=9
 assert(V.hidden(viewer,target) and V.presentation(viewer,"Red",target)==1)
 target.RoundId=8
 for _,hard in {"ItachiSealed","KakashiBuried","KakashiDimension","NagatoHidden","ObitoRealm","ObitoPhase"} do
  target[hard]=true
  assert(not V.revealable(target) and V.hidden(viewer,target) and V.presentation(viewer,"Red",target)==1,hard)
  target[hard]=nil
 end
 target.RevealedTo=nil
 assert(V.hidden(viewer,target))
 target[key]=nil
end
print("PASS enemy visibility, overlapping concealment, defense sight and decoy")
