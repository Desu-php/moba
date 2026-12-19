--!strict
-- Source spellbooks A01J (III) and A01N (IV), plus form-specific actions.
local M={Keys={"Q","E","R","T","F","G","C","B","H"}}
local entries:{[string]:{id:string,rank:number,form:number,name:string}}={
 Q={id="SasukeGenjutsu",rank=2,form=0,name="Гендзюцу"},
 E={id="Amaterasu",rank=3,form=0,name="Аматерасу"},
 R={id="Enton",rank=3,form=0,name="Кагутсучи"},
 T={id="Extinguish",rank=3,form=0,name="Потушить"},
 F={id="SusanooRibs",rank=3,form=0,name="Рёбра"},
 G={id="Susanoo",rank=3,form=0,name="Сусаноо"},
 C={id="CompleteSusanoo",rank=4,form=0,name="Сусаноо II"},
 B={id="EntonMagatama",rank=4,form=2,name="Магатама"},
 H={id="SusanooChidori",rank=4,form=3,name="Чидори Сусаноо"},
}
function M.id(key:string):string?
 local e=entries[key]
 return if e then e.id else nil
end
function M.resolve(key:string,rank:number,form:number):string?
 local e=entries[key]
 return if e and rank>=e.rank and form>=e.form then e.id else nil
end
function M.allowed(id:string):boolean
 for _,e in entries do if e.id==id then return true end end
 return false
end
function M.shortName(key:string):string return if entries[key] then entries[key].name else "" end
function M.name(rank:number):string
 return if rank>=4 then "Вечный Мангекё" elseif rank>=3 then "Мангекё" else "Шаринган"
end
function M.icon(rank:number):string return if rank>=4 then "EternalMangekyo" elseif rank>=3 then "Mangekyo" else "Sharingan" end
return M
