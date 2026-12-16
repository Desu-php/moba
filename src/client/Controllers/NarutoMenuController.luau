--!strict
local Extras=require(game.ReplicatedStorage.Shared.Abilities.NarutoExtraCatalog)
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Menu=require(game.ReplicatedStorage.Shared.Abilities.NarutoMenu)
local Controller=require(script.Parent.AbilityController)
local View=require(script.Parent.MobaHUDView)
local Icons=require(script.Parent.HUDIcons)
local CooldownOverlay=require(script.Parent.CooldownOverlay)
local Pointer=require(script.Parent.AbilityPointerInput)
local Tooltip=require(script.Parent.AbilityTooltip)
local Descriptions:{[string]:string}=require(script.Parent.AbilityDescriptions)
local M={}
function M.context():Menu.Context
 local p=Players.LocalPlayer;local c=p.Character;local state=p:FindFirstChild("HeroState")
 local function rank(id:string):number return if state then (state:GetAttribute("Rank_"..id) or 0) :: number else 0 end
 local function n(id:string):number return if c then (c:GetAttribute(id) or 0) :: number else 0 end
 return {rasengan=rank("Rasengan"),clones=rank("ShadowClones"),gama=rank("Gamakichi"),sageRank=rank("SageMode"),kcmRank=if c and c:GetAttribute("KcmActive")==true then n("KcmRank") else math.min(2,rank("KCM")),
  level=if state then (state:GetAttribute("Level") or 1) :: number else 1,
  sage=c~=nil and c:GetAttribute("SageTechniquesReady")==true,kcm=c~=nil and c:GetAttribute("KcmActive")==true,
  kurama=c~=nil and c:GetAttribute("KuramaActive")==true,held=c~=nil and c:GetAttribute("RasenganHeld")==true,
  variant=if c then tostring(c:GetAttribute("RasenganVariant") or "") else "",adult=c~=nil and c:GetAttribute("GamakichiAdult")==true,meditation=n("MeditationCloneCount"),
  phase=if c then tostring(c:GetAttribute("RasenganPhase") or "") else "",enlarged=n("RasenshurikenUpgradeBase")>0,
  headReady=n("KuramaHeadReadyUntil")>workspace:GetServerTimeNow(),cloakCount=n("ChakraCloakCount"),threeHead=c~=nil and c:GetAttribute("KuramaThreeHeadActive")==true}
