--!strict
-- A0KP (ANcl Cost1=0), A0KQ Iatt=80, A0KR Idef=10.
local R={Mana=0,Cooldown=600,Attack=80,Armor=10}
function R.request(request:number,last:number,active:boolean,already:boolean,pairCount:number,busy:boolean):(boolean,string)
 if request~=request or request%1~=0 or request<=0 or request==math.huge then return false,"Malformed" end
 if request<=last then return false,"Replay" end
 if not active then return false,"Form" end
 if already then return false,"Cooldown" end
 if busy then return false,"Busy" end
 if pairCount~=2 then return false,"Pair" end
 return true,"Accepted"
end
return table.freeze(R)
