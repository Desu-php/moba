--!strict
-- Direct five-slot panel; keyboard and mouse share the same dispatch path.
local Players=game:GetService("Players")
local Input=game:GetService("UserInputService")
local Gui=game:GetService("GuiService")
local Run=game:GetService("RunService")
local Kit=require(game.ReplicatedStorage.Shared.Abilities.SimpleAbilityKit)
local Controller=require(script.Parent.AbilityController)
local Learning=require(script.Parent.LearningController)
local View=require(script.Parent.MobaHUDView)
local Icons=require(script.Parent.HUDIcons)
local CooldownOverlay=require(script.Parent.CooldownOverlay)
local Lightning=require(script.Parent.SasukeLightningController)
local NarutoMenu=require(script.Parent.NarutoMenuController)
local NarutoGroups=require(game.ReplicatedStorage.Shared.Abilities.NarutoMenu)
local FireMenu=require(game.ReplicatedStorage.Shared.Abilities.SasukeFireMenu)
local Eyes=require(game.ReplicatedStorage.Shared.Abilities.SasukeEyesMenu)
local Pointer=require(script.Parent.AbilityPointerInput)
local Module={}
local started=false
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
  if c and slot.id=="Aoda" and c:GetAttribute("AodaActive")==true and ((c:GetAttribute("AodaRank") or 0) :: number)>=6 then return "AodaGuardSelf" end
  return slot.id
 end
 local function wanted(index:number):string
  local state=player:FindFirstChild("HeroState")
  return Kit.quickWanted(index,if state then (state:GetAttribute("Rank_Rasengan") or 0) :: number else 0)
 end
 local tooltip=require(script.Parent.AbilityTooltip).new(panel,blocked)
 local books=require(script.Parent.NagatoBookController)
 local book=books.new(panel,blocked,"Nagato")
 local kakashi=books.new(panel,blocked,"Kakashi")
 local lightning=Lightning.new(panel,blocked)
 local naruto=NarutoMenu.new(panel,blocked)
 local function activate(index:number)
  if blocked() then return end
  book.close();kakashi.close()
  if hero()=="OrangeNinja" then lightning.close();naruto.toggle(index);return end
  naruto.close()
  if hero()=="Sasuke" and form()<3 and (index==1 or index==2 or index==5) then lightning.toggle(if index==1 then "Lightning" elseif index==2 then "Fire" else "Eyes");return end
  lightning.close()
  local slot=Kit.slots(hero(),form())[index];if not slot then return end
  if slot.quick then Controller.QuickCast(wanted(index));return end
  Controller.CancelCloneCommand()
  local id=action(index);if not id then return end
  if id=="CloneCommand" then Controller.Command("Follow") else Controller.TryCast(id) end
 end
 for i=1,5 do
  local b=Instance.new("TextButton");b.Name="AbilitySlot"..i;b.Text="";b.Size=UDim2.fromOffset(86,78);b.Position=UDim2.fromOffset(240+(i-1)*90,32);b.BackgroundColor3=View.Card;b.BorderSizePixel=0;b.Parent=panel;View.border(b,View.Gold);buttons[i]=b
  View.frame(b,"Symbol",UDim2.fromOffset(48,48),UDim2.fromOffset(19,3))
  local key=View.label(b,"Key",UDim2.fromOffset(58,18),UDim2.fromOffset(2,-18),14);key.Text=Kit.keyLabel(hero(),i);key.TextColor3=View.Gold
  local name=View.label(b,"Name",UDim2.fromOffset(84,27),UDim2.fromOffset(1,49),11);name.TextWrapped=true
  local status=View.label(b,"Status",UDim2.fromOffset(84,20),UDim2.fromOffset(1,20),11);status.TextStrokeTransparency=.1;status.ZIndex=3
  local plus=Instance.new("TextButton");plus.Name="Learn";plus.Text="+";plus.TextSize=17;plus.TextColor3=View.Gold;plus.BackgroundColor3=View.Card;plus.Size=UDim2.fromOffset(20,18);plus.Position=UDim2.fromOffset(66,-18);plus.ZIndex=5;plus.Parent=b
  plus.Activated:Connect(function()
   local slot=Kit.slots(hero())[i]
   if slot and Pointer.hudClick() and not blocked() and form()<3 then Learning.TryLearn(slot.line) end
  end)
  b.Activated:Connect(function() if Pointer.hudClick() then activate(i) end end)
 end
 Input.InputBegan:Connect(function(input,processed)
  if input.KeyCode==Enum.KeyCode.Escape or input.UserInputType==Enum.UserInputType.MouseButton2 then book.close();kakashi.close() end
  if blocked() then return end
  if processed then return end
  local ctrl=Input:IsKeyDown(Enum.KeyCode.LeftControl) or Input:IsKeyDown(Enum.KeyCode.RightControl)
  local shift=Input:IsKeyDown(Enum.KeyCode.LeftShift) or Input:IsKeyDown(Enum.KeyCode.RightShift)
  local alt=Input:IsKeyDown(Enum.KeyCode.LeftAlt) or Input:IsKeyDown(Enum.KeyCode.RightAlt)
  if not shift and not alt and (book.input(input.KeyCode.Name,ctrl) or kakashi.input(input.KeyCode.Name,ctrl)) then return end
  if ctrl then
   if not shift and not alt then local line=Kit.learning(hero(),input.KeyCode.Name,form());if line then Learning.TryLearn(line) end end
   return
  end
  if not shift and not alt and (lightning.input(input.KeyCode.Name) or naruto.input(input.KeyCode.Name)) then return end
  local index=Kit.index(input.KeyCode.Name,shift or alt,hero())
  if index then activate(index) end
 end)
 local previousModel:Model?=nil
 local previousComplete=false
 local nextUpdate=0
 Run.Heartbeat:Connect(function()
  local now=workspace:GetServerTimeNow();if now<nextUpdate then return end;nextUpdate=now+.1
  local c=player.Character;local complete=form()>=3;local state=player:FindFirstChild("HeroState")
  if c~=previousModel or complete~=previousComplete then
   lightning.close();naruto.close();book.close();kakashi.close();Controller.CancelCloneCommand()
   previousModel=c;previousComplete=complete
  end
  local slots=Kit.slots(hero(),form())
  for i,b in buttons do
   local slot=slots[i];local id=action(i)
   b.Visible=slot~=nil and id~=nil
   if not slot or not id then continue end
   local menu=hero()=="OrangeNinja" or (not complete and hero()=="Sasuke" and (i==1 or i==2 or i==5))
   local family=if hero()=="OrangeNinja" then NarutoGroups.Groups[i] elseif i==1 then "Lightning" elseif i==2 then "Fire" else "Eyes"
   local rank=if state then (state:GetAttribute("Rank_SasukeEyes") or 0) :: number else 0
   local eyeToggle=not complete and hero()=="Sasuke" and i==4
   local icon=if eyeToggle then Eyes.icon(rank) else id
   if b:GetAttribute("AbilityId")~=icon then
    b:SetAttribute("AbilityId",icon);local symbol=b:FindFirstChild("Symbol") :: Frame;symbol:ClearAllChildren();Icons.draw(symbol,icon)
   end
   (b:FindFirstChild("Name") :: TextLabel).Text=if id=="CloneCommand" then "Ко мне" elseif id=="AodaGuardSelf" then "Защита Аоды" elseif eyeToggle then Eyes.name(rank) elseif complete and i==2 then (if id=="Kirin" then "Применить Кирин" else "Подготовить Кирин") else slot.name;
   (b:FindFirstChild("Learn") :: TextButton).Visible=not complete and not (hero()=="Sasuke" and i==5) and state~=nil and state:GetAttribute("LearnReason_"..slot.line)=="Ready"
   local reason:string?;local remaining:number;local duration:number
   if slot.quick then
    local quickReason,left,_,length=Controller.QuickStatus(wanted(i))
    reason,remaining,duration=quickReason,left,length
   else reason=Controller.AbilityUnavailable(id);remaining,duration=Controller.Cooldown(id) end
   CooldownOverlay.update(b:FindFirstChild("Symbol") :: Frame,remaining,duration)
   local active=c~=nil and ((eyeToggle and ((c:GetAttribute("SasukeMode") or 0) :: number)>0) or (id=="SageMode" and c:GetAttribute("SagePhase")=="Active") or (id=="Susanoo" and c:GetAttribute("SusanooForm")==2))
   local selected=Controller.SelectedAbility()==id
   local status=b:FindFirstChild("Status") :: TextLabel
   status.Visible=remaining<=0
   status.Text=if menu then (if player:GetAttribute("AbilityFamily")==family then "ОТКРЫТО" else "ОТКРЫТЬ") elseif active then "АКТИВЕН" elseif selected then "ЛКМ — цель" elseif reason then "Закрыто" else "Готово"
   if hero()=="Kakashi" and tooltip.hovered(b) then
    tooltip.show(b,tostring(i),"Какаши Хатаке",slot.name,slot.hint,Controller.Cost(id).." чакры",reason or status.Text)
   end
   status.TextColor3=if active or (not reason and remaining<=0) then Color3.fromRGB(120,224,158) else View.Gold
  end
 end)
end
return Module
