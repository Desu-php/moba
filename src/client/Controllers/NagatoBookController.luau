--!strict
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Input=game:GetService("UserInputService")
local Nagato=require(game.ReplicatedStorage.Shared.Abilities.NagatoDefinitions)
local Kakashi=require(game.ReplicatedStorage.Shared.Abilities.KakashiDefinitions)
local View=require(script.Parent.MobaHUDView)
local Controller=require(script.Parent.AbilityController)
local Targeting=require(script.Parent.AbilityTargeting)
local Learning=require(script.Parent.LearningController)
local Icons=require(script.Parent.HUDIcons)
local CooldownOverlay=require(script.Parent.CooldownOverlay)
local Pointer=require(script.Parent.AbilityPointerInput)
local Book={}
function Book.new(panel:Frame,blocked:()->boolean,hero:string)
	local D=if hero=="Kakashi" then Kakashi else Nagato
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
		deck.Position=UDim2.new(.5,0,0,bottom)
	end
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeDeck)
	panel:GetPropertyChangedSignal("AbsolutePosition"):Connect(placeDeck)
	placeDeck()
	deck.Visible=false;deck.BackgroundColor3=Color3.fromRGB(28,24,35);View.border(deck,Color3.fromRGB(158,133,180))
	local page=1
	local pageButtons:{TextButton}={}
	local spells:{TextButton}={}
	local upgrades:{TextButton}={}
	local close=button(deck,"Close",410,5,32,24);close.Text="×"
	local heading=View.label(deck,"GroupName",UDim2.fromOffset(380,24),UDim2.fromOffset(12,5),16)
	heading.TextXAlignment=Enum.TextXAlignment.Left
	local tooltip=require(script.Parent.AbilityTooltip).new(panel,blocked)
	local function hide()
		deck.Visible=false
		if player:GetAttribute("AbilityFamily")==family then player:SetAttribute("AbilityFamily",nil) end
	end
	local function activate(i:number)
		local id=D.Groups[page].ids[i];if not id or blocked() then return end
		if Controller.AbilityUnavailable(id) or Controller.Remaining(id)>0 then return end
		Controller.CancelCloneCommand()
		if Controller.TryCast(id) then hide() end
	end
	local function canLearn(id:string):boolean
		local state=player:FindFirstChild("HeroState")
		return state~=nil and state:GetAttribute("LearnReason_"..D.Spells[id].line)=="Ready"
	end
	local function upgrade(i:number)
		local id=D.Groups[page].ids[i]
		if deck.Visible and id and not blocked() and canLearn(id) then Learning.TryLearn(D.Spells[id].line) end
	end
	local function directAction(index:number):string?
		if hero~="Kakashi" then return nil end
		local character=player.Character
		local state=player:FindFirstChild("HeroState")
		local rank=if state then (state:GetAttribute("Rank_KakashiEye") or 0) :: number else 0
		return Kakashi.directAction(index,character~=nil and character:GetAttribute("KakashiBuried")==true,rank)
	end
	local function toggleGroup(index:number,keyboard:boolean?)
		if blocked() then return end
		local direct=directAction(index)
		if direct then
			hide()
			Controller.CancelCloneCommand()
			local target = nil
			if keyboard and direct=="KakashiNinken" then
				local aimed,reason=Targeting.Evaluate(direct)
				if not reason then target=aimed end
			end
			Controller.TryCast(direct,target)
			return
		end
		if deck.Visible and page==index then hide();return end
		page=index
		heading.Text=tostring(index).."   "..D.Groups[index].name
		Controller.CancelCloneCommand();placeDeck();deck.Visible=true;player:SetAttribute("AbilityFamily",family)
		-- Update hit targets before the next heartbeat, including rapid group switches.
		for i,b in spells do
			local id=D.Groups[index].ids[i]
			b.Visible=id~=nil
			upgrades[i].Visible=id~=nil and canLearn(id)
			if id then
				(b:FindFirstChild("Title") :: TextLabel).Text=D.Spells[id].name;
				(b:FindFirstChild("State") :: TextLabel).Text=""
				local symbol=b:FindFirstChild("Symbol") :: Frame
				symbol:ClearAllChildren();Icons.draw(symbol,id)
			end
		end
	end
	close.Activated:Connect(hide)
	for i,group in D.Groups do
		local b=button(panel,family..i,240+(i-1)*75,24,72,90)
		b.Visible=false;pageButtons[i]=b;View.border(b,View.Gold)
		local icon=View.frame(b,"Symbol",UDim2.fromOffset(40,40),UDim2.fromOffset(16,11))
		Icons.draw(icon,group.ids[1])
		local key=View.label(b,"Key",UDim2.fromOffset(16,18),UDim2.fromOffset(2,1),14)
		key.Text=tostring(i);key.TextColor3=View.Gold
		local title=View.label(b,"Name",UDim2.fromOffset(70,29),UDim2.fromOffset(1,55),12)
		title.Text=group.name;title.TextWrapped=true
		if directAction(i) then
			local learn=button(b,"Learn",50,0,22,20)
			learn.Text="+";learn.Visible=false;learn.ZIndex=b.ZIndex+1
			learn.Activated:Connect(function()
				if Pointer.hudClick() and not blocked() and canLearn(group.ids[1]) then Learning.TryLearn(D.Spells[group.ids[1]].line) end
			end)
		end
		b.Activated:Connect(function() if Pointer.hudClick() then toggleGroup(i) end end)
	end
	for i,key in keys do
		local b=button(deck,key,8+(i-1)%4*109,36+math.floor((i-1)/4)*76,104,70);spells[i]=b
		View.frame(b,"Symbol",UDim2.fromOffset(27,27),UDim2.fromOffset(39,1))
		View.label(b,"Key",UDim2.fromOffset(18,18),UDim2.fromOffset(3,2),12).Text=key
		local title=View.label(b,"Title",UDim2.fromOffset(102,25),UDim2.fromOffset(1,27),10);title.TextWrapped=true
		View.label(b,"State",UDim2.fromOffset(102,16),UDim2.fromOffset(1,52),10)
		b.Activated:Connect(function() if Pointer.hudClick() then activate(i) end end)
		local plus=button(deck,"Learn"..key,8+(i-1)%4*109+82,36+math.floor((i-1)/4)*76,22,19)
		plus.Text="+";plus.TextColor3=View.Gold;plus.ZIndex=b.ZIndex+1
		plus.Visible=false;upgrades[i]=plus
		plus.Activated:Connect(function() if Pointer.hudClick() then upgrade(i) end end)
	end
	player.CharacterRemoving:Connect(hide)
	Input.WindowFocusReleased:Connect(hide)
	player:GetAttributeChangedSignal("HeroId"):Connect(hide)
	local nextAt=0
	Run.Heartbeat:Connect(function()
		if os.clock()<nextAt then return end;nextAt=os.clock()+.12
		local nagato=player:GetAttribute("HeroId")==hero
		for i,b in pageButtons do
			b.Visible=nagato
			local id=if nagato then directAction(i) else nil
			if id then
				local spell=Kakashi.Spells[id]
				if b:GetAttribute("AbilityId")~=id then
					b:SetAttribute("AbilityId",id)
					local icon=b:FindFirstChild("Symbol") :: Frame
					icon:ClearAllChildren();Icons.draw(icon,id)
				end
				local title=b:FindFirstChild("Name") :: TextLabel
				title.Text=spell.name
				local learn=b:FindFirstChild("Learn") :: TextButton
				learn.Visible=canLearn(id)
				if tooltip.hovered(b) then tooltip.show(b,tostring(i),"Какаши",spell.name,spell.hint,Controller.Cost(id).." чакры",Controller.AbilityUnavailable(id) or (if spell.target=="Enemy" then "ЛКМ — выбрать врага" else "Нажмите "..i)) end
			end
			if nagato then
				local remaining,duration=Controller.Cooldown(id or D.Groups[i].ids[1])
				CooldownOverlay.update(b:FindFirstChild("Symbol") :: Frame,remaining,duration)
			end
			local activeEye=nagato and hero=="Kakashi" and i==5 and player.Character~=nil and player.Character:GetAttribute("KakashiEyeActive")==true
			b.BackgroundColor3=if (deck.Visible and i==page) or activeEye then Color3.fromRGB(87,59,104) else View.Card
		end
		if not deck.Visible then return end
		if not nagato or blocked() then hide();return end
		for i,b in spells do
			local id=D.Groups[page].ids[i]
			if not id then continue end
			upgrades[i].Visible=canLearn(id)
			local spell=D.Spells[id]
			local remaining,duration=Controller.Cooldown(id)
			CooldownOverlay.update(b:FindFirstChild("Symbol") :: Frame,remaining,duration)
			local reason=Controller.AbilityUnavailable(id)
			local status=if remaining>0 then math.ceil(remaining).." с" elseif reason then reason elseif spell.target=="Self" then "Сразу" else "ЛКМ — цель"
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
		if hero=="Nagato" and ctrl and key=="Six" then
			Learning.TryLearn("NagatoRinnegan")
			return true
		end
		if ctrl then
			local i=table.find(keys,key)
			if deck.Visible and i then upgrade(i);return true end
			return false
		end
		local group=table.find(D.GroupKeys,key);if group then toggleGroup(group,true);return true end
		if not deck.Visible then return false end
		local i=table.find(keys,key);if i then if D.Groups[page].ids[i] then activate(i) end;return true end
		if key=="Escape" then hide();return true end
		return false
	end}
end
return Book
