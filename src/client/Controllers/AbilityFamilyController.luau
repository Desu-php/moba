--!strict
-- Direct five-slot panel; keyboard and mouse share the same dispatch path.
local Players=game:GetService("Players")
local Input=game:GetService("UserInputService")
local Gui=game:GetService("GuiService")
local Run=game:GetService("RunService")
local Kit=require(game.ReplicatedStorage.Shared.Abilities.SimpleAbilityKit)
local Controller=require(script.Parent.AbilityController)
local View=require(script.Parent.MobaHUDView)
local Icons=require(script.Parent.HUDIcons)
local CooldownOverlay=require(script.Parent.CooldownOverlay)
local Lightning=require(script.Parent.SasukeLightningController)
local NarutoMenu=require(script.Parent.NarutoMenuController)
local NarutoGroups=require(game.ReplicatedStorage.Shared.Abilities.NarutoMenu)
local Progression=require(game.ReplicatedStorage.Shared.Abilities.HeroAbilityProgression)
local FireMenu=require(game.ReplicatedStorage.Shared.Abilities.SasukeFireMenu)
local LightningMenu=require(game.ReplicatedStorage.Shared.Abilities.SasukeLightningMenu)
local Eyes=require(game.ReplicatedStorage.Shared.Abilities.SasukeEyesMenu)
local Sasuke=require(game.ReplicatedStorage.Shared.Abilities.SasukeDefinitions)
local Pointer=require(script.Parent.AbilityPointerInput)
local Descriptions=require(script.Parent.AbilityDescriptions) :: {[string]:string}
local Module={}
local started=false
local function sasukeHints(family:string,c:Model,rank:number,now:number):{string}
 local hints:{string}={}
 for _,key in Eyes.Keys do
  local id:string?
  if family=="Lightning" then id=LightningMenu.resolve(key,c:GetAttribute("ChidoriHeld")==true)
  elseif family=="Fire" then id=FireMenu.resolve(key,(c:GetAttribute("KirinReadyAt") or 0) :: number,(c:GetAttribute("KirinUntil") or 0) :: number,now)
  else id=Eyes.resolve(key,rank,(c:GetAttribute("SusanooForm") or 0) :: number) end
  if id and Controller.IsUnlocked(id) then
   local name=if family=="Eyes" then Eyes.shortName(key) else Sasuke.Spells[id].name
   table.insert(hints,key.." · "..name)
  end
 end
 return hints
