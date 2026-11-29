--!strict
local M={Keys={"Q","E","R"}}
function M.resolve(key:string,readyAt:number,untilAt:number,now:number):string?
 if key=="Q" then return "SasukeFireball" end
 if key=="E" then return "PhoenixFlowers" end
 if key=="R" then return if untilAt>now and now>=readyAt then "Kirin" else "KirinPrepare" end
 return nil
end
function M.allowed(id:string):boolean
 return id=="SasukeFireball" or id=="PhoenixFlowers" or id=="KirinPrepare" or id=="Kirin"
end
return M
