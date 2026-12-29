--!strict
local I18n = require(script.Parent.Parent.Localization)
-- One shared deck owns lightning, fire and eyes; only one can be open.
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Shared=game.ReplicatedStorage.Shared
local Menu=require(Shared.Abilities.SasukeLightningMenu)
local FireMenu=require(Shared.Abilities.SasukeFireMenu)
local EyesMenu=require(Shared.Abilities.SasukeEyesMenu)
local Sasuke=require(Shared.Abilities.SasukeDefinitions)
local Controller=require(script.Parent.AbilityController)
local View=require(script.Parent.MobaHUDView)
local Icons=require(script.Parent.HUDIcons)
local CooldownOverlay=require(script.Parent.CooldownOverlay)
local Pointer=require(script.Parent.AbilityPointerInput)
local Tooltip=require(script.Parent.AbilityTooltip)
local M={}
function M.new(panel:Frame,blocked:()->boolean,tooltip:Tooltip.Card)
 local player=Players.LocalPlayer
 local open:string?=nil
 local deck=View.frame(panel,"FamilyChoices",UDim2.new(),UDim2.new())
 deck.Visible=false
 local title=View.label(deck,"Title",UDim2.new(),UDim2.new(),13)
 local dock=require(script.Parent.NagatoBookController).dock(panel,deck,title)
 I18n.set(title, "МОЛНИЯ")
 local buttons:{[string]:TextButton}={}
 local function held():boolean local c=player.Character;return c~=nil and c:GetAttribute("ChidoriHeld")==true end
 local function eyeRank():number
  local state=player:FindFirstChild("HeroState")
  return if state then (state:GetAttribute("Rank_SasukeEyes") or 0) :: number else 0
 end
 local function resolve(key:string,family:string?):string?
  local mode=family or open
  if mode=="Eyes" then
   local c=player.Character
   return EyesMenu.resolve(key,eyeRank(),if c then (c:GetAttribute("SusanooForm") or 0) :: number else 0)
  end
  if mode=="Fire" then
   local c=player.Character
   return FireMenu.resolve(key,if c then (c:GetAttribute("KirinReadyAt") or 0) :: number else 0,if c then (c:GetAttribute("KirinUntil") or 0) :: number else 0,workspace:GetServerTimeNow())
  end
  return Menu.resolve(key,held())
 end
 local function hide()
  if open and player:GetAttribute("AbilityFamily")==open then player:SetAttribute("AbilityFamily",nil) end
  open=nil;deck.Visible=false
 end
 local function complete():boolean
  local c=player.Character;return c~=nil and ((c:GetAttribute("SusanooForm") or 0) :: number)>=3
 end
 local function activate(key:string)
  if blocked() or complete() or not open or player:GetAttribute("HeroId")~="Sasuke" then return end
  local id=resolve(key);if not id or not Controller.IsUnlocked(id) then return end
  Controller.CancelCloneCommand();Controller.TryCast(id)
 end
 for _,key in EyesMenu.Keys do
  local b=View.bookSkill(deck,key)
  buttons[key]=b
  b.Activated:Connect(function() if Pointer.hudClick() then activate(key) end end)
 end
 player.CharacterRemoving:Connect(hide)
 player:GetAttributeChangedSignal("HeroId"):Connect(hide)
 local nextUpdate=0
 local function refresh()
  if not open then return end
  if complete() then hide();return end
  deck.Visible=not blocked()
  if not deck.Visible then return end
  local now=workspace:GetServerTimeNow();if now<nextUpdate then return end;nextUpdate=now+.05
  local charged=held()
  local c=player.Character
  local nowReady=if c then (c:GetAttribute("KirinReadyAt") or 0) :: number else 0
  local untilAt=if c then (c:GetAttribute("KirinUntil") or 0) :: number else 0
  local preparing=open=="Fire" and untilAt>now and now<nowReady
  local selected=Controller.SelectedAbility()
  if not charged and (selected=="ChidoriSenbon" or selected=="ChidoriEiso") then Controller.CancelCloneCommand() end
  if selected=="Kirin" and untilAt<=now then Controller.CancelCloneCommand() end
  local visible:{TextButton}={}
  for _,key in EyesMenu.Keys do
   local b=buttons[key]
   local id=resolve(key);b.Visible=id~=nil and Controller.IsUnlocked(id)
   if not id or not b.Visible then continue end
   table.insert(visible,b)
   Icons.update(b,"Sasuke",id)
   local spell=Sasuke.Spells[id]
   local name=b:FindFirstChild("Name") :: TextLabel
   I18n.set(name, spell.name)
   local reason=Controller.AbilityUnavailable(id);local remaining,duration=Controller.Cooldown(id)
   CooldownOverlay.update(b:FindFirstChild("Symbol") :: Frame,remaining,duration)
   local cancelling=c~=nil and ((id=="ChidoriNagashi" and ((c:GetAttribute("NagashiUntil") or 0) :: number)>now)
    or ((id=="SasukeFireball" or id=="PhoenixFlowers") and c:GetAttribute("SasukeFireId")==id and ((c:GetAttribute("SasukeFireUntil") or 0) :: number)>now)
    or (id=="SusanooRibs" and c:GetAttribute("SusanooForm")==1))
   local redirect=id=="Amaterasu" and c~=nil and ((c:GetAttribute("AmaterasuControlUntil") or 0) :: number)>now
   local active=c~=nil and ((id=="ChidoriKatana" and ((c:GetAttribute("SasukeKatanaUntil") or 0) :: number)>now)
    or (id=="Susanoo" and c:GetAttribute("SusanooForm")==2))
   local timer=if key=="R" and preparing then string.format("%.1f с",nowReady-now) elseif id=="Kirin" then math.ceil(untilAt-now).." с" else nil
   local aiming=selected==id
   local cost=Controller.Cost(id)
   local disabled=reason~=nil or remaining>0
   View.skillState(b,active or cancelling or redirect or timer~=nil,aiming,false,0,disabled)
   local caption=b:FindFirstChild("Caption") :: TextLabel
   local action=if aiming then "Цель" elseif cancelling then "Стоп" elseif redirect then "Навести" elseif active then "Активен" else timer
   I18n.set(caption, action or (if cost>0 then tostring(cost) elseif disabled then "—" else "Готово"))
   caption.TextColor3=if action then View.Gold else Color3.fromRGB(137,205,246)
   local status=b:FindFirstChild("Status") :: TextLabel
   I18n.set(status, if timer and preparing then "Подготовка · "..timer elseif aiming then "ЛКМ — цель" elseif reason then reason
    elseif cancelling then key.." — остановить" elseif redirect then key.." — сменить цель" elseif active then "Активен"
    elseif timer then "Применить в течение "..timer elseif remaining>0 then "Перезарядка · "..math.ceil(remaining).." с" else "Нажмите "..key)
   if tooltip.hovered(b) then
    tooltip.show(b,key,I18n.source(name),spell.description,if cost>0 then cost.." чакры" else "Без затрат",I18n.source(status),id)
   end
  end
  dock(visible)
 end
 Run.Heartbeat:Connect(refresh)
 return {
  resolve=resolve,
  close=hide,
  toggle=function(family:string)
   if open==family then Controller.CancelCloneCommand();hide()
   elseif not blocked() and not complete() and player:GetAttribute("HeroId")=="Sasuke" then
    Controller.CancelCloneCommand();open=family;deck.Visible=true;nextUpdate=0
    I18n.set(title, if family=="Eyes" then "ТЕХНИКИ ГЛАЗ" elseif family=="Fire" then "КАТОН" else "МОЛНИЯ")
    player:SetAttribute("AbilityFamily",family)
    refresh()
   end
  end,
  input=function(key:string):boolean
   if not open then return false end
   if table.find(EyesMenu.Keys,key) then activate(key);return true end
   return false
  end,
 }
end
return M
