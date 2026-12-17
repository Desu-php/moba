--!strict
local Extras=require(game.ReplicatedStorage.Shared.Abilities.NarutoExtraCatalog)
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Menu=require(game.ReplicatedStorage.Shared.Abilities.NarutoMenu)
local Controller=require(script.Parent.AbilityController)
local Rounds=require(script.Parent.RoundController)
local View=require(script.Parent.MobaHUDView)
local Icons=require(script.Parent.HUDIcons)
local CooldownOverlay=require(script.Parent.CooldownOverlay)
local Pointer=require(script.Parent.AbilityPointerInput)
local Tooltip=require(script.Parent.AbilityTooltip)
local Descriptions:{[string]:string}=require(script.Parent.AbilityDescriptions)
local bookSlots:{[string]:number}={Q=1,E=2,R=3,T=4,F=5,G=6,Z=7,X=8}
local M={}
function M.context():Menu.Context
 local p=Players.LocalPlayer;local c=p.Character;local state=p:FindFirstChild("HeroState")
 local function rank(id:string):number return if state then (state:GetAttribute("Rank_"..id) or 0) :: number else 0 end
 local function n(id:string):number return if c then (c:GetAttribute(id) or 0) :: number else 0 end
 return {rasengan=rank("Rasengan"),clones=rank("ShadowClones"),sageRank=rank("SageMode"),kcmRank=if c and c:GetAttribute("KcmActive")==true then n("KcmRank") else math.min(2,rank("KCM")),
  level=if state then (state:GetAttribute("Level") or 1) :: number else 1,
  sage=c~=nil and c:GetAttribute("SageTechniquesReady")==true,kcm=c~=nil and c:GetAttribute("KcmActive")==true,
  kurama=c~=nil and c:GetAttribute("KuramaActive")==true,held=c~=nil and c:GetAttribute("RasenganHeld")==true,
  variant=if c then tostring(c:GetAttribute("RasenganVariant") or "") else "",meditation=n("MeditationCloneCount"),
  phase=if c then tostring(c:GetAttribute("RasenganPhase") or "") else "",enlarged=n("RasenshurikenUpgradeBase")>0,
  cloakCount=n("ChakraCloakCount"),threeHead=c~=nil and c:GetAttribute("KuramaThreeHeadActive")==true}