end
function M.new(panel:Frame,blocked:()->boolean)
 local player=Players.LocalPlayer;local open:number?=nil
 local deck=View.frame(panel,"NarutoChoices",UDim2.fromOffset(450,148),UDim2.fromOffset(240,-156));deck.Visible=false;View.border(deck,View.Gold)
 local title=View.label(deck,"Title",UDim2.fromOffset(400,24),UDim2.fromOffset(8,3),13)
 local tooltip=Tooltip.new(panel,blocked)
 local buttons:{[string]:TextButton}={}
 local function hide()
  if open and player:GetAttribute("AbilityFamily")==Menu.Groups[open] then player:SetAttribute("AbilityFamily",nil) end
  open=nil;deck.Visible=false
 end
 local function activate(key:string)
  if not open or blocked() or player:GetAttribute("HeroId")~="OrangeNinja" then return end
  local entry=Menu.resolve(open,key,M.context());if not entry then return end
  Controller.CancelCloneCommand()
  if entry.quick then Controller.QuickCast(entry.quick)
  elseif entry.command then Controller.Command(entry.command)
  else Controller.TryCast(entry.id) end
 end
 for _,key in Menu.Keys do
  local b=Instance.new("TextButton");b.Name=key;b.Text="";b.Size=UDim2.fromOffset(102,78);b.BackgroundColor3=View.Card;b.Parent=deck;buttons[key]=b
  View.frame(b,"Symbol",UDim2.fromOffset(38,38),UDim2.fromOffset(32,1))
  local name=View.label(b,"Name",UDim2.fromOffset(100,25),UDim2.fromOffset(1,38),10);name.TextWrapped=true
  View.label(b,"Status",UDim2.fromOffset(100,16),UDim2.fromOffset(1,62),10)
  b.Activated:Connect(function() if Pointer.hudClick() then activate(key) end end)
 end
 player.CharacterRemoving:Connect(hide);player:GetAttributeChangedSignal("HeroId"):Connect(hide)
 local nextUpdate=0
 Run.Heartbeat:Connect(function()
  if not open then return end
  if player:GetAttribute("HeroId")~="OrangeNinja" then hide();return end
  -- A modal can intercept input temporarily without discarding the selected book.
  deck.Visible=not blocked()
  if not deck.Visible then return end
  local now=workspace:GetServerTimeNow();if now<nextUpdate then return end;nextUpdate=now+.05
  local context=M.context();local entries=Menu.entries(open,context);local c=player.Character
  local selected=Controller.SelectedAbility();local selectedVisible=false
  local shown:{[string]:boolean}={}
  for i,entry in entries do
   shown[entry.key]=true
   local b=buttons[entry.key];b.Visible=true;b.Position=UDim2.fromOffset(8+((i-1)%4)*110,30+math.floor((i-1)/4)*82)
   if b:GetAttribute("AbilityId")~=entry.id then
    b:SetAttribute("AbilityId",entry.id);local symbol=b:FindFirstChild("Symbol") :: Frame;symbol:ClearAllChildren();Icons.draw(symbol,entry.id)
   end
   b:SetAttribute("Command",entry.command);
   (b:FindFirstChild("Name") :: TextLabel).Text=entry.key.." · "..entry.name
   local reason:string?;local remaining:number;local cost:number;local duration:number
   if entry.quick then reason,remaining,cost,duration=Controller.QuickStatus(entry.quick)
   else reason=Controller.AbilityUnavailable(entry.id);remaining,duration=Controller.Cooldown(entry.id);cost=Controller.Cost(entry.id) end
   CooldownOverlay.update(b:FindFirstChild("Symbol") :: Frame,remaining,duration)
   local active=c~=nil and ((entry.id=="SageMode" and c:GetAttribute("SagePhase")=="Active") or (entry.id=="KuramaForm" and context.kurama))
   local charge=entry.quick~=nil and context.held and (context.variant==entry.quick or (entry.quick=="Odama" and context.variant=="KcmRasenganBook"))
   local costText=if Extras[entry.id] and Extras[entry.id].chakra>0 then Extras[entry.id].chakra.." чакры Курамы" elseif entry.id=="KCM" or entry.id=="KuramaConvert" then "200 чакры Курамы" elseif entry.id=="KuramaForm" then "2500 чакры Курамы" elseif cost==0 then "Без затрат" else cost.." маны"
   local status=b:FindFirstChild("Status") :: TextLabel
   status.Text=if active then "АКТИВЕН" elseif charge then (if c and c:GetAttribute("RasenganPhase")=="Preparing" then "ПОДГОТОВКА" else "ЗАРЯД В РУКЕ") elseif selected==entry.id and not entry.command then "ЛКМ — цель" elseif remaining>0 then "" elseif reason then "Закрыто" else costText
   status.TextColor3=if active or (not reason and remaining<=0) then Color3.fromRGB(120,224,158) else View.Gold
   if reason and remaining<=0 and context.kcm and open==1 and not entry.quick and not context.held then status.Text="Сначала Q" end
   if context.variant=="KcmRasenganBook" and (entry.id=="RasenKyugan" or entry.id=="RasenRampage") then status.Text="Только после Q" end
   if tooltip.hovered(b) then
    tooltip.show(b,entry.key,Menu.Names[open],entry.name,Descriptions[entry.id] or entry.name,costText,reason or status.Text)
   end
   if selected==entry.id then selectedVisible=true end
  end
  for key,b in buttons do if not shown[key] then b.Visible=false end end
  if selected and not selectedVisible then Controller.CancelCloneCommand() end
  local height=116+82*math.max(0,math.ceil(#entries/4)-1);deck.Size=UDim2.fromOffset(450,height);deck.Position=UDim2.fromOffset(240,-height-8)
  title.Text=Menu.Names[open]
  if open==1 and context.kcm and not context.held then title.Text="РАСЕНГАНЫ  ·  Q для подготовки техник Курамы"
  elseif open==5 and context.kcm and context.kcmRank>=2 then
   title.Text=if context.headReady then "H  ·  ВЫСТРЕЛ ПО ПРИЦЕЛУ" else "КУРАМА  ·  Прицелься и дважды нажми H за 0,5 с"
  end
 end)
 return {close=hide,toggle=function(index:number)
  if open==index then Controller.CancelCloneCommand();hide()
  elseif not blocked() and player:GetAttribute("HeroId")=="OrangeNinja" then
   Controller.CancelCloneCommand();open=index;deck.Visible=true;nextUpdate=0;player:SetAttribute("AbilityFamily",Menu.Groups[index])
  end
 end,input=function(key:string):boolean
  if not open then return false end
  if table.find(Menu.Keys,key) then activate(key);return true end
  return false
 end}
end
return M