end
function Module.Start(panel:Frame)
 if started then return end;started=true
 local player=Players.LocalPlayer
 player:SetAttribute("AbilityFamily",nil)
 local buttons:{TextButton}={}
 local function hero():string return tostring(player:GetAttribute("HeroId")) end
 local function form():number
  local c=player.Character;local h=if c then c:FindFirstChildOfClass("Humanoid") else nil
  return if c and h and h.Health>0 and hero()=="Sasuke" then (c:GetAttribute("SusanooForm") or 0) :: number else 0
 end
 local function blocked():boolean
  local c=player.Character;local h=if c then c:FindFirstChildOfClass("Humanoid") else nil
  return not h or h.Health<=0 or Input:GetFocusedTextBox()~=nil or Gui.MenuIsOpen or player:GetAttribute("HeroSelectionOpen")==true or player:GetAttribute("ShopOpen")==true or player:GetAttribute("StatsOpen")==true or player:GetAttribute("DeveloperConsoleOpen")==true
 end
 local function action(index:number):string?
  local slot=Kit.slots(hero(),form())[index];local c=player.Character
  if not slot then return nil end
  if c and form()>=3 and index==2 then return FireMenu.resolve("R",(c:GetAttribute("KirinReadyAt") or 0) :: number,(c:GetAttribute("KirinUntil") or 0) :: number,workspace:GetServerTimeNow()) end
  return slot.id
 end
 local function wanted(index:number):string
  local state=player:FindFirstChild("HeroState")
  return Kit.quickWanted(index,if state then (state:GetAttribute("Rank_Rasengan") or 0) :: number else 0)
 end
 local tooltip=require(script.Parent.AbilityTooltip).new(panel,blocked)
 local books=require(script.Parent.NagatoBookController)
 local book=books.new(panel,blocked,"Nagato")
 local itachi=books.new(panel,blocked,"Itachi")
 local neji=books.new(panel,blocked,"Neji")
 local zabuza=books.new(panel,blocked,"Zabuza")
 local guy=books.new(panel,blocked,"Guy")
 local madara=books.new(panel,blocked,"Madara")
 local obito=books.new(panel,blocked,"Obito")
 local kakashi=books.new(panel,blocked,"Kakashi")
 local lightning=Lightning.new(panel,blocked)
 local naruto=NarutoMenu.new(panel,blocked)
 local function activate(index:number)
  local id=action(index)
  if blocked() or not id or not Controller.IsUnlocked(id) then return end
  book.close();kakashi.close();obito.close()
  if hero()=="OrangeNinja" then
   if NarutoGroups.Groups[index] then lightning.close();naruto.toggle(index);return end
  else naruto.close() end
  if hero()=="Sasuke" and form()<3 and (index==1 or index==2 or index==5) then lightning.toggle(if index==1 then "Lightning" elseif index==2 then "Fire" else "Eyes");return end
  local slot=Kit.slots(hero(),form())[index];if not slot then return end
  if slot.quick then Controller.QuickCast(wanted(index));return end
  Controller.CancelCloneCommand()
  Controller.TryCast(id)
 end
 for i=1,5 do
  local b=View.skill(panel,"AbilitySlot"..i,i)
  buttons[i]=b
  b.Activated:Connect(function() if Pointer.hudClick() then activate(i) end end)
 end
 Input.InputBegan:Connect(function(input,processed)
  if blocked() then return end
  if processed then return end
  local ctrl=Input:IsKeyDown(Enum.KeyCode.LeftControl) or Input:IsKeyDown(Enum.KeyCode.RightControl)
  local shift=Input:IsKeyDown(Enum.KeyCode.LeftShift) or Input:IsKeyDown(Enum.KeyCode.RightShift)
  if not shift and (book.input(input.KeyCode.Name,ctrl) or kakashi.input(input.KeyCode.Name,ctrl) or obito.input(input.KeyCode.Name,ctrl) or itachi.input(input.KeyCode.Name,ctrl) or zabuza.input(input.KeyCode.Name,ctrl) or neji.input(input.KeyCode.Name,ctrl) or guy.input(input.KeyCode.Name,ctrl) or madara.input(input.KeyCode.Name,ctrl)) then return end
  if ctrl then return end
  if hero()=="OrangeNinja" then
   if naruto.input(input.KeyCode.Name) then return end
   local slot=Kit.index(input.KeyCode.Name,false,hero())
   if slot then activate(slot) end
   return
  end
  if not shift and lightning.input(input.KeyCode.Name) then return end
  local index=Kit.index(input.KeyCode.Name,shift,hero())
  if index then activate(index) end
 end)
 local previousModel:Model?=nil
 local previousComplete=false
 local nextUpdate=0
 Run.Heartbeat:Connect(function()
  local now=workspace:GetServerTimeNow();if now<nextUpdate then return end;nextUpdate=now+.1
  local c=player.Character;local complete=form()>=3;local state=player:FindFirstChild("HeroState")
  if c~=previousModel or complete~=previousComplete then
   lightning.close();naruto.close();book.close();kakashi.close();obito.close();Controller.CancelCloneCommand()
   previousModel=c;previousComplete=complete
  end
  local heroId=hero()
  local slots=Kit.slots(heroId,form())
  local isNaruto=heroId=="OrangeNinja"
  local selectedId=Controller.SelectedAbility()
  for i,b in buttons do
   local slot=slots[i];local id=action(i)
   b.Visible=slot~=nil and id~=nil and Controller.IsUnlocked(id)
   local skillRank=if slot and state and b.Visible then (state:GetAttribute("Rank_"..slot.line) or 0) :: number else 0
   if slot and state then View.showRank(b,heroId,skillRank) end
   if not slot or not id or not b.Visible then continue end
   local menu=(isNaruto and NarutoGroups.Groups[i]~=nil) or (not complete and heroId=="Sasuke" and (i==1 or i==2 or i==5))
   local family=if isNaruto then NarutoGroups.Groups[i] elseif i==1 then "Lightning" elseif i==2 then "Fire" else "Eyes"
   local open=menu and player:GetAttribute("AbilityFamily")==family
   local eyeToggle=not complete and heroId=="Sasuke" and i==4
   local icon=if eyeToggle then Eyes.icon(skillRank) else id
   if b:GetAttribute("AbilityId")~=icon then
    b:SetAttribute("AbilityId",icon);local symbol=b:FindFirstChild("Symbol") :: Frame;symbol:ClearAllChildren();Icons.draw(symbol,icon)
   end
   local key=b:FindFirstChild("Key") :: TextLabel
   local name=b:FindFirstChild("Name") :: TextLabel
   key.Text=Kit.keyLabel(heroId,i)
   name.Text=if id=="CloneCommand" then "Ко мне" elseif id=="AodaGuardSelf" then "Защита Аоды" elseif eyeToggle then Eyes.name(skillRank) elseif complete and i==2 then (if id=="Kirin" then "Применить Кирин" else "Подготовить Кирин") else slot.name
   local reason:string?;local remaining:number;local duration:number
   if slot.quick then
    local quickReason,left,_,length=Controller.QuickStatus(wanted(i))
    reason,remaining,duration=quickReason,left,length
   else reason=Controller.AbilityUnavailable(id);remaining,duration=Controller.Cooldown(id) end
   CooldownOverlay.update(b:FindFirstChild("Symbol") :: Frame,remaining,duration)
   local active=c~=nil and ((eyeToggle and ((c:GetAttribute("SasukeMode") or 0) :: number)>0) or (id=="SageMode" and c:GetAttribute("SagePhase")=="Active") or (id=="KCM" and c:GetAttribute("KcmActive")==true) or (id=="Susanoo" and c:GetAttribute("SusanooForm")==2))
   local selected=selectedId==id
   local hovered=tooltip.hovered(b)
   local entries=if isNaruto and menu and (selectedId or hovered) then NarutoGroups.entries(i,NarutoMenu.context()) else nil
   if selectedId and menu then
    if entries then
     for _,entry in entries do if entry.id==selectedId then selected=true;break end end
    elseif family=="Lightning" then selected=LightningMenu.allowed(selectedId)
    elseif family=="Fire" then selected=FireMenu.allowed(selectedId)
    elseif family=="Eyes" then selected=Eyes.allowed(selectedId) end
   end
   local actionHint:string?=nil
   if heroId=="Sasuke" and i==2 and c then
    local ready=(c:GetAttribute("KirinReadyAt") or 0) :: number
    local expires=(c:GetAttribute("KirinUntil") or 0) :: number
    if expires>now then
     actionHint=if now<ready then "··· "..math.ceil(ready-now).." с" else "Кирин "..math.ceil(expires-now).." с"
    end
   end
   if b:GetAttribute("ActionHint")~=actionHint then b:SetAttribute("ActionHint",actionHint) end
   View.skillState(b,active or open,selected,menu,skillRank,not menu and (reason~=nil or remaining>0))
   local status=b:FindFirstChild("Status") :: TextLabel
   status.Text=if menu then (if open then "ОТКРЫТО" else "ОТКРЫТЬ") elseif active then "АКТИВЕН" elseif selected then "ЛКМ — цель" elseif reason then "Закрыто" elseif remaining>0 then math.ceil(remaining).." с" else "Готово"
   if not hovered then continue end
   local owner=if isNaruto then "Наруто Узумаки" else "Саске Учиха"
   if menu then
    local details=if id=="Rasengan" then Descriptions.Rasengan else slot.hint
    local hints:{string}={}
    if entries then
     for _,entry in entries do table.insert(hints,entry.key.." · "..entry.name) end
    elseif c and heroId=="Sasuke" then
     hints=sasukeHints(family,c,skillRank,now)
    end
    if #hints>0 then details=details.."\n\nСейчас доступны\n"..table.concat(hints,"   ") end
    tooltip.show(b,key.Text,owner,name.Text,details,nil,key.Text..(if open then " — закрыть" else " — открыть"))
   else
    local details=if isNaruto then Descriptions[id] or slot.hint else slot.hint
    if id=="ShadowClones" and not Controller.IsUnlocked("Rasengan") then
     details="Расенган откроется на "..tostring(Progression.levelFor("OrangeNinja","Rasengan")).."-м уровне.\n"..details
    end
    tooltip.show(b,key.Text,owner,name.Text,details,Controller.Cost(id)..(if isNaruto then " маны" else " чакры"),reason or status.Text,id)
   end
  end
 end)
end
return Module