end
-- Show the combo once per round, counting only time the player can read it.
local function cloneTip(panel:Frame,deck:Frame,blocked:()->boolean)
 local tip=View.frame(panel,"CloneComboTip",UDim2.fromOffset(450,78),UDim2.fromOffset(240,-8))
 tip.AnchorPoint=Vector2.new(0,1);tip.Visible=false;View.border(tip,View.Gold)
 local keys=View.label(tip,"Keys",UDim2.fromOffset(126,28),UDim2.fromOffset(10,4),19)
 keys.BackgroundTransparency=0;keys.BackgroundColor3=View.Card;keys.Font=Enum.Font.GothamBold
 keys.Text=Descriptions.CloneComboKeys;keys.TextColor3=View.Gold
 local heading=View.label(tip,"Title",UDim2.fromOffset(290,28),UDim2.fromOffset(148,4),17)
 heading.TextXAlignment=Enum.TextXAlignment.Left;heading.Font=Enum.Font.GothamBold
 heading.Text="Клоны с Расенганом"
 local body=View.label(tip,"Steps",UDim2.fromOffset(426,40),UDim2.fromOffset(12,33),16)
 body.Text=Descriptions.CloneComboSteps;body.TextXAlignment=Enum.TextXAlignment.Left
 body.TextWrapped=true;body.TextTruncate=Enum.TextTruncate.None
 local remaining=12
 Rounds.Watch(function() remaining=12;tip.Visible=false end)
 return function(dt:number)
  if remaining<=0 then return end
  local p=Players.LocalPlayer
  local state=p:FindFirstChild("HeroState")
  local ready=p:GetAttribute("HeroId")=="OrangeNinja" and state~=nil
   and ((state:GetAttribute("Rank_Rasengan") or 0) :: number)>0
   and ((state:GetAttribute("Rank_ShadowClones") or 0) :: number)>0
  tip.Visible=ready and not blocked() and not Controller.SelectedAbility() and Rounds.Accepts(Rounds.Current())
  if not tip.Visible then return end
  tip.Position=UDim2.fromOffset(240,if deck.Visible then deck.Position.Y.Offset-8 else -8)
  remaining-=dt
  if remaining<=0 then tip.Visible=false end
 end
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
  local hotkey=View.label(b,"Hotkey",UDim2.fromOffset(26,26),UDim2.fromOffset(2,5),17)
  hotkey.Text=key;hotkey.TextColor3=View.Gold;hotkey.Font=Enum.Font.GothamBold
  local name=View.label(b,"Name",UDim2.fromOffset(100,25),UDim2.fromOffset(1,38),11);name.TextWrapped=true
  View.label(b,"Status",UDim2.fromOffset(100,16),UDim2.fromOffset(1,62),10)
  if key=="C" then
   local symbol=b:FindFirstChild("Symbol") :: Frame
   symbol.Size=UDim2.fromOffset(24,24);symbol.Position=UDim2.fromOffset(0,0)
   hotkey.Position=UDim2.fromOffset(26,0)
   name.Position=UDim2.fromOffset(54,0);name.Size=UDim2.fromOffset(83,24)
   local status=b:FindFirstChild("Status") :: TextLabel;status.Visible=false
  end
  b.Activated:Connect(function() if Pointer.hudClick() then activate(key) end end)
 end
 player.CharacterRemoving:Connect(hide);player:GetAttributeChangedSignal("HeroId"):Connect(hide)
 local updateTip=cloneTip(panel,deck,blocked)
 local elapsed=.05
 Run.Heartbeat:Connect(function(dt)
  elapsed+=dt
  if elapsed<.05 then return end
  updateTip(elapsed);elapsed=0
  if not open then return end
  if player:GetAttribute("HeroId")~="OrangeNinja" then hide();return end
  -- A modal can intercept input temporarily without discarding the selected book.
  deck.Visible=not blocked()
  if not deck.Visible then return end
  local context=M.context();local entries=Menu.entries(open,context);local c=player.Character
  local selected=Controller.SelectedAbility();local selectedVisible=false
  local shown:{[string]:boolean}={}
  local compact=open==1 and (context.kcm or context.sage) and not context.kurama
  local lastSlot=0
  for i,entry in entries do
   shown[entry.key]=true
   local b=buttons[entry.key];b.Visible=true
   local slot=if compact then bookSlots[entry.key] or i else i
   if entry.key=="C" then
    -- Sage and KCM together retain the paired throw without a third row.
    b.Position=UDim2.fromOffset(302,2);b.Size=UDim2.fromOffset(140,25)

   else
    lastSlot=math.max(lastSlot,slot)
    b.Position=UDim2.fromOffset(8+((slot-1)%4)*110,30+math.floor((slot-1)/4)*82)
   end
   if b:GetAttribute("AbilityId")~=entry.id then
    b:SetAttribute("AbilityId",entry.id);local symbol=b:FindFirstChild("Symbol") :: Frame;symbol:ClearAllChildren();Icons.draw(symbol,entry.id)
   end
   b:SetAttribute("Command",entry.command);
   (b:FindFirstChild("Name") :: TextLabel).Text=entry.name
   local reason:string?;local remaining:number;local cost:number;local duration:number
   if entry.quick then reason,remaining,cost,duration=Controller.QuickStatus(entry.quick)
   else reason=Controller.AbilityUnavailable(entry.id);remaining,duration=Controller.Cooldown(entry.id);cost=Controller.Cost(entry.id) end
   CooldownOverlay.update(b:FindFirstChild("Symbol") :: Frame,remaining,duration)
   local active=c~=nil and ((entry.id=="SageMode" and c:GetAttribute("SagePhase")=="Active") or (entry.id=="KuramaForm" and context.kurama))
   local preparing=entry.quick~=nil and Controller.PreparingQuickCast(entry.quick)
   local charge=entry.quick~=nil and context.held and (context.variant==entry.quick or (entry.quick=="Odama" and context.variant=="KcmRasenganBook"))
   local costText=if Extras[entry.id] and Extras[entry.id].chakra>0 then Extras[entry.id].chakra.." чакры Курамы" elseif entry.id=="KCM" or entry.id=="KuramaConvert" then "200 чакры Курамы" elseif entry.id=="KuramaForm" then "2500 чакры Курамы" elseif cost==0 then "Без затрат" else cost.." маны"
   local status=b:FindFirstChild("Status") :: TextLabel
   status.Text=if active then "АКТИВЕН" elseif preparing then "ПОДГОТОВКА" elseif charge then (if c and c:GetAttribute("RasenganPhase")=="Preparing" then "ПОДГОТОВКА" else "ЗАРЯД В РУКЕ") elseif selected==entry.id and not entry.command then "ЛКМ — цель" elseif remaining>0 then "" elseif reason then "Закрыто" else costText
   status.TextColor3=if active or (not reason and remaining<=0) then Color3.fromRGB(120,224,158) else View.Gold
   if tooltip.hovered(b) then
    tooltip.show(b,entry.key,Menu.Names[open],entry.name,Descriptions[entry.id] or entry.name,costText,reason or status.Text)
   end
   if selected==entry.id then selectedVisible=true end
  end
  for key,b in buttons do if not shown[key] then b.Visible=false end end
  if selected and not selectedVisible then Controller.CancelCloneCommand() end
  local height=116+82*math.max(0,math.ceil(lastSlot/4)-1);deck.Size=UDim2.fromOffset(450,height);deck.Position=UDim2.fromOffset(240,-height-8)
  title.Text=Menu.Names[open]
  title.Size=UDim2.fromOffset(if shown.C then 284 else 400,24)
  if compact then title.Text=if not context.held then "РАСЕНГАНЫ  ·  Автоподготовка" elseif context.kcm then "РАСЕНГАНЫ  ·  KCM" else "РАСЕНГАНЫ  ·  Мудрец"
  elseif open==5 and context.kcm and context.kcmRank>=2 then
   title.Text="КУРАМА  ·  H → ЛКМ для Бомбы хвостатого"
  end
 end)
 return {close=hide,toggle=function(index:number)
  if open==index then Controller.CancelCloneCommand();hide()
  elseif not blocked() and player:GetAttribute("HeroId")=="OrangeNinja" then
   Controller.CancelCloneCommand();open=index;deck.Visible=true;elapsed=.05;player:SetAttribute("AbilityFamily",Menu.Groups[index])
  end
 end,input=function(key:string):boolean
  if not open then return false end
  if table.find(Menu.Keys,key) then activate(key);return true end
  return false
 end}
end
return M
