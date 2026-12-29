--!strict
local I18n = require(script.Parent.Parent.Localization)
-- Use the current book's resolver for quick casts too, including live changes
-- to a charge, command or form. No shortcut owns its own cooldown or cast.
local player=game:GetService("Players").LocalPlayer
local Shared=game:GetService("ReplicatedStorage").Shared
local Config=require(Shared.Config.AbilityConfig)
local Progression=require(Shared.Abilities.HeroAbilityProgression)
local Controller=require(script.Parent.AbilityController)
local Cooldown=require(script.Parent.CooldownOverlay)
local Editor=require(script.Parent.TouchBookEditor)
local Icons=require(script.Parent.HUDIcons)
local Loadout=require(script.Parent.TouchLoadout)
local Settings=require(script.Parent.AccountSettings)
local Skills=require(script.Parent.TouchSkills)
local View=require(script.Parent.MobaHUDView)
local Bar={}

function Bar.mount(panel:Frame,stats:Frame)
	local roots:{TextButton}={}
	for _,b in panel:GetChildren() do
		if b:IsA("TextButton") and b:GetAttribute("SkillIndex") and Skills.binding(b) then
			table.insert(roots,b)
		end
	end
	local function root(group:number):TextButton?
		for _,b in roots do
			if b.Visible and b:GetAttribute("SkillIndex")==group then return b end
		end
		return nil
	end
	local function hero():string
		return tostring(player:GetAttribute("HeroId"))
	end
	local function favorite(slot:number):(Loadout.Choice?,TextButton?)
		local owner=hero()
		local shortcut=Loadout.favorite(owner,slot)
		if not shortcut then return nil,nil end
		local button=root(shortcut.group)
		local binding=if button then Skills.binding(button) else nil
		if not binding then return nil,nil end
		local choices,book=binding.resolve()
		if not book then return nil,nil end
		local index=Loadout.find(owner,choices,shortcut.id)
		if not index or not Controller.IsUnlocked(choices[index].id) then return nil,nil end
		return choices[index],button
	end
	local shortcuts:{TextButton}={}
	for slot=1,2 do
		local b=View.skill(panel,"Favorite"..slot,7+slot)
		shortcuts[slot]=b
		local function resolve():({Loadout.Choice},boolean)
			local choice=favorite(slot)
			if choice then return {choice},false end
			return {},false
		end
		local function blocked():boolean
			local config=Loadout.favorite(hero(),slot)
			local button=if config then root(config.group) else nil
			local binding=if button then Skills.binding(button) else nil
			return not binding or binding.blocked()
		end
		Skills.bind(b,blocked,resolve,function() end)
	end
	local function update()
		local enabled=Skills.enabled() and panel.Visible
		for slot,b in shortcuts do
			if not enabled then b.Visible=false; continue end
			local choice,button=favorite(slot)
			if not choice or not button then b.Visible=false; continue end
			local count=button:GetAttribute("SkillCount") :: number
			if b:GetAttribute("SkillCount")~=count then
				b:SetAttribute("SkillCount",count)
				b:SetAttribute("SkillIndex",count+slot)
			end
			local id=choice.id
			Icons.update(b,hero(),id)
			local reason:string?,left:number,duration:number
			if choice.quick then
				local why,remaining,_,length=Controller.QuickStatus(choice.quick)
				reason,left,duration=why,remaining,length
			else
				reason=Controller.AbilityUnavailable(id)
				left,duration=Controller.Cooldown(id)
			end
			Cooldown.update(b:FindFirstChild("Symbol") :: Frame,left,duration)
			View.skillState(b,false,Controller.SelectedAbility()==id,false,0,reason~=nil or left>0)
			b.Visible=true
		end
	end
	local function data():Editor.Data?
		if not Skills.enabled() then return nil end
		local owner=hero()
		local out:Editor.Data={hero=owner,books={},favorites={},favoriteHints={}}
		for _,button in roots do
			if not button.Visible then continue end
			local binding=Skills.binding(button)
			if not binding then continue end
			local choices,book=binding.resolve()
			if not book or #choices==0 then continue end
			local group=button:GetAttribute("SkillIndex") :: number
			local title=I18n.source(button:FindFirstChild("Name") :: TextLabel)
			local entries:{{id:string,name:string,level:number?}}={}
			for _,choice in choices do
				local id=choice.id
				local spell=Config.Abilities[id]
				local level=if Controller.IsUnlocked(id) then nil else Progression.levelFor(owner,id)
				table.insert(entries,{id=id,name=if spell then spell.Name else title,level=level})
			end
			table.insert(out.books,{group=group,title=title,primary=Skills.cover(button) or choices[1].id,entries=entries})
		end
		if #out.books==0 then return nil end
		table.sort(out.books,function(a:Editor.Book,b:Editor.Book) return a.group<b.group end)
		for i=1,2 do
			local current=favorite(i)
			local assigned=Loadout.favorite(owner,i)
			out.favorites[i]=if current then current.id elseif assigned then assigned.id else ""
			if assigned and not current then
				local level=Progression.levelFor(owner,assigned.id)
				out.favoriteHints[i]=if level and not Controller.IsUnlocked(assigned.id) then "Ур. "..level else "Форма"
			end
		end
		return out
	end
	local function assign(group:number,id:string,slot:number)
		local button=root(group)
		local binding=if button then Skills.binding(button) else nil
		if not binding or not Controller.IsUnlocked(id) then return end
		local choices,book=binding.resolve()
		if not book then return end
		for _,choice in choices do
			if choice.id==id then
				Settings.assign(hero(),group,id,slot)
				update()
				return
			end
		end
	end
	local refresh=Editor.mount(stats,data,assign,function()
		Settings.reset(hero())
		update()
	end)
	-- The hero state can replicate after this HUD mounts. Compare live menu
	-- identities on the existing HUD tick only while the stats page is open.
	local previous=""
	local loaded=Settings.loaded:Connect(function() previous="" end)
	panel.Destroying:Connect(function() loaded:Disconnect() end)
	return function()
		update()
		if not stats.Visible or not Skills.enabled() then previous=""; return end
		local state=player:FindFirstChild("HeroState")
		local keys={hero(),tostring(if state then state:GetAttribute("Level") else nil)}
		for _,button in roots do
			if not button.Visible then continue end
			local binding=Skills.binding(button)
			if not binding then continue end
			local choices,book=binding.resolve()
			if not book then continue end
			table.insert(keys,tostring(button:GetAttribute("AbilityId")))
			for _,choice in choices do table.insert(keys,choice.id) end
		end
		local current=table.concat(keys,"/")
		if previous~=current then
			previous=current
			refresh()
		end
	end
end
return Bar
