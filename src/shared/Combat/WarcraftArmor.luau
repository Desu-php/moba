--!strict
-- Warcraft III 1.26 MiscGame DefenseArmor=.06; no map override.
local A={}
function A.mitigate(amount:number,armor:number):number
 return if armor>=0 then amount/(1+.06*armor) else amount*(2-.94^(-armor))
end
return table.freeze(A)
