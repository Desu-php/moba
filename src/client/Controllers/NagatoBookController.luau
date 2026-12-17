--!strict
local Itachi=require(game:GetService("ReplicatedStorage").Shared.Abilities.ItachiDefinitions)
local Neji=require(game:GetService("ReplicatedStorage").Shared.Abilities.NejiDefinitions)
local Zabuza=require(game:GetService("ReplicatedStorage").Shared.Abilities.ZabuzaDefinitions)
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Input=game:GetService("UserInputService")
local Nagato=require(game.ReplicatedStorage.Shared.Abilities.NagatoDefinitions)
local Guy=require(game.ReplicatedStorage.Shared.Abilities.GuyDefinitions)
local Madara=require(game.ReplicatedStorage.Shared.Abilities.MadaraDefinitions)
local Obito=require(game.ReplicatedStorage.Shared.Abilities.ObitoDefinitions)
local Kakashi=require(game.ReplicatedStorage.Shared.Abilities.KakashiDefinitions)
local View=require(script.Parent.MobaHUDView)
local Layout=require(script.Parent.HUDLayout)
local Controller=require(script.Parent.AbilityController)
local Targeting=require(script.Parent.AbilityTargeting)
local Icons=require(script.Parent.HUDIcons)
local CooldownOverlay=require(script.Parent.CooldownOverlay)
local Pointer=require(script.Parent.AbilityPointerInput)
local Book={}
function Book.new(panel:Frame,blocked:()->boolean,hero:string)
	local D=if hero=="Itachi" then Itachi elseif hero=="Zabuza" then Zabuza elseif hero=="Neji" then Neji elseif hero=="Guy" then Guy elseif hero=="Madara" then Madara elseif hero=="Kakashi" then Kakashi elseif hero=="Obito" then Obito else Nagato
	local keys=D.ActionKeys
	local family=hero.."Group"
	local player=Players.LocalPlayer
	local function button(parent:Instance,name:string,x:number,y:number,w:number,h:number):TextButton
		local b=Instance.new("TextButton");b.Name=name;b.Text="";b.Font=Enum.Font.GothamMedium;b.TextSize=12
		b.TextColor3=Color3.fromRGB(235,226,243);b.BackgroundColor3=View.Card;b.BorderSizePixel=0
		b.Size=UDim2.fromOffset(w,h);b.Position=UDim2.fromOffset(x,y);b.Parent=parent;return b
	end
	local screen=assert(panel:FindFirstAncestorOfClass("ScreenGui"))
	local deck=View.frame(screen,hero.."Techniques",UDim2.fromOffset(450,190),UDim2.new())
	deck.AnchorPoint=Vector2.new(.5,1);deck.ZIndex=8
	local scale=Instance.new("UIScale");scale.Parent=deck
	local function placeDeck()
		local view=screen.AbsoluteSize
		local bottom=panel.AbsolutePosition.Y-screen.AbsolutePosition.Y-8
		scale.Scale=math.max(.1,math.min(1.1,(view.X-16)/450,(bottom-8)/190))
		if hero=="Itachi" then
			-- Keep the open book off the player and crosshair, including after a resize.
			scale.Scale=math.min(scale.Scale,math.max(.1,(view.X*.41-12)/450))
			deck.Position=UDim2.fromOffset(12+225*scale.Scale,bottom)
		else
			deck.Position=UDim2.new(.5,0,0,bottom)
		end
	end
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeDeck)
	panel:GetPropertyChangedSignal("AbsolutePosition"):Connect(placeDeck)
	placeDeck()
	deck.Visible=false;deck.BackgroundColor3=Color3.fromRGB(28,24,35);View.border(deck,Color3.fromRGB(158,133,180))
	local page=1
	local pageButtons:{TextButton}={}
	local spells:{TextButton}={}
	local close=button(deck,"Close",410,5,32,24);close.Text="×";close.Visible=hero~="Itachi" and hero~="Madara"
	local heading=View.label(deck,"GroupName",UDim2.fromOffset(380,24),UDim2.fromOffset(12,5),16)
	heading.TextXAlignment=Enum.TextXAlignment.Left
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
		if map and id=="ObitoTravel" then hide();map.toggle();return end
		-- The shared cast path reports the reason without closing the book.
		if not Controller.CheckCast(id) then return end
		Controller.CancelCloneCommand()
		if Controller.TryCast(id) and hero~="Obito" and hero~="Itachi" and hero~="Madara" and hero~="Kakashi" then hide() end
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
			if hero~="Itachi" and hero~="Madara" and hero~="Obito" and hero~="Kakashi" then hide() end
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
		Controller.CancelCloneCommand();placeDeck();deck.Visible=true;player:SetAttribute("AbilityFamily",family)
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
	end
	close.Activated:Connect(hide)
	for i,group in D.Groups do
		local b=button(panel,family..i,Layout.skill(i))
		b.Visible=false;pageButtons[i]=b;View.border(b,View.Gold)
		View.frame(b,"Symbol",UDim2.fromOffset(40,40),UDim2.fromOffset(16,11))
		showIcon(b,group.ids[1])
		local key=View.label(b,"Key",UDim2.fromOffset(16,18),UDim2.fromOffset(2,1),14)
		key.Text=tostring(i);key.TextColor3=View.Gold
		local title=View.label(b,"Name",UDim2.fromOffset(70,29),UDim2.fromOffset(1,55),12)
		title.Text=group.name;title.TextWrapped=true
		b.Activated:Connect(function() if Pointer.hudClick() then toggleGroup(i) end end)
	end
	for i,key in keys do
		local b=button(deck,key,8+(i-1)%4*109,36+math.floor((i-1)/4)*76,104,70);spells[i]=b
		View.frame(b,"Symbol",UDim2.fromOffset(27,27),UDim2.fromOffset(39,1))
		View.label(b,"Key",UDim2.fromOffset(18,18),UDim2.fromOffset(3,2),12).Text=key
		local title=View.label(b,"Title",UDim2.fromOffset(102,25),UDim2.fromOffset(1,27),10);title.TextWrapped=true
		View.label(b,"State",UDim2.fromOffset(102,16),UDim2.fromOffset(1,52),10)
		b.Activated:Connect(function() if Pointer.hudClick() then activate(i) end end)
	end
	player.CharacterRemoving:Connect(hide)
	if hero~="Itachi" and hero~="Madara" then Input.WindowFocusReleased:Connect(hide) end
	player:GetAttributeChangedSignal("HeroId"):Connect(hide)
	local nextAt=0
	Run.Heartbeat:Connect(function()
		if os.clock()<nextAt then return end;nextAt=os.clock()+.12
		local nagato=player:GetAttribute("HeroId")==hero
		local lastSlot=0
		for i,b in pageButtons do
			b.Visible=nagato and groupUnlocked(i)
			if b.Visible then lastSlot=i end
			local id=if nagato then directAction(i) else nil
			if nagato then
				local state=player:FindFirstChild("HeroState")
				local score=0
				for _,technique in D.Groups[i].ids do
					if state and Controller.IsUnlocked(technique) then
						score+=1+((state:GetAttribute("Rank_"..D.Spells[technique].line) or 0) :: number)
					end
				end
				View.showRank(b,hero,score)
			end
			local character=player.Character
			local activeEye=character~=nil and ((id=="ItachiEye" and character:GetAttribute("ItachiEye")==true) or (hero=="Neji" and id=="NejiEye" and character:GetAttribute("NejiEye")==true) or (hero=="Madara" and id=="MadaraEye" and character:GetAttribute("MadaraEye")==true) or (hero=="Obito" and id~=nil and character:GetAttribute("ObitoEye")==true)
				or (hero=="Kakashi" and i==5 and nagato and character:GetAttribute("KakashiEyeActive")==true))
			if id then
				local spell=D.Spells[id]
				local title=b:FindFirstChild("Name") :: TextLabel
				local state=player:FindFirstChild("HeroState")
				local name=if id=="MadaraEye" then Madara.eyeName(if state then (state:GetAttribute("Rank_MadaraEye") or 0) :: number else 0) else spell.name
				if character and id=="ItachiWater" and character:GetAttribute("ItachiDecoy") then name="Взорвать" end
                if id=="ItachiEye" and activeEye then name="Закрыть глаз" end
                if character and id=="NejiSpin" and character:GetAttribute("NejiCast")==id then name="Остановить" end
                if character and id=="NejiEye" and character:GetAttribute("NejiForward") then name="Взгляд вдаль" end
                if id=="GuyGate" and character then
					local gate=(character:GetAttribute("GuyGate") or 0) :: number
					local rank=if state then (state:GetAttribute("Rank_GuyGate") or 0) :: number else 0
					local remaining=((character:GetAttribute("GuyAdvanceUntil") or 0) :: number)-workspace:GetServerTimeNow()
					name=if gate==0 then "Врата I" elseif gate<rank and remaining>0 then "→ "..(gate+1).." · "..math.ceil(remaining).." с" else "Врата "..gate
				end
				title.Text=if id=="MadaraEye" then (if activeEye then "Закрыть глаз" else "Открыть глаз") else name
				if tooltip.hovered(b) then
					local prompt=if spell.target=="Point" then "ЛКМ — указать точку" elseif activeEye then "Закрыть глаз" elseif spell.target=="Enemy" then "ЛКМ — выбрать врага" else "Нажмите "..i
					tooltip.show(b,tostring(i),if hero=="Itachi" then "Итачи" elseif hero=="Neji" then "Неджи" elseif hero=="Zabuza" then "Забуза" elseif hero=="Guy" then "Гай" elseif hero=="Madara" then "Мадара" elseif hero=="Obito" then "Обито" else "Какаши",name,spell.hint,Controller.Cost(id).." чакры",Controller.AbilityUnavailable(id) or prompt)
				end
			end
			if nagato then
				local first=id or action(i,1) or D.Groups[i].ids[1]
				showIcon(b,first)
				local remaining,duration=Controller.Cooldown(first)
				CooldownOverlay.update(b:FindFirstChild("Symbol") :: Frame,remaining,duration)
			end
			b.BackgroundColor3=if (deck.Visible and i==page) or activeEye then Color3.fromRGB(87,59,104) else View.Card
		end
		if nagato then
			local width=Layout.consoleWidth(lastSlot)
			if panel.Size.X.Offset~=width then panel.Size=UDim2.fromOffset(width,Layout.ConsoleHeight) end
		end
		if not deck.Visible then return end
		if not nagato then hide();return end
		if blocked() then if hero~="Itachi" and hero~="Madara" then hide() end;return end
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
		if map and c and c:GetAttribute("ObitoDimension") and key=="E" and (not deck.Visible or player:GetAttribute("ObitoKamuiMapOpen")) then hide();map.toggle();return true end
		if map and player:GetAttribute("ObitoKamuiMapOpen") then return true end
		local group=table.find(D.GroupKeys,key);if group then toggleGroup(group,true);return true end
		if not deck.Visible then return false end
		local i=table.find(keys,key);if i then if D.Groups[page].ids[i] then activate(i) end;return true end
		if key=="Escape" and hero~="Obito" and hero~="Itachi" and hero~="Madara" then hide();return true end
		return false
	end}
end
return Book
