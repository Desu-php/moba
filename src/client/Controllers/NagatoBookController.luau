--!strict
local I18n = require(script.Parent.Parent.Localization)
local Itachi=require(game:GetService("ReplicatedStorage").Shared.Abilities.ItachiDefinitions)
local Neji=require(game:GetService("ReplicatedStorage").Shared.Abilities.NejiDefinitions)
local Zabuza=require(game:GetService("ReplicatedStorage").Shared.Abilities.ZabuzaDefinitions)
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Nagato=require(game.ReplicatedStorage.Shared.Abilities.NagatoDefinitions)
local Guy=require(game.ReplicatedStorage.Shared.Abilities.GuyDefinitions)
local Madara=require(game.ReplicatedStorage.Shared.Abilities.MadaraDefinitions)
local Obito=require(game.ReplicatedStorage.Shared.Abilities.ObitoDefinitions)
local Kakashi=require(game.ReplicatedStorage.Shared.Abilities.KakashiDefinitions)
local View=require(script.Parent.MobaHUDView)
local Controller=require(script.Parent.AbilityController)
local Touch=require(script.Parent.TouchSkills)
local Targeting=require(script.Parent.AbilityTargeting)
local Icons=require(script.Parent.HUDIcons)
local artKey=require(script.Parent.AbilityIconKey)
local Tooltip=require(script.Parent.AbilityTooltip)
local CooldownOverlay=require(script.Parent.CooldownOverlay)
local BookCooldowns=require(script.Parent.BookCooldowns)
local Pointer=require(script.Parent.AbilityPointerInput)
local Book={}
-- Touch uses the fan instead. Build a desktop button only when its key
-- first appears, then reuse that button and its connection across rounds.
function Book.button(deck:Frame,key:string,activate:()->()):TextButton
	local button=View.bookSkill(deck,key)
	button.Activated:Connect(function(input:InputObject)
		if input.UserInputType~=Enum.UserInputType.Touch and not Touch.enabled()
			and deck.Visible and button.Visible and Pointer.hudClick() then activate() end
	end)
	return button
