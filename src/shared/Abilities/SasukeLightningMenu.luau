--!strict
-- Both mouse and keyboard resolve against the current replicated charge.
local M={Keys={"Q","E","R","T"}}
function M.resolve(key:string,held:boolean):string?
 if key=="Q" then return if held then "ChidoriSenbon" else "Chidori" end
 if key=="E" then return "ChidoriNagashi" end
 if key=="R" then return "ChidoriKatana" end
 if key=="T" and held then return "ChidoriEiso" end
 return nil
end
function M.allowed(id:string):boolean
 for _,held in {false,true} do
  for _,key in M.Keys do if M.resolve(key,held)==id then return true end end
 end
 return false
end
return M
