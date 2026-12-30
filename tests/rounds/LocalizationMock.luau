--!nocheck
-- Two independent client VMs. Run the actual module with a deferred translator,
-- streamed signs and the same LocalPlayer attributes that AccountSettings writes.
local function signal()
	local callbacks={}
	local event={}
	function event:Connect(callback)
		callbacks[callback]=true
		return {Disconnect=function() callbacks[callback]=nil end}
	end
	function event:Once(callback)
		local connection
		connection=self:Connect(function(...)
			connection:Disconnect()
			callback(...)
		end)
		return connection
	end
	function event:Fire(...)
		for callback in callbacks do callback(...) end
	end
	function event:empty() return not next(callbacks) end
	return event
end
local function target(kind)
	local item={Text="",TextDirection="Auto",Destroying=signal(),changed={}}
	function item:IsA(name) return name==kind end
	function item:GetAttribute(key) return self[key] end
	function item:GetAttributeChangedSignal(key)
		if not self.changed[key] then self.changed[key]=signal() end
		return self.changed[key]
	end
	item.GetPropertyChangedSignal=item.GetAttributeChangedSignal
	function item:set(key,value)
		self[key]=value
		self:GetAttributeChangedSignal(key):Fire()
	end
	return item
end
local function client(id,preselected,failure)
	local run
	local task={spawn=function(fn) run=fn end}
	local player=target("Player")
	player.LocaleId,player.Language=id,preselected
	local translator=target("Translator")
	translator.LocaleId="ja-JP"
	local added,removed=signal(),signal()
	local sign=target("TextLabel")
	sign.Caption="Арена"
	local game={
		Players={LocalPlayer=player},
		LocalizationService={RobloxLocaleId="de-DE",GetTranslatorForPlayerAsync=function()
			if failure then error("timeout") end
			return translator
		end},
		CollectionService={
			GetInstanceAddedSignal=function() return added end,
			GetInstanceRemovedSignal=function() return removed end,
			GetTagged=function() return {sign} end,
		},
	}
	function game:GetService(name) return assert(self[name]) end
	local Enum={TextDirection={Auto="Auto",RightToLeft="RTL"}}
	local Instance={new=function(name)
		assert(name=="BindableEvent")
		local event=signal()
		return {Event=event,Fire=function(_,...) event:Fire(...) end}
	end}
	local localization=(function()
-- LOAD Localization
	end)()
	return localization,player,translator,run,sign,added,removed
end
local first,a,translator,respond,sign,added,removed=client("ru-RU")
local second,b,_,fail=client("","es",true)
local title,other=target("TextLabel"),target("TextButton")
local search=target("TextBox")
search.Text="Профиль"
local name=target("TextButton")
local literal="Алиса 50% {player}"
first.set(name,"{player}",literal)
first.set(title,"Профиль")
first.set(search,"Язык")
second.set(other,"Профиль")
local changes=0
first.Changed:Connect(function() changes+=1 end)
assert(title.Text=="Профиль" and other.Text=="Perfil" and sign.Text=="Арена")
a:set("Language","en")
respond()
fail()
assert(changes==1 and title.Text=="Profile" and other.Text=="Perfil" and search.PlaceholderText=="Language")
assert(search.Text=="Профиль" and name.Text==literal and first.source(title)=="Профиль")
translator:set("LocaleId","zh-TW")
assert(title.Text=="Profile" and sign.Text=="Arena")
a:set("Language","auto")
assert(title.Text~="Profile" and changes==2 and sign.Text==first.text("Арена"))
translator:set("LocaleId","xx-XX")
assert(title.Text=="Profile")
b:set("Language","auto")
assert(other.Text=="Profil")
b:set("LocaleId","ru")
assert(other.Text=="Профиль" and title.Text=="Profile")
local clock=target("TextLabel")
first.set(clock,"Обновление через 01:02:03")
local roster=target("TextLabel")
first.set(roster,"ВЫБРАЛИ ГЕРОЯ  2 / 4")
local times={}
for _,locale in first.languages do
	local before=os.clock()
	a:set("Language",locale)
	table.insert(times,(os.clock()-before)*1000)
	assert(name.Text==literal and search.Text=="Профиль" and clock.Text:find("01:02:03",1,true))
	assert((clock.TextDirection=="RTL")==(locale=="ar"))
	assert(roster.Text:find("2.+4") and title.Text==first.text("Профиль"))
	if locale=="ar" then assert(roster.Text:find("\u{2066}2 / 4\u{2069}",1,true)) end
	assert(other.Text=="Профиль" and title.AutoLocalize==false)
end
removed:Fire(sign)
local old=sign.Text
sign:set("Caption","Долина")
a:set("Language","ru")
assert(sign.Text==old and sign.Destroying:empty())
added:Fire(sign)
assert(sign.Text=="Долина")
title.Destroying:Fire()
a:set("Language","en")
assert(title.Text=="Профиль" and title.Destroying:empty() and sign.Text=="Valley")
local released={}
for cycle=1,10 do
	for _=1,100 do
		local item=target("TextLabel")
		first.set(item,"Долина")
		first.set(item,"Профиль")
		item.Destroying:Fire()
		assert(item.Destroying:empty())
		table.insert(released,item)
	end
	a:set("Language",if cycle%2==0 then "en" else "ru")
end
for index,item in released do
	assert(item.Text==(if math.ceil(index/100)%2==1 then "Profile" else "Профиль"))
end
table.sort(times)
print("PASS 18 live locales, two client contexts, delayed translator, fallback, signs, RTL, input and 1000 destroyed labels",
	"CLI ms/switch p50",times[9],"max",times[#times])