end
local Layout=require(script.Parent.HUDLayout)
-- Share the main HUD's scale. Prompts move above the book, so that aiming,
-- casting or hovering an item never shifts a hotkey under the cursor.
function Book.dock(panel: Frame, deck: Frame, title: TextLabel)
	deck.Parent=panel
	deck:SetAttribute("Spellbook",true)
	deck.AnchorPoint=Vector2.new(.5,1)
	deck.Position=UDim2.new(.5,0,0,-Layout.DeckGap)
	deck.ZIndex=8
	deck.BackgroundColor3=Color3.new(1,1,1)
	deck.BackgroundTransparency=.045
	View.tint(deck,Color3.fromRGB(34,49,69),View.Ink)
	View.round(deck,12)
	View.rim(deck,Color3.fromRGB(175,135,78),1)
	title.Font=Enum.Font.GothamBold
	title.TextColor3=Color3.fromRGB(255,222,161)
	title.Position=UDim2.fromOffset(20,2)
	title.Size=UDim2.new(1,-40,0,16)
	View.fit(title,13)
	for _,side in {0,1} do
		local seal=View.frame(deck,"Seal",UDim2.fromOffset(7,7),UDim2.new(side,if side==0 then 13 else -13,0,11))
		seal.AnchorPoint=Vector2.new(.5,.5)
		seal.BackgroundColor3=View.Ember
		seal.Rotation=45
	end
	local function adjustPrompts()
		local open=false
		for _,item in panel:GetChildren() do
			if item:IsA("Frame") and item.Visible and item:GetAttribute("Spellbook") then open=true;break end
		end
		local offset=if open then Layout.DeckHeight+Layout.DeckGap else 0
		for _,name in {"AbilityStatus","ItemTooltip"} do
			local label=panel:FindFirstChild(name)
			if label and label:IsA("TextLabel") then
				label.Position=UDim2.new(label.Position.X,UDim.new(0,-10-offset))
			end
		end
	end
	deck:GetPropertyChangedSignal("Visible"):Connect(adjustPrompts)
	return function(visible: {TextButton})
		local width=Layout.bookWidth(#visible,utf8.len(title.Text) or 0)
		deck.Size=UDim2.fromOffset(width,Layout.DeckHeight)
		for i,b in visible do
			local x,y=Layout.bookSlot(i,#visible,width)
			b.Position=UDim2.fromOffset(x,y)
		end
	end
end
local function isActive(id:string,status:string,character:Model?):boolean
	return status=="Закрыть глаз" or status=="Выключить"
		or (id=="ObitoPhase" and character~=nil and character:GetAttribute("ObitoPhase")==true)
end
function Book.new(panel:Frame,blocked:()->boolean,hero:string,tooltip:Tooltip.Card)
	local D=if hero=="Itachi" then Itachi elseif hero=="Zabuza" then Zabuza elseif hero=="Neji" then Neji elseif hero=="Guy" then Guy elseif hero=="Madara" then Madara elseif hero=="Kakashi" then Kakashi elseif hero=="Obito" then Obito else Nagato
	local keys=D.ActionKeys :: {string}
	local family=hero.."Group"
	local player=Players.LocalPlayer
	local deck=View.frame(panel,hero.."Techniques",UDim2.new(),UDim2.new())
	deck.Visible=false
	local page=1
	local pageButtons:{TextButton}={}
	local covers:{BookCooldowns.Cover}={}
	local spells:{TextButton}={}
	local heading=View.label(deck,"GroupName",UDim2.new(),UDim2.new(),14)
	local dock=Book.dock(panel,deck,heading)
	local function placeDeck()
		local visible: {TextButton}={}
		for _,b in spells do if b.Visible then table.insert(visible,b) end end
		dock(visible)
	end
	local function hide()
		deck.Visible=false
		if player:GetAttribute("AbilityFamily")==family then player:SetAttribute("AbilityFamily",nil) end
	end
	local function toggleTravel()
		if Controller.SelectedAbility()=="ObitoTravel" then
			Controller.CancelCloneCommand()
		elseif Controller.CheckCast("ObitoTravel") then
			Controller.CancelCloneCommand()
			Controller.BeginTarget("ObitoTravel")
		end
	end
	local function action(group:number,i:number):string?
		local id=D.Groups[group].ids[i]
		local c=player.Character
		if hero=="Madara" and c then
			local now=workspace:GetServerTimeNow()
			if id=="KyuinShield" and ((c:GetAttribute("KyuinUntil") or 0) :: number)>now then return "KyuinCancel" end
			if id=="ReceiverStance" and ((c:GetAttribute("ReceiverThrowUntil") or 0) :: number)>now then return "ReceiverThrow" end
		end
		if id=="ObitoDimension" and c and c:GetAttribute("ObitoDimension") then return "ObitoTravel" end
		return id
	end
	local function activate(i:number)
		local id=action(page,i);if not id or blocked() then return end
		if id=="ObitoTravel" then toggleTravel();return end
		if Controller.SelectedAbility()=="ObitoTravel" then return end
		-- The shared cast path reports the reason without closing the book.
		if not Controller.CheckCast(id) then return end
		Controller.CancelCloneCommand()
		Controller.TryCast(id)
	end
	local function directAction(index:number):string?
		local state=player:FindFirstChild("HeroState")
		if hero=="Itachi" then return Itachi.Direct[index] end
		if hero=="Zabuza" then
			local model=player.Character
			return Zabuza.action(index,model~=nil and model:GetAttribute("ZabuzaMist")~=nil)
		end
  if hero=="Neji" then return Neji.Ids[index] end
		if hero=="Guy" then
			local model=player.Character
			return Guy.action(index,if model then (model:GetAttribute("GuyGate") or 0) :: number else 0)
		end
		if hero=="Madara" then return if index==3 then "MadaraEye" else nil end
		if hero=="Obito" then
			return Obito.directAction(index,if state then (state:GetAttribute("Rank_ObitoEye") or 0) :: number else 0)
		end
		if hero~="Kakashi" then return nil end
		local character=player.Character
		local rank=if state then (state:GetAttribute("Rank_KakashiEye") or 0) :: number else 0
		return Kakashi.directAction(index,character~=nil and character:GetAttribute("KakashiBuried")==true,rank)
	end
	local function groupUnlocked(index:number):boolean
		local direct=directAction(index)
		if hero=="Guy" and not direct then return false end
		if direct then return Controller.IsUnlocked(direct) end
		for _,id in D.Groups[index].ids do
			if Controller.IsUnlocked(id) then return true end
		end
		return false
	end
	local function toggleGroup(index:number,keyboard:boolean?)
		if blocked() or not groupUnlocked(index) then return end
		local direct=directAction(index)
		if direct then
			Controller.CancelCloneCommand()
			local target = nil
			if keyboard and (direct=="KakashiNinken" or direct=="Neji64") then
				local aimed,reason=Targeting.Evaluate(direct)
				if not reason then target=aimed end
			end
			Controller.TryCast(direct,target)
			return
		end
		if deck.Visible and page==index then Controller.CancelCloneCommand();hide();return end
		page=index
		I18n.set(heading, tostring(index).."   "..D.Groups[index].name)
		Controller.CancelCloneCommand();deck.Visible=true;player:SetAttribute("AbilityFamily",family)
		-- Update hit targets before the next heartbeat, including rapid group switches.
		for i,key in keys do
			if not D.Groups[index].ids[i] then break end
			if not spells[i] then spells[i]=Book.button(deck,key,function() activate(i) end) end
		end
		for i,b in spells do
			local id=action(index,i)
			b.Visible=id~=nil and Controller.IsUnlocked(id)
			if id then
				I18n.set((b:FindFirstChild("Name") :: TextLabel), D.Spells[id].name);
				I18n.set((b:FindFirstChild("Status") :: TextLabel), "")
				Icons.update(b,hero,id)
			end
		end
		placeDeck()
	end
	for i,group in D.Groups do
		local b=View.skill(panel,family..i,i)
		b:SetAttribute("SkillCount",#D.Groups)
		pageButtons[i]=b
		covers[i]=BookCooldowns.new(b)
		local key=b:FindFirstChild("Key") :: TextLabel
		local title=b:FindFirstChild("Name") :: TextLabel
		key.Text=tostring(i)
		I18n.set(title, group.name)
		Touch.bind(b,blocked,function():({Touch.Choice},boolean)
			local list:{Touch.Choice}={}
			if player:GetAttribute("HeroId")~=hero or not groupUnlocked(i) then return list,false end
			local direct=directAction(i)
			if direct then
				table.insert(list,{id=direct})
				return list,false
			end
			-- Preserve the authored branch order, even when its first spell
			-- unlocks later than another one (e.g. Nagato's gravity book).
			for j in group.ids do
				local id=action(i,j)
				if id then table.insert(list,{id=id}) end
			end
			return list,true
		end,function() if Pointer.hudClick() then toggleGroup(i) end end)
	end
	player.CharacterRemoving:Connect(hide)
	player:GetAttributeChangedSignal("HeroId"):Connect(function()
		hide()
		for _,b in pageButtons do b.Visible=false end
	end)
	local nextAt=0
	Run.Heartbeat:Connect(function()
		if os.clock()<nextAt then return end;nextAt=os.clock()+.12
		if player:GetAttribute("HeroId")~=hero then return end
		local state=player:FindFirstChild("HeroState")
		local selectedId=Controller.SelectedAbility()
		for i,b in pageButtons do
			b.Visible=groupUnlocked(i)
			local group=D.Groups[i]
			local id=directAction(i)
			local selected=id~=nil and selectedId==id
			local score,rank=0,0
			for j,technique in group.ids do
				if state and Controller.IsUnlocked(technique) then
					local current=(state:GetAttribute("Rank_"..D.Spells[technique].line) or 0) :: number
					score+=1+current
					rank=math.max(rank,current)
				end
				if not id and b.Visible then
					local current=action(i,j)
					if current and Controller.IsUnlocked(current) then
						covers[i].add(hero,current)
						if selectedId==current then selected=true end
					end
				end
			end
			if not id then covers[i].finish() end
			View.showRank(b,hero,score)
			if not b.Visible then continue end
			local open=deck.Visible and i==page
			local reason=if id then Controller.AbilityUnavailable(id) else nil
			local actionHint:string?=nil
			local gateIcon:number?=nil
			local character=player.Character
			local activeEye=character~=nil and ((id=="ItachiEye" and character:GetAttribute("ItachiEye")==true) or (hero=="Neji" and id=="NejiEye" and character:GetAttribute("NejiEye")==true) or (hero=="Madara" and id=="MadaraEye" and character:GetAttribute("MadaraEye")==true) or (hero=="Obito" and id~=nil and character:GetAttribute("ObitoEye")==true)
				or (hero=="Kakashi" and i==5 and character:GetAttribute("KakashiEyeActive")==true))
			local title=b:FindFirstChild("Name") :: TextLabel
			if id then
				local spell=D.Spells[id]
				rank=if state then (state:GetAttribute("Rank_"..spell.line) or 0) :: number else 0
				local name=if id=="MadaraEye" then Madara.eyeName(rank) else spell.name
				if character and id=="ItachiWater" and character:GetAttribute("ItachiDecoy") then name="Взорвать";actionHint=name end
				if id=="ItachiEye" and rank>=3 then name="Мангэкё" end
				if character and id=="NejiSpin" and character:GetAttribute("NejiCast")==id then name="Остановить";actionHint="Стоп" end
				if character and id=="NejiEye" and character:GetAttribute("NejiForward") then name="Взгляд вдаль";actionHint="Вдаль" end
				if id=="GuyGate" and character then
					local gate=(character:GetAttribute("GuyGate") or 0) :: number
					local remaining=((character:GetAttribute("GuyAdvanceUntil") or 0) :: number)-workspace:GetServerTimeNow()
					name=if gate==0 then "Врата I" elseif gate<rank and remaining>0 then "→ "..(gate+1).." · "..math.ceil(remaining).." с" else "Врата "..gate
					gateIcon=if gate<rank and remaining>0 then gate+1 else math.max(1,gate)
					if gate>0 then actionHint=name end
				end
				I18n.set(title, if id=="MadaraEye" then (if activeEye then "Закрыть глаз" else "Открыть глаз") else name)
				if tooltip.hovered(b) then
					local prompt=if spell.target=="Point" then "ЛКМ — указать точку" elseif activeEye then "Закрыть глаз" elseif spell.target=="Enemy" then "ЛКМ — выбрать врага" else "Нажмите "..i
					tooltip.show(b,tostring(i),name,spell.hint,Controller.Cost(id).." чакры",reason or prompt,id)
				end
			else
				I18n.set(title, group.name)
				if tooltip.hovered(b) then
					local hints:{string}={}
					for j,key in keys do
						local technique=action(i,j)
						if technique and Controller.IsUnlocked(technique) then
							table.insert(hints,key.." · "..D.Spells[technique].name)
						end
					end
					tooltip.show(b,tostring(i),group.name,table.concat(hints,"    "),nil,if open then "Закрыть" else "Открыть")
				end
			end
			if b:GetAttribute("ActionHint")~=actionHint then b:SetAttribute("ActionHint",actionHint) end
			local first=id or action(i,1) or group.ids[1]
			local primary=if not id then Touch.cover(b) else nil
			Icons.update(b,hero,primary or first,primary or artKey(hero,first,id==nil,rank,gateIcon))
			local remaining,duration=0,0
			if id then remaining,duration=Controller.Cooldown(id) end
			CooldownOverlay.update(b:FindFirstChild("Symbol") :: Frame,remaining,duration)
			local status=b:FindFirstChild("Status") :: TextLabel
			I18n.set(status, if not id then (if open then "ОТКРЫТО" else "ОТКРЫТЬ") elseif activeEye then "АКТИВЕН" elseif selected then "ЛКМ — цель" elseif reason then reason elseif remaining>0 then math.ceil(remaining).." с" else "Готово")
			View.skillState(b,activeEye or open,selected,id==nil,rank,id~=nil and (reason~=nil or remaining>0))
		end
		if player:GetAttribute("AbilityFamily")~=family then deck.Visible=false;return end
		deck.Visible=not blocked()
		if not deck.Visible then return end
		for i,b in spells do
			local id=action(page,i)
			b.Visible=id~=nil and Controller.IsUnlocked(id)
			if not id or not b.Visible then continue end
			Icons.update(b,hero,id)
			local spell=D.Spells[id]
			local title=b:FindFirstChild("Name") :: TextLabel
			I18n.set(title, if id=="ObitoPhase" and player.Character and player.Character:GetAttribute("ObitoPhase") then "Материализация" else spell.name)
			local remaining,duration=Controller.Cooldown(id)
			CooldownOverlay.update(b:FindFirstChild("Symbol") :: Frame,remaining,duration)
			local reason=Controller.AbilityUnavailable(id)
			local status=if remaining>0 then math.ceil(remaining).." с" elseif reason then reason elseif id=="ObitoTravel" then "Выбрать выход" elseif id=="ObitoWood" then "ЛКМ — область" elseif id=="ObitoWoodSpear" then "ЛКМ — направление" elseif spell.target=="Point" then "ЛКМ — точка" elseif spell.target=="Self" then "Сразу" else "ЛКМ — цель"
			local character=player.Character
			if character and not reason and remaining<=0 then
				if id=="KakashiSharingan" and character:GetAttribute("KakashiEyeActive") then status="Закрыть глаз" end
				if id=="KakashiMangekyo" and character:GetAttribute("KakashiMangekyoActive") then status="Выключить" end
			end
			if id=="SoulMode" and not reason and player.Character then status=({"Обычный","С пушкой","Пушка + Кьюин"})[((player.Character:GetAttribute("SoulMode") or 0) :: number)+1] end
			local label=b:FindFirstChild("Status") :: TextLabel
			I18n.set(label, status)
			local selected=selectedId==id
			local active=isActive(id,status,character)
			View.skillState(b,active,selected,false,0,remaining>0 or reason~=nil)
			local caption=b:FindFirstChild("Caption") :: TextLabel
			local cost=Controller.Cost(id)
			I18n.set(caption, if selected then "Цель" elseif active then "Выход"
				elseif id=="SoulMode" and remaining<=0 and not reason then status
				elseif id=="ObitoTravel" then "Выход" elseif cost>0 then tostring(cost) else "—")
			caption.TextColor3=if active then View.Gold elseif selected then Color3.fromRGB(103,237,200)
				elseif reason or remaining>0 then Color3.fromRGB(163,177,194) else Color3.fromRGB(133,211,255)
			if tooltip.hovered(b) then tooltip.show(b,keys[i],I18n.source(title),spell.hint,cost.." чакры",status,id) end
		end
		placeDeck()
	end)
	return {close=hide,input=function(key:string,ctrl:boolean):boolean
		if player:GetAttribute("HeroId")~=hero or blocked() then return false end
		if ctrl then return false end
		local c=player.Character
		if hero=="Obito" and c and not c:GetAttribute("ObitoRealm") and key=="R" and (c:GetAttribute("ObitoPhase") or not deck.Visible) then
			Controller.CancelCloneCommand()
			Controller.TryCast("ObitoPhase")
			return true
		end
		if hero=="Obito" and c and c:GetAttribute("ObitoDimension") and key=="E"
			and (not deck.Visible or Controller.SelectedAbility()=="ObitoTravel") then toggleTravel();return true end
		local group=table.find(D.GroupKeys,key);if group then toggleGroup(group,true);return true end
		if not deck.Visible then return false end
		local i=table.find(keys,key);if i then if D.Groups[page].ids[i] then activate(i) end;return true end
		return false
	end}
end
return Book
