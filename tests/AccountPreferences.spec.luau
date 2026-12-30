--!strict
local Preferences = require("../src/shared/Game/AccountPreferences")
local Builds = require("../src/shared/Config/ItemConfig").Builds
local Text = require("../src/client/LocalizationText")
local p = Preferences.new()
local function set(key:string,hero:string,value:any)
	assert(Preferences.apply(p,key,hero,value),key)
	assert(not Preferences.apply(p,key,hero,value),"repeat "..key)
end
set("FavoriteHero","Madara",true)
for hero,builds in Builds do
	for _,build in builds do set("Build",hero,build.Id) end
end
local settings:{[string]:any}={
	Language="auto",ReplayTutorialArena=false,ReplayTutorialSingleLane=true,
	TutorialSingleLane="Completed",TutorialArena="Skipped",
	MeleePriority="Percent",MeleeHeroLockOnly=false,MeleeAutoApproach=false,MeleeForceFollow=false,
	MeleeButtonSize="Small",MeleeButtonHeight="High",MeleeSwipeScale=.75,
}
for key,value in settings do set(key,"",value) end
set("Pin1","Madara","DragonFlames")
set("Pin2","Madara","CellRecovery")
set("Pin1","OrangeNinja","Rasengan")
set("Favorites","Madara",{["2"]={id="GunbaiGuard",group=1},["1"]={id="WoodDragon",group=2}})
set("Favorites","Nagato",{["2"]={id="KyuinShield",group=2}})
local fresh=Preferences.migrate(p)
assert(fresh.favoriteHero=="Madara")
assert(fresh.builds.Madara==p.builds.Madara)
for key,value in settings do assert(fresh.settings[key]==value) end
assert(not Preferences.apply(fresh,"TutorialSingleLane","","Skipped"))
assert(Preferences.apply(fresh,"TutorialArena","","Completed"))
assert(not Preferences.apply(fresh,"TutorialArena","","Bogus"))
assert(not Preferences.apply(fresh,"TutorialClassic","","Completed"))
assert(fresh.loadouts.Madara.Pin1=="DragonFlames")
assert((fresh.loadouts.Nagato.Favorites :: any)["2"].id=="KyuinShield")
assert((fresh.loadouts.Nagato.Favorites :: any)["1"]==nil)
assert(not Preferences.apply(fresh,"Favorites","Madara",p.loadouts.Madara.Favorites))
set("Reset","Madara",true)
assert(not p.loadouts.Madara and p.loadouts.OrangeNinja.Pin1=="Rasengan" and p.builds.Madara==fresh.builds.Madara)
assert(fresh.loadouts.Madara.Pin2=="CellRecovery")
for _,id in Text.languages do
	set("Language","",id)
	local copy=Preferences.migrate(p)
	assert(copy.settings.Language==id and copy.favoriteHero==p.favoriteHero)
	assert(copy.loadouts.OrangeNinja.Pin1=="Rasengan" and copy.settings.MeleeButtonSize=="Small")
	assert(copy.settings.TutorialSingleLane=="Completed" and copy.settings.ReplayTutorialSingleLane==true)
end
set("Language","","auto")
assert(Preferences.migrate({settings={Language="garbage"}}).settings.Language==nil)
assert(Preferences.migrate({settings={}}).settings.Language==nil)
for _,value in {"","zh-HK","en-US","garbage",false,{},100} do
	assert(not Preferences.apply(p,"Language","",value))
end
assert(not Preferences.apply(p,"Language","Neji","ru"))
assert(not Preferences.apply(p,"ReplayTutorialSingleLane","","true"))
assert(not Preferences.apply(p,"ReplayTutorialClassic","",true))
assert(not Preferences.apply(p,"FavoriteHero","Invalid",true))
assert(not Preferences.apply(p,"Build","Unknown","Anything"))
assert(not Preferences.apply(p,"Build","Madara","bad"))
assert(not Preferences.apply(p,"Pin0","Madara","GunbaiGuard"))
assert(not Preferences.apply(p,"Pin8","Madara","GunbaiGuard"))
assert(not Preferences.apply(p,"Pin1","Madara","Rasengan"))
assert(not Preferences.apply(p,"Gold","",100000))
assert(not Preferences.apply(p,"MeleeSwipeScale","",0/0))
assert(not Preferences.apply(p,"MeleePriority","","Furthest"))
assert(not Preferences.apply(p,"MeleeHeroLockOnly","",1))
assert(not Preferences.apply(p,"MeleeHeroLockOnly","Madara",true))
local bad:{any}={
	false, "x", {}, {["1"]={id="Rasengan",group=1}}, {["3"]={id="GunbaiGuard",group=1}},
	{["1"]={id="GunbaiGuard",group=.2}}, {["1"]={id="GunbaiGuard",group=0/0}},
	{["1"]={id="GunbaiGuard",group=1},["2"]={id="GunbaiGuard",group=1}},
}
for _,v in bad do
	assert(not Preferences.apply(p,"Favorites","Madara",v))
	local clean=Preferences.migrate({favoriteHero=v,settings=v,loadouts={Madara={Favorites=v}},builds=v})
	assert(not next(clean.loadouts) and clean.favoriteHero=="")
	Preferences.migrate(v)
end
assert(Preferences.migrate(nil).favoriteHero=="")
print("PASS AccountPreferences: hero, builds, controls, per-mode tutorials, pins, slots, migration, per-hero reset")
