--!strict
-- The current no-Rinnegan adaptation of the complete form's own command card.
local K={}
K.Slots={
 [1]={id="SusanooChidori",name="Чидори Сусаноо",line="SasukeEyes",hint="1 — зарядить Чидори Сусаноо. Первое попадание ЛКМ расходует заряд: 400 + 2 × ловкость, паралич 3 с."},
 [2]={id="KirinPrepare",name="Кирин",line="SasukeFire",hint="2 — подготовить грозу; после подготовки 2 и ЛКМ — применить Кирин в области. Сохраняются ранг огня, стоимость и перезарядка."},
 [3]={id="Enton",name="Стрела Энтона",line="SasukeEyes",hint="3 и ЛКМ — стрела Кагутсучи: 300 + 3 × ловкость, оглушение на 1 с, перенос противника и чёрное пламя. Общая перезарядка 80 с с магатамой."},
 [4]={id="EntonMagatama",name="Магатама",line="SasukeEyes",hint="4 и ЛКМ — восемь магатам чёрного пламени веером. Поджигают цели и оставляют очаги. Общая перезарядка 80 с со стрелой Энтона."},
 [5]={id="SusanooEnd",name="Завершить форму",line="SasukeEyes",hint="5 — снять завершённое Сусаноо и вернуть обычные способности Саске. Перезарядки сохраняются."},
} :: {[number]:{id:string,name:string,line:string,hint:string,quick:boolean?}}
function K.allowed(id:string):boolean
 return id=="SusanooChidori" or id=="KirinPrepare" or id=="Kirin" or id=="Enton" or id=="EntonMagatama" or id=="SusanooEnd"
end
return K
