--!strict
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
local Targeting=require(script.Parent.AbilityTargeting)
local Icons=require(script.Parent.HUDIcons)
local CooldownOverlay=require(script.Parent.CooldownOverlay)
local Pointer=require(script.Parent.AbilityPointerInput)
local Book={}
-- All three spellbook controllers use the same screen-space dock. Keep the
-- actual buttons (and their keys) in order, packing only unlocked techniques.
function Book.dock(panel: Frame, deck: Frame, title: TextLabel)
	local screen=assert(panel:FindFirstAncestorOfClass("ScreenGui"))
	deck.Parent=screen
	deck.AnchorPoint=Vector2.new(0,1)
	deck.ZIndex=8
	deck.BackgroundColor3=Color3.fromRGB(18,26,38)
	local corner=Instance.new("UICorner",deck)
	corner.CornerRadius=UDim.new(0,8)
	local trim=deck:FindFirstChildOfClass("UIStroke") or Instance.new("UIStroke",deck)
	trim.Color=Color3.fromRGB(192,156,94)
	trim.Thickness=1
	trim.Transparency=.3
	local scale=Instance.new("UIScale",deck)
	local limit=Instance.new("UITextSizeConstraint",title)
	limit.MaxTextSize=14
	title.TextScaled=true
	title.TextColor3=Color3.fromRGB(248,216,152)
	title.TextXAlignment=Enum.TextXAlignment.Left
	title.Position=UDim2.fromOffset(8,3)
	return function(visible: {TextButton}, extra: TextButton?)
		local bottom=panel.AbsolutePosition.Y-screen.AbsolutePosition.Y-8
		local room=screen.AbsoluteSize.X*.42-12
		local columns=math.min(math.max(1,#visible),math.clamp(math.floor(room/90),2,4))
		local width=math.max(columns*110+8,if extra then 310 else math.min(184,16+9*(utf8.len(title.Text) or 0)))
		local height=30+math.ceil(#visible/columns)*82+4
		deck.Size=UDim2.fromOffset(width,height)
		deck.Position=UDim2.fromOffset(10,bottom)
		scale.Scale=math.clamp(math.min(room/width,(bottom-10)/height),.1,1)
		title.Size=UDim2.fromOffset(width-(if extra then 164 else 16),23)
		if extra then extra.Position=UDim2.fromOffset(width-148,2) end
		for i,b in visible do
			local column=(i-1)%columns
			local row=math.floor((i-1)/columns)
			local x=(width-columns*110)/2+column*110+(110-b.Size.X.Offset)/2
			b.Position=UDim2.fromOffset(x,30+row*82)
		end
	end
end
function Book.new(panel:Frame,blocked:()->boolean,hero:string)
	local D=if hero=="Itachi" then Itachi elseif hero=="Zabuza" then Zabuza elseif hero=="Neji" then Neji elseif hero=="Guy" then Guy elseif hero=="Madara" then Madara elseif hero=="Kakashi" then Kakashi elseif hero=="Obito" then Obito else Nagato
	local keys=D.ActionKeys :: {string}
	local family=hero.."Group"
	local player=Players.LocalPlayer
	local function button(parent:Instance,name:string,x:number,y:number,w:number,h:number):TextButton
		local b=Instance.new("TextButton");b.Name=name;b.Text="";b.Font=Enum.Font.GothamMedium;b.TextSize=12
		b.TextColor3=Color3.fromRGB(235,226,243);b.BackgroundColor3=View.Card;b.BorderSizePixel=0
		b.Size=UDim2.fromOffset(w,h);b.Position=UDim2.fromOffset(x,y);b.Parent=parent;return b
	end
	local screen=assert(panel:FindFirstAncestorOfClass("ScreenGui"))
	local deck=View.frame(screen,hero.."Techniques",UDim2.new(),UDim2.new())
	deck.Visible=false
	local page=1
	local pageButtons:{TextButton}={}
	local spells:{TextButton}={}
	local heading=View.label(deck,"GroupName",UDim2.new(),UDim2.new(),14)
	local dock=Book.dock(panel,deck,heading)
	local function placeDeck()
		local visible: {TextButton}={}
		for _,b in spells do if b.Visible then table.insert(visible,b) end end
		dock(visible,nil)
	end
	local tooltip=require(script.Parent.AbilityTooltip).new(panel,blocked)
	local function hide()
		deck.Visible=false
		if player:GetAttribute("AbilityFamily")==family then player:SetAttribute("AbilityFamily",nil) end
	end
	local map=if hero=="Obito" then require(script.Parent.ObitoKamuiMap).new(screen,function(target:any)
		return Controller.TryCast("ObitoTravel",target)
	end,Controller.GetMessage) else nil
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
	local function showIcon(b:TextButton,id:string)
		if b:GetAttribute("AbilityId")==id then return end
		b:SetAttribute("AbilityId",id)
		local symbol=b:FindFirstChild("Symbol") :: Frame
		symbol:ClearAllChildren()
		Icons.draw(symbol,id)
	end
	local function activate(i:number)
		local id=action(page,i);if not id or blocked() then return end
		if map and id=="ObitoTravel" then map.toggle();return end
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
			if keyboard and direct=="KakashiNinken" then
				local aimed,reason=Targeting.Evaluate(direct)
				if not reason then target=aimed end
			end
			Controller.TryCast(direct,target)
			return
		end
		if deck.Visible and page==index then Controller.CancelCloneCommand();hide();return end
		page=index
		heading.Text=tostring(index).."   "..D.Groups[index].name
		Controller.CancelCloneCommand();deck.Visible=true;player:SetAttribute("AbilityFamily",family)
		-- Update hit targets before the next heartbeat, including rapid group switches.
		for i,b in spells do
			local id=action(index,i)
			b.Visible=id~=nil and Controller.IsUnlocked(id)
			if id then
				(b:FindFirstChild("Title") :: TextLabel).Text=D.Spells[id].name;
				(b:FindFirstChild("State") :: TextLabel).Text=""
				showIcon(b,id)
			end
		end
		placeDeck()
	end
	for i,group in D.Groups do
		local b=View.skill(panel,family..i,i)
		pageButtons[i]=b
		showIcon(b,group.ids[1])
		local key=b:FindFirstChild("Key") :: TextLabel
		local title=b:FindFirstChild("Name") :: TextLabel
		key.Text=tostring(i)
		title.Text=group.name
		b.Activated:Connect(function() if Pointer.hudClick() then toggleGroup(i) end end)
	end
	for i,key in keys do
		local b=button(deck,key,0,0,104,78);spells[i]=b
		View.frame(b,"Symbol",UDim2.fromOffset(36,36),UDim2.fromOffset(34,1))
		local hotkey=View.label(b,"Key",UDim2.fromOffset(22,22),UDim2.fromOffset(3,2),15)
		hotkey.Text=key;hotkey.TextColor3=View.Gold
		local title=View.label(b,"Title",UDim2.fromOffset(102,25),UDim2.fromOffset(1,37),11);title.TextWrapped=true
		View.label(b,"State",UDim2.fromOffset(102,16),UDim2.fromOffset(1,61),10)
		b.Activated:Connect(function() if Pointer.hudClick() then activate(i) end end)
	end
	player.CharacterRemoving:Connect(hide)
	player:GetAttributeChangedSignal("HeroId"):Connect(hide)
	local nextAt=0
	Run.Heartbeat:Connect(function()
		if os.clock()<nextAt then return end;nextAt=os.clock()+.12
		local nagato=player:GetAttribute("HeroId")==hero
		local state=player:FindFirstChild("HeroState")
		local selectedId=Controller.SelectedAbility()
		for i,b in pageButtons do
			b.Visible=nagato and groupUnlocked(i)
			if not nagato then continue end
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
				if not id and selectedId and selectedId==action(i,j) then selected=true end
			end
			View.showRank(b,hero,score)
			if not b.Visible then continue end
			local open=deck.Visible and i==page
			local reason=if id then Controller.AbilityUnavailable(id) else nil
			local actionHint:string?=nil
			local character=player.Character
			local activeEye=character~=nil and ((id=="ItachiEye" and character:GetAttribute("ItachiEye")==true) or (hero=="Neji" and id=="NejiEye" and character:GetAttribute("NejiEye")==true) or (hero=="Madara" and id=="MadaraEye" and character:GetAttribute("MadaraEye")==true) or (hero=="Obito" and id~=nil and character:GetAttribute("ObitoEye")==true)
				or (hero=="Kakashi" and i==5 and character:GetAttribute("KakashiEyeActive")==true))
			local title=b:FindFirstChild("Name") :: TextLabel
			if id then
				local spell=D.Spells[id]
				rank=if state then (state:GetAttribute("Rank_"..spell.line) or 0) :: number else 0
				local name=if id=="MadaraEye" then Madara.eyeName(rank) else spell.name
				if character and id=="ItachiWater" and character:GetAttribute("ItachiDecoy") then name="Взорвать";actionHint=name end
				if id=="ItachiEye" and activeEye then name="Закрыть глаз" end
				if character and id=="NejiSpin" and character:GetAttribute("NejiCast")==id then name="Остановить";actionHint="Стоп" end
				if character and id=="NejiEye" and character:GetAttribute("NejiForward") then name="Взгляд вдаль";actionHint="Вдаль" end
				if id=="GuyGate" and character then
					local gate=(character:GetAttribute("GuyGate") or 0) :: number
					local remaining=((character:GetAttribute("GuyAdvanceUntil") or 0) :: number)-workspace:GetServerTimeNow()
					name=if gate==0 then "Врата I" elseif gate<rank and remaining>0 then "→ "..(gate+1).." · "..math.ceil(remaining).." с" else "Врата "..gate
					if gate>0 then actionHint=name end
				end
				title.Text=if id=="MadaraEye" then (if activeEye then "Закрыть глаз" else "Открыть глаз") else name
				if tooltip.hovered(b) then
					local prompt=if spell.target=="Point" then "ЛКМ — указать точку" elseif activeEye then "Закрыть глаз" elseif spell.target=="Enemy" then "ЛКМ — выбрать врага" else "Нажмите "..i
					tooltip.show(b,tostring(i),if hero=="Itachi" then "Итачи" elseif hero=="Neji" then "Неджи" elseif hero=="Zabuza" then "Забуза" elseif hero=="Guy" then "Гай" elseif hero=="Madara" then "Мадара" elseif hero=="Obito" then "Обито" else "Какаши",name,spell.hint,Controller.Cost(id).." чакры",reason or prompt)
				end
			else
				title.Text=group.name
				if tooltip.hovered(b) then
					local hints:{string}={}
					for j,key in keys do
						local technique=action(i,j)
						if technique and Controller.IsUnlocked(technique) then
							table.insert(hints,key.." · "..D.Spells[technique].name)
						end
					end
					tooltip.show(b,tostring(i),"Группа техник",group.name,table.concat(hints,"\n"),nil,tostring(i)..(if open then " — закрыть" else " — открыть"))
				end
			end
			if b:GetAttribute("ActionHint")~=actionHint then b:SetAttribute("ActionHint",actionHint) end
			local first=id or action(i,1) or group.ids[1]
			showIcon(b,first)
			local remaining,duration=Controller.Cooldown(first)
			CooldownOverlay.update(b:FindFirstChild("Symbol") :: Frame,remaining,duration)
			local status=b:FindFirstChild("Status") :: TextLabel
			status.Text=if not id then (if open then "ОТКРЫТО" else "ОТКРЫТЬ") elseif activeEye then "АКТИВЕН" elseif selected then "ЛКМ — цель" elseif reason then reason elseif remaining>0 then math.ceil(remaining).." с" else "Готово"
			View.skillState(b,activeEye or open,selected,id==nil,rank,id~=nil and (reason~=nil or remaining>0))
		end
		if player:GetAttribute("AbilityFamily")~=family then deck.Visible=false;return end
		if not nagato then hide();return end
		deck.Visible=not blocked() and not player:GetAttribute("ObitoKamuiMapOpen")
		if not deck.Visible then return end
		for i,b in spells do
			local id=action(page,i)
			b.Visible=id~=nil and Controller.IsUnlocked(id)
			if not id or not b.Visible then continue end
			showIcon(b,id)
			local spell=D.Spells[id]
			local title=b:FindFirstChild("Title") :: TextLabel
			title.Text=if id=="ObitoPhase" and player.Character and player.Character:GetAttribute("ObitoPhase") then "Материализация" else spell.name
			local remaining,duration=Controller.Cooldown(id)
			CooldownOverlay.update(b:FindFirstChild("Symbol") :: Frame,remaining,duration)
			local reason=Controller.AbilityUnavailable(id)
			local status=if remaining>0 then math.ceil(remaining).." с" elseif reason then reason elseif id=="ObitoTravel" then "Карта выхода" elseif id=="ObitoWood" then "ЛКМ — область" elseif id=="ObitoWoodSpear" then "ЛКМ — направление" elseif spell.target=="Point" then "ЛКМ — точка" elseif spell.target=="Self" then "Сразу" else "ЛКМ — цель"
			local character=player.Character
			if character and not reason and remaining<=0 then
				if id=="KakashiSharingan" and character:GetAttribute("KakashiEyeActive") then status="Закрыть глаз" end
				if id=="KakashiMangekyo" and character:GetAttribute("KakashiMangekyoActive") then status="Выключить" end
			end
			if id=="SoulMode" and not reason and player.Character then status=({"Обычный","С пушкой","Пушка + Кьюин"})[((player.Character:GetAttribute("SoulMode") or 0) :: number)+1] end
			local label=b:FindFirstChild("State") :: TextLabel
			label.Text=if remaining>0 then "" else status;label.TextScaled=true
			b.BackgroundColor3=if reason or remaining>0 then View.Background else View.Card
			if tooltip.hovered(b) then tooltip.show(b,keys[i],D.Groups[page].name,spell.name,spell.hint,Controller.Cost(id).." чакры",status) end
		end
		placeDeck()
	end)
	return {close=hide,input=function(key:string,ctrl:boolean):boolean
		if player:GetAttribute("HeroId")~=hero or blocked() then return false end
		if ctrl then return false end
		local c=player.Character
		if map and c and not c:GetAttribute("ObitoRealm") and key=="R" and (c:GetAttribute("ObitoPhase") or not deck.Visible) then
			Controller.CancelCloneCommand()
			Controller.TryCast("ObitoPhase")
			return true
		end
		if map and c and c:GetAttribute("ObitoDimension") and key=="E" and (not deck.Visible or player:GetAttribute("ObitoKamuiMapOpen")) then map.toggle();return true end
		if map and player:GetAttribute("ObitoKamuiMapOpen") then return true end
		local group=table.find(D.GroupKeys,key);if group then toggleGroup(group,true);return true end
		if not deck.Visible then return false end
		local i=table.find(keys,key);if i then if D.Groups[page].ids[i] then activate(i) end;return true end
		return false
	end}
end
return Book
