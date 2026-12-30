--!strict
-- Only UI choices. No shortcut unlocks a technique or carries combat state.
local Heroes = require("../Config/HeroConfig").Heroes
local Builds = require("../Config/ItemConfig").Builds
local Learning = require("../Abilities/HeroAbilityProgression")
type Primitive = string | number | boolean
type Favorite = {id:string,group:number}
type Favorites = {[string]:Favorite}
export type Loadout = {[string]:string | Favorites}
export type Preferences = {
	favoriteHero:string,
	builds:{[string]:string},
	settings:{[string]:Primitive},
	loadouts:{[string]:Loadout},
}
local choices:{[string]:{Primitive}} = {
	Language={"auto","ru","en","es","pt","fr","de","it","pl","tr","id","vi","th","ja","ko","zh-cn","zh-tw","ar","hi"},
	ReplayTutorialArena={false,true},
	ReplayTutorialSingleLane={false,true},
	TutorialSingleLane={"Skipped","Completed"},
	TutorialArena={"Skipped","Completed"},
	MeleePriority={"Closest","Percent","Health"},
	MeleeHeroLockOnly={false,true},
	MeleeAutoApproach={true,false},
	MeleeForceFollow={false,true},
	MeleeButtonSize={"Small","Standard","Large"},
	MeleeButtonHeight={"Low","Middle","High"},
	MeleeSwipeScale={1.25,1,.75},
}
local Preferences = {}

function Preferences.new():Preferences
	return {favoriteHero="",builds={},settings={},loadouts={}}
end

local function technique(hero:string,id:any):boolean
	return type(id)=="string" and #id<=64 and Learning.levelFor(hero,id)~=nil
end

-- A single atomic pair preserves swaps. String keys also preserve an empty first slot.
local function favorites(hero:string,value:any):Favorites?
	if type(value)~="table" then return nil end
	local pair:Favorites={}
	for slot,entry in value do
		if (slot~="1" and slot~="2") or type(entry)~="table" then return nil end
		local id,group=entry.id,entry.group
		if not technique(hero,id) or type(group)~="number" or group%1~=0 or group<1 or group>7 then return nil end
		pair[slot]={id=id,group=group}
	end
	local first,second=pair["1"],pair["2"]
	if not next(pair) or (first and second and first.id==second.id) then return nil end
	return pair
end

local function same(a:Favorites,b:Favorites):boolean
	for _,slot in {"1","2"} do
		local left,right=a[slot],b[slot]
		if left~=right and (not left or not right or left.id~=right.id or left.group~=right.group) then return false end
	end
	return true
end

function Preferences.apply(p:Preferences,key:string,hero:string,value:any):boolean
	if type(key)~="string" or #key>24 or type(hero)~="string" or #hero>32 then return false end
	if hero=="" then
		local options=choices[key]
		if not options or not table.find(options,value) or p.settings[key]==value then return false end
		-- Dismissing a replay does not erase a previous completion.
		if value=="Skipped" and p.settings[key]=="Completed" then return false end
		p.settings[key]=value
		return true
	end
	if not Heroes[hero] then return false end
	if key=="FavoriteHero" then
		if value~=true or p.favoriteHero==hero then return false end
		p.favoriteHero=hero
	elseif key=="Build" then
		local builds=Builds[hero]
		if not builds or type(value)~="string" or p.builds[hero]==value then return false end
		for _,build in builds do
			if build.Id==value then p.builds[hero]=build.Id;return true end
		end
		return false
	elseif key=="Reset" then
		if value~=true or not p.loadouts[hero] then return false end
		p.loadouts[hero]=nil
	else
		local layout:Loadout=p.loadouts[hero] or {}
		if key=="Favorites" then
			local pair=favorites(hero,value)
			local old=layout[key]
			if not pair or (type(old)=="table" and same(old,pair)) then return false end
			layout[key]=pair
		elseif key:match("^Pin[1-7]$") and technique(hero,value) and layout[key]~=value then
			layout[key]=value
		else
			return false
		end
		p.loadouts[hero]=layout
	end
	return true
end

-- Walk the known keys, not arbitrary tables or incoming aliases. Revalidate
-- saved IDs against the current roster before returning anything to a client.
function Preferences.migrate(stored:any):Preferences
	local p=Preferences.new()
	if type(stored)~="table" then return p end
	Preferences.apply(p,"FavoriteHero",stored.favoriteHero,true)
	if type(stored.settings)=="table" then
		for key in choices do Preferences.apply(p,key,"",stored.settings[key]) end
	end
	for hero in Heroes do
		if type(stored.builds)=="table" then Preferences.apply(p,"Build",hero,stored.builds[hero]) end
		local layout=if type(stored.loadouts)=="table" then stored.loadouts[hero] else nil
		if type(layout)=="table" then
			for i=1,7 do Preferences.apply(p,"Pin"..i,hero,layout["Pin"..i]) end
			Preferences.apply(p,"Favorites",hero,layout.Favorites)
		end
	end
	return p
end

return table.freeze(Preferences)
