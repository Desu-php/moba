--!strict
-- A binding points to a technique, never to
-- the current index of a leaf (forms and charges can rebuild the branch).
local Loadout = {}
export type Choice = {id:string,quick:string?,command:string?}
export type Shortcut = {group:number,id:string}
type Setup = {pins:{[number]:string}, favorites:{[number]:Shortcut}}
local profiles:{[string]:Setup} = {}
local madara:{[number]:string} = {
	[1]="GreatFireFront", [2]="WoodDragon", [4]="MadaraSusanoo", [5]="LimboBind",
}
local function profile(hero:string):Setup
	if profiles[hero] then return profiles[hero] end
	local saved:Setup={pins={},favorites={}}
	if hero=="Madara" then
		saved.favorites[1]={group=1,id="GunbaiGuard"}
		saved.favorites[2]={group=5,id="TengaiShinsei"}
	end
	profiles[hero]=saved
	return saved
end

-- Only follow an explicit continuation of the same action. In particular
-- a cooldown, silence or missing chakra must never choose a different cast.
local function canonical(hero:string,id:string):string
	if hero=="Madara" then
		if id=="KyuinCancel" then return "KyuinShield" end
		if id=="ReceiverThrow" then return "ReceiverStance" end
	elseif hero=="Sasuke" then
		if id=="Kirin" then return "KirinPrepare" end
		if id=="ChidoriSenbon" then return "Chidori" end
	elseif hero=="OrangeNinja" then
		if id=="KcmCancel" then return "KCM" end
		if id=="PlanetaryRasenganAim" then return "PlanetaryRasengan" end
	elseif hero=="Obito" and id=="ObitoTravel" then return "ObitoDimension" end
	return id
end

function Loadout.find(hero:string,list:{Choice},id:string):number?
	local key=canonical(hero,id)
	for i,choice in list do
		if canonical(hero,choice.id)==key then return i end
	end
	return nil
end

function Loadout.primary(hero:string,group:number,list:{Choice},form:number,learned:(string)->boolean):number?
	local pin=profile(hero).pins[group]
	local id=pin or (if hero=="Madara" then madara[group] else nil)
	if id then
		if hero=="Madara" and (id=="MadaraSusanoo" or id=="PerfectSusanoo") then
			if form==3 then id="SwordCleave"
			elseif form==2 and id=="MadaraSusanoo" then id="SwordWaves" end
		end
		local index=Loadout.find(hero,list,id)
		if index and learned(list[index].id) then return index end
	end
	-- Until the preset is learned keep the first learned technique,
	-- including during its cooldown. The tree stays in authored order.
	for i,choice in list do
		if learned(choice.id) then return i end
	end
	return nil
end

function Loadout.favorite(hero:string,slot:number):Shortcut?
	return profile(hero).favorites[slot]
end

function Loadout.assign(hero:string,group:number,id:string,slot:number)
	local saved=profile(hero)
	local key=canonical(hero,id)
	if slot==0 then
		saved.pins[group]=key
	elseif slot==1 or slot==2 then
		local other=3-slot
		local current=saved.favorites[other]
		if current and current.id==key then saved.favorites[other]=saved.favorites[slot] end
		saved.favorites[slot]={group=group,id=key}
	end
	return key
end

-- Called with a validated profile after merging pending local input.
function Loadout.restore(hero:string,layout:any)
	profiles[hero]=nil
	local saved=profile(hero)
	for group=1,7 do saved.pins[group]=layout["Pin"..group] end
	if layout.Favorites then
		for slot=1,2 do saved.favorites[slot]=layout.Favorites[tostring(slot)] end
	end
end

function Loadout.reset(hero:string)
	profiles[hero]=nil
end
return table.freeze(Loadout)
