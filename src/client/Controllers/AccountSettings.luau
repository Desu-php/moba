--!strict
-- Owners keep responding to input while the initial read is pending. Replay
-- only the edited fields on top of a refreshed snapshot, never an entire
-- local profile on top of existing data.
local Preferences = require(game:GetService("ReplicatedStorage").Shared.Game.AccountPreferences)
local Loadout = require(script.Parent.TouchLoadout)
local player = game:GetService("Players").LocalPlayer
local loaded = Instance.new("BindableEvent")
local languagePanel = Instance.new("BindableEvent")
local Settings = {loaded=loaded.Event, languagePanel=languagePanel.Event}

-- Both entry points share the account panel and its input handlers.
function Settings.language()
	languagePanel:Fire(true)
end

function Settings.closeLanguage()
	languagePanel:Fire(false)
end
local current = Preferences.new()
local remote:RemoteEvent?=nil
type Edit = {key:string,hero:string,value:any,sent:boolean}
local edits:{Edit}={}

local function write(key:string,hero:string,value:any)
	local changed=Preferences.apply(current,key,hero,value)
	if remote and changed then remote:FireServer("Preference",key,hero,value) end
	-- Bounded by the number of settings and slots, even during an outage.
	for i=#edits,1,-1 do
		local edit=edits[i]
		if (key=="FavoriteHero" and edit.key==key) or (edit.hero==hero and
			(edit.key==key or (key=="Reset" and edit.key~="Build" and edit.key~="FavoriteHero"))) then
			table.remove(edits,i)
		end
	end
	table.insert(edits,{key=key,hero=hero,value=value,sent=remote~=nil})
end

function Settings.restore(endpoint:RemoteEvent,stored:any)
	if type(stored)~="table" then remote=nil;return end
	local previous=current
	current=Preferences.migrate(stored)
	remote=endpoint
	for _,edit in edits do
		if Preferences.apply(current,edit.key,edit.hero,edit.value) and not edit.sent then
			endpoint:FireServer("Preference",edit.key,edit.hero,edit.value)
		end
		edit.sent=true
	end
	for hero in previous.loadouts do if not current.loadouts[hero] then Loadout.reset(hero) end end
	for hero,layout in current.loadouts do Loadout.restore(hero,layout) end
	for key in previous.settings do if current.settings[key]==nil then player:SetAttribute(key,nil) end end
	for key,value in current.settings do player:SetAttribute(key,value) end
	loaded:Fire()
end

function Settings.set(key:string,value:string|boolean|number)
	player:SetAttribute(key,value)
	write(key,"",value)
end

function Settings.hero():string
	return current.favoriteHero
end

function Settings.remember(hero:string)
	write("FavoriteHero",hero,true)
end

function Settings.build(hero:string):string?
	return current.builds[hero]
end

function Settings.selectBuild(hero:string,id:string)
	write("Build",hero,id)
end

function Settings.assign(hero:string,group:number,id:string,slot:number)
	local key=Loadout.assign(hero,group,id,slot)
	if slot==0 then
		write("Pin"..group,hero,key)
	else
		local pair:{[string]:Loadout.Shortcut}={}
		for index=1,2 do
			local shortcut=Loadout.favorite(hero,index)
			if shortcut then pair[tostring(index)]=shortcut end
		end
		write("Favorites",hero,pair)
	end
end

function Settings.reset(hero:string)
	Loadout.reset(hero)
	write("Reset",hero,true)
end

return Settings
