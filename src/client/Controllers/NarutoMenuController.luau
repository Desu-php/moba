--!strict
local I18n = require(script.Parent.Parent.Localization)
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
local Touch=require(script.Parent.TouchSkills)
local Descriptions=require(script.Parent.AbilityDescriptions) :: {[string]:string}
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
 local prompt=panel:WaitForChild("AbilityStatus") :: TextLabel
 local item=panel:WaitForChild("ItemTooltip") :: TextLabel
 local tip=View.frame(panel,"CloneComboTip",UDim2.fromOffset(296,64),UDim2.new(.5,0,0,-8))
 tip.AnchorPoint=Vector2.new(.5,1);tip.Visible=false;View.round(tip,8);tip.BackgroundColor3=View.Ink;View.border(tip,View.Brass)
 local keys=View.label(tip,"Keys",UDim2.fromOffset(84,20),UDim2.fromOffset(8,5),14)
 keys.BackgroundTransparency=0;keys.BackgroundColor3=View.Card;keys.Font=Enum.Font.GothamBold
 I18n.set(keys, Descriptions.CloneComboKeys);keys.TextColor3=View.Gold
 local heading=View.label(tip,"Title",UDim2.fromOffset(186,20),UDim2.fromOffset(100,5),14)
 heading.TextXAlignment=Enum.TextXAlignment.Left;heading.Font=Enum.Font.GothamBold
 I18n.set(heading, "Клоны с Расенганом")
 local body=View.label(tip,"Steps",UDim2.fromOffset(278,34),UDim2.fromOffset(9,26),13)
 I18n.set(body, Descriptions.CloneComboSteps);body.TextXAlignment=Enum.TextXAlignment.Left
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
  tip.Visible=ready and not Touch.busy() and not prompt.Visible and not item.Visible and not deck.Visible and not blocked() and not Controller.SelectedAbility() and not Controller.Rejection() and Rounds.Accepts(Rounds.Current())
  if not tip.Visible then return end
  I18n.set(keys, if Touch.enabled() then "Комбо" else Descriptions.CloneComboKeys)
  I18n.set(body, if Touch.enabled() then "Заряди Расенган, призови клонов и держи заряд до их появления." else Descriptions.CloneComboSteps)
  remaining-=dt
  if remaining<=0 then tip.Visible=false end
 end
end
function M.new(panel:Frame,blocked:()->boolean,tooltip:Tooltip.Card)
 local player=Players.LocalPlayer;local open:number?=nil
 local deck=View.frame(panel,"NarutoChoices",UDim2.new(),UDim2.new());deck.Visible=false
 local title=View.label(deck,"Title",UDim2.new(),UDim2.new(),13)
 local dock=require(script.Parent.NagatoBookController).dock(panel,deck,title)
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
  local b=View.bookSkill(deck,key)
  buttons[key]=b
  b.Activated:Connect(function() if Pointer.hudClick() then activate(key) end end)
 end
 player.CharacterRemoving:Connect(hide);player:GetAttributeChangedSignal("HeroId"):Connect(hide)
 local updateTip=cloneTip(panel,deck,blocked)
 local elapsed=.05
 local function refresh(dt:number)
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
  local visible:{TextButton}={}
  for _,entry in entries do
   shown[entry.key]=true
   local b=buttons[entry.key];b.Visible=true
   table.insert(visible,b)
   Icons.update(b,"OrangeNinja",entry.id)
   b:SetAttribute("Command",entry.command);
   I18n.set((b:FindFirstChild("Name") :: TextLabel), entry.name)
   local reason:string?;local remaining:number;local cost:number;local duration:number
   if entry.quick then reason,remaining,cost,duration=Controller.QuickStatus(entry.quick)
   else reason=Controller.AbilityUnavailable(entry.id);remaining,duration=Controller.Cooldown(entry.id);cost=Controller.Cost(entry.id) end
   CooldownOverlay.update(b:FindFirstChild("Symbol") :: Frame,remaining,duration)
   local active=c~=nil and ((entry.id=="SageMode" and c:GetAttribute("SagePhase")=="Active") or (entry.id=="KuramaForm" and context.kurama))
   local preparing=entry.quick~=nil and Controller.PreparingQuickCast(entry.quick)
   local charge=entry.quick~=nil and context.held and (context.variant==entry.quick or (entry.quick=="Odama" and context.variant=="KcmRasenganBook"))
   local foxCost=if Extras[entry.id] then Extras[entry.id].chakra elseif entry.id=="KCM" or entry.id=="KuramaConvert" then 200 elseif entry.id=="KuramaForm" then 2500 else 0
   local costText=if foxCost>0 then foxCost.." чакры Курамы" elseif cost==0 then "Без затрат" else cost.." маны"
   local aiming=selected==entry.id and not entry.command
   local forming=preparing or (charge and context.phase=="Preparing")
   local disabled=reason~=nil or remaining>0
   View.skillState(b,active or forming or charge,aiming,false,0,disabled)
   local caption=b:FindFirstChild("Caption") :: TextLabel
   local action=if aiming then "Цель" elseif forming then "Зарядка" elseif charge then "Заряд" elseif active then "Активен"
    elseif entry.id=="KcmCancel" then "Выход" elseif entry.id=="ChakraCloakCancel" then "Снять"
    elseif entry.id=="PlanetaryRasenganAim" then "Навести" else nil
   I18n.set(caption, action or (if foxCost>0 then tostring(foxCost) elseif cost>0 then tostring(cost) elseif disabled then "—" else "Готово"))
   caption.TextColor3=if action then View.Gold elseif foxCost>0 then Color3.fromRGB(255,170,86) else Color3.fromRGB(137,205,246)
   local status=b:FindFirstChild("Status") :: TextLabel
   I18n.set(status, if aiming then "ЛКМ — цель" elseif forming then "Подготовка" elseif charge then "Заряд в руке" elseif active then "Активен"
    elseif reason then reason elseif remaining>0 then "Перезарядка · "..math.ceil(remaining).." с" else "Нажмите "..entry.key)
   if tooltip.hovered(b) then
    tooltip.show(b,entry.key,entry.name,Descriptions[entry.id] or entry.name,costText,I18n.source(status),entry.id)
   end
   if selected==entry.id then selectedVisible=true end
  end
  for key,b in buttons do if not shown[key] then b.Visible=false end end
  if selected and not selectedVisible then Controller.CancelCloneCommand() end
  I18n.set(title, Menu.Names[open])
  if compact then I18n.set(title, if not context.held then "РАСЕНГАНЫ  ·  Автоподготовка" elseif context.kcm then "РАСЕНГАНЫ  ·  KCM" else "РАСЕНГАНЫ  ·  Мудрец")
  elseif open==5 and context.kcm and context.kcmRank>=2 then
   I18n.set(title, "КУРАМА  ·  H → ЛКМ для Бомбы хвостатого")
  end
  dock(visible)
 end
 Run.Heartbeat:Connect(refresh)
 return {close=hide,toggle=function(index:number)
  if open==index then Controller.CancelCloneCommand();hide()
  elseif not blocked() and player:GetAttribute("HeroId")=="OrangeNinja" then
   Controller.CancelCloneCommand();open=index;deck.Visible=true;elapsed=.05;player:SetAttribute("AbilityFamily",Menu.Groups[index])
   refresh(0)
  end
 end,input=function(key:string):boolean
  if not open then return false end
  if table.find(Menu.Keys,key) then activate(key);return true end
  return false
 end}
end
return M
