--!strict
-- One shared deck owns lightning, fire and eyes; only one can be open.
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local Shared=game.ReplicatedStorage.Shared
local Menu=require(Shared.Abilities.SasukeLightningMenu)
local FireMenu=require(Shared.Abilities.SasukeFireMenu)
local EyesMenu=require(Shared.Abilities.SasukeEyesMenu)
local Controller=require(script.Parent.AbilityController)
local View=require(script.Parent.MobaHUDView)
local Icons=require(script.Parent.HUDIcons)
local CooldownOverlay=require(script.Parent.CooldownOverlay)
local Pointer=require(script.Parent.AbilityPointerInput)
local M={}
function M.new(panel:Frame,blocked:()->boolean)
 local player=Players.LocalPlayer
 local open:string?=nil
 local deck=View.frame(panel,"FamilyChoices",UDim2.fromOffset(450,148),UDim2.fromOffset(240,-156))
 deck.Visible=false;View.border(deck,View.Gold)
 local title=View.label(deck,"Title",UDim2.fromOffset(370,24),UDim2.fromOffset(8,3),13)
 title.Text="МОЛНИЯ"
 local close=Instance.new("TextButton");close.Name="Close";close.Text="×";close.Size=UDim2.fromOffset(28,24);close.Position=UDim2.fromOffset(416,3);close.Parent=deck
 local buttons:{[string]:TextButton}={}
 local function held():boolean local c=player.Character;return c~=nil and c:GetAttribute("ChidoriHeld")==true end
 local function eyeRank():number
  local state=player:FindFirstChild("HeroState")
  return if state then (state:GetAttribute("Rank_SasukeEyes") or 0) :: number else 0
 end
 local function resolve(key:string):string?
  if open=="Eyes" then
   local c=player.Character
   return EyesMenu.resolve(key,eyeRank(),if c then (c:GetAttribute("SusanooForm") or 0) :: number else 0)
  end
  if open=="Fire" then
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
 for i,key in EyesMenu.Keys do
  local b=Instance.new("TextButton");b.Name=key;b.Text="";b.Size=UDim2.fromOffset(102,78);b.Position=UDim2.fromOffset(8+((i-1)%4)*110,30+math.floor((i-1)/4)*82);b.BackgroundColor3=View.Card;b.Parent=deck;buttons[key]=b
  View.frame(b,"Symbol",UDim2.fromOffset(40,40),UDim2.fromOffset(31,0))
  local name=View.label(b,"Name",UDim2.fromOffset(100,20),UDim2.fromOffset(1,40),11)
  View.label(b,"Status",UDim2.fromOffset(100,18),UDim2.fromOffset(1,60),10)
  name.Text=key
  b.Activated:Connect(function() if Pointer.hudClick() then activate(key) end end)
 end
 close.Activated:Connect(function() if Pointer.hudClick() then Controller.CancelCloneCommand();hide() end end)
 player.CharacterRemoving:Connect(hide)
 player:GetAttributeChangedSignal("HeroId"):Connect(hide)
 local nextUpdate=0
 Run.Heartbeat:Connect(function()
  if not open then return end
  if blocked() or complete() then hide();return end
  local now=workspace:GetServerTimeNow();if now<nextUpdate then return end;nextUpdate=now+.05
  local charged=held()
  local c=player.Character
  local nowReady=if c then (c:GetAttribute("KirinReadyAt") or 0) :: number else 0
  local untilAt=if c then (c:GetAttribute("KirinUntil") or 0) :: number else 0
  local preparing=open=="Fire" and untilAt>now and now<nowReady
  local selected=Controller.SelectedAbility()
  if not charged and (selected=="ChidoriSenbon" or selected=="ChidoriEiso") then Controller.CancelCloneCommand() end
  if selected=="Kirin" and untilAt<=now then Controller.CancelCloneCommand() end
  local visibleCount=0
  for _,key in EyesMenu.Keys do
   local b=buttons[key]
   local id=resolve(key);b.Visible=id~=nil and Controller.IsUnlocked(id)
   if not id or not b.Visible then continue end
   visibleCount+=1
   b.Position=UDim2.fromOffset(8+((visibleCount-1)%4)*110,30+math.floor((visibleCount-1)/4)*82)
   if b:GetAttribute("AbilityId")~=id then
    b:SetAttribute("AbilityId",id);local symbol=b:FindFirstChild("Symbol") :: Frame;symbol:ClearAllChildren();Icons.draw(symbol,id)
   end
   (b:FindFirstChild("Name") :: TextLabel).Text=key.." · "..(if open=="Eyes" then EyesMenu.shortName(key) elseif open=="Fire" then (if key=="Q" then "Гокакью" elseif key=="E" then "Хосенка" elseif preparing then "Подготовка" elseif id=="Kirin" then "Кирин" else "Готовить Кирин") elseif key=="Q" then (if charged then "Сенбон" else "Чидори") elseif key=="E" then "Нагаши" elseif key=="R" then "Меч молнии" else "Эйсо")
   local reason=Controller.AbilityUnavailable(id);local remaining,duration=Controller.Cooldown(id)
   CooldownOverlay.update(b:FindFirstChild("Symbol") :: Frame,remaining,duration)
   local cancelling=id=="ChidoriNagashi" and c~=nil and ((c:GetAttribute("NagashiUntil") or 0) :: number)>now
   local active=c~=nil and ((id=="ChidoriKatana" and ((c:GetAttribute("SasukeKatanaUntil") or 0) :: number)>now) or (id=="SusanooRibs" and c:GetAttribute("SusanooForm")==1) or (id=="Susanoo" and c:GetAttribute("SusanooForm")==2) or (id=="CompleteSusanoo" and c:GetAttribute("SusanooForm")==3));
   (b:FindFirstChild("Status") :: TextLabel).Text=if key=="R" and preparing then string.format("%.1f с",math.max(0,nowReady-now)) elseif cancelling then "ОСТАНОВИТЬ" elseif active then "АКТИВЕН" elseif Controller.SelectedAbility()==id then "ЛКМ — цель" elseif remaining>0 then "" elseif reason then "Закрыто" else Controller.Cost(id).." чакры"
  end
  local height=116+82*math.max(0,math.ceil(visibleCount/4)-1)
  deck.Size=UDim2.fromOffset(450,height);deck.Position=UDim2.fromOffset(240,-height-8)
 end)
 return {
  close=hide,
  toggle=function(family:string)
   if open==family then Controller.CancelCloneCommand();hide()
   elseif not blocked() and not complete() and player:GetAttribute("HeroId")=="Sasuke" then
    Controller.CancelCloneCommand();open=family;deck.Visible=true;nextUpdate=0
    title.Text=if family=="Eyes" then "ТЕХНИКИ ГЛАЗ" elseif family=="Fire" then "КАТОН" else "МОЛНИЯ"
    player:SetAttribute("AbilityFamily",family)
   end
  end,
  input=function(key:string):boolean
   if not open then return false end
   if key=="Escape" then Controller.CancelCloneCommand();hide();return true end
   if table.find(EyesMenu.Keys,key) then activate(key);return true end
   return false
  end,
 }
end
return M
