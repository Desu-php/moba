--!strict
local Loadout=require("../src/client/Controllers/TouchLoadout")
local Learning=require("../src/shared/Abilities/HeroAbilityProgression")
local Madara=require("../src/shared/Abilities/MadaraDefinitions")

local function choices(ids:{string}):{Loadout.Choice}
	local result:{Loadout.Choice}={}
	for _,id in ids do table.insert(result,{id=id}) end
	return result
end
local level=1
local function learned(id:string):boolean
	return Learning.unlocked("Madara",id,level)
end
local function pick(group:number,form:number?):string?
	local list=choices(Madara.Groups[group].ids)
	local index=Loadout.primary("Madara",group,list,form or 0,learned)
	return if index then list[index].id else nil
end
local function favorite(slot:number):string?
	local shortcut=Loadout.favorite("Madara",slot)
	if shortcut and learned(shortcut.id) then
		assert(table.find(Madara.Groups[shortcut.group].ids,shortcut.id))
		return shortcut.id
	end
	return nil
end
assert(pick(1)=="DragonFlames" and not favorite(1) and not pick(4))
level=3
assert(favorite(1)=="GunbaiGuard" and pick(1)=="DragonFlames")
level=8
assert(pick(1)=="GreatFireFront" and pick(4)=="MadaraIllusion")
level=10
assert(pick(2)=="ForestAdvance")
level=15
assert(pick(4)=="MadaraSusanoo" and pick(4,1)=="MadaraSusanoo" and pick(4,2)=="SwordWaves")
level=20
assert(pick(4,3)=="SwordCleave" and pick(2)=="WoodDragon")
level=22
assert(pick(5)=="LimboBind" and not favorite(2))
level=26
assert(favorite(2)=="TengaiShinsei")
Loadout.assign("Madara",4,"MadaraIllusion",0)
assert(pick(4)=="MadaraIllusion" and pick(4,2)=="MadaraIllusion")
Loadout.assign("Madara",1,"DragonFlames",0)
Loadout.assign("Madara",5,"TengaiShinsei",1)
assert(favorite(1)=="TengaiShinsei" and favorite(2)=="GunbaiGuard")
Loadout.assign("Madara",2,"CellRecovery",2)
assert(favorite(2)=="CellRecovery" and pick(2)=="WoodDragon")
assert(not Loadout.favorite("Nagato",1))
Loadout.assign("Nagato",2,"KyuinShield",1)
Loadout.reset("Madara")
assert(favorite(1)=="GunbaiGuard" and favorite(2)=="TengaiShinsei" and pick(1)=="GreatFireFront")
assert(Loadout.favorite("Nagato",1))
assert(Loadout.find("Madara",choices({"KyuinCancel"}),"KyuinShield")==1)
assert(Loadout.find("Madara",choices({"ReceiverThrow"}),"ReceiverStance")==1)
assert(Loadout.find("Nagato",choices({"KyuinCancel","KyuinShield"}),"KyuinShield")==2)
assert(Loadout.find("Obito",choices({"ObitoTravel"}),"ObitoDimension")==1)
assert(Loadout.find("Sasuke",choices({"Kirin"}),"KirinPrepare")==1)
assert(Loadout.find("Sasuke",choices({"ChidoriSenbon"}),"Chidori")==1)
assert(Loadout.find("OrangeNinja",choices({"PlanetaryRasenganAim"}),"PlanetaryRasengan")==1)
assert(not Loadout.find("OrangeNinja",choices({"KCM"}),"KuramaBomb"))
print("PASS TouchLoadout progression, forms, two favorites, hero isolation and charge aliases")
