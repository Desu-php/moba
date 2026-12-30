--!strict
local I18n = require(script.Parent.Parent.Localization)
local Players=game:GetService("Players")
local RunService=game:GetService("RunService")
local UserInput=game:GetService("UserInputService")
local Shared=game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Heroes=require(Shared.Config.HeroConfig).Heroes
local Loot=require(Shared.Game.ArenaLoot)
local Items=require(Shared.Config.ItemConfig)
local Combat=require(Shared.Config.CombatConfig)
local BasicRules=require(Shared.Combat.BasicAttackRules)
local Controller=require(script.Parent.AbilityController)
local View=require(script.Parent.MobaHUDView)
local Layout=require(script.Parent.HUDLayout)
local Touch=require(script.Parent.TouchSkills)
local TouchHUD=require(script.Parent.TouchHUD)
local Settings=require(script.Parent.AccountSettings)
local Shop=require(script.Parent.HeroHUDController)
local Icons=require(script.Parent.ItemIcons)
local ThrowInput=require(script.Parent.ItemThrowInput)
local Overlay=require(script.Parent.CooldownOverlay)
local timedEffects={
 {"WoundedUntil","Лечение −40%"},{"PulseUntil","Замедление"},{"BarrierUntil","Убежище"},
 {"MirrorUntil","Отражение"},{"BannerUntil","Знамя"},{"TempestUntil","Тайфун"},
 {"EclipseUntil","Затмение"},{"OilUntil","Фокус"},{"MarchUntil","Марш"},
 {"ClayUntil","Пластина"},{"SmokeUntil","Дым"},{"RiverShellUntil","Панцирь"},
}
local HUD={}
local started=false
local paper=Color3.fromRGB(255,224,166)
local soft=Color3.fromRGB(159,184,202)
local trim=Color3.fromRGB(150,120,78)

local function plate(parent: Instance,name: string,size: UDim2,position: UDim2): Frame
 local box=View.frame(parent,name,size,position)
 box.BackgroundColor3=Color3.new(1,1,1)
 View.round(box,10)
 View.tint(box,Color3.fromRGB(33,47,66),View.Ink)
 View.rim(box,trim,1)
 return box
end

local function mark(parent: GuiObject,x: number,y: number,w: number,h: number,angle: number,color: Color3)
 local stroke=View.frame(parent,"Mark",UDim2.fromOffset(w,h),UDim2.fromOffset(x,y))
 stroke.AnchorPoint=Vector2.new(.5,.5)
 stroke.Rotation=angle
 stroke.BackgroundColor3=color
end

local function numberLabel(parent: GuiObject,name: string,x: number,y: number,w: number,h: number,size: number): TextLabel
 local label=View.label(parent,name,UDim2.fromOffset(w,h),UDim2.fromOffset(x,y),size)
 label.Font=Enum.Font.GothamBold
 View.fit(label,size)
 return label
end

-- Only visible buttons participate. A form change can hide and show several in one pass.
local function bindLayout(gui:ScreenGui,panel: Frame,player: Player,foxTrack: Frame,scale:UIScale)
 local buttons: {TextButton}={}
 local mobile,setAttackReserved,updateInfo=TouchHUD.new(gui,panel,scale,buttons)
 local queued=false
 local function reflow()
  queued=false
  local count=0
  for _,button in buttons do if button.Visible then count+=1 end end
  local fox=player:GetAttribute("HeroId")=="OrangeNinja"
  foxTrack.Visible=fox and not Touch.enabled()
  if mobile() then return end
  panel.Size=UDim2.fromOffset(Layout.consoleWidth(count),if fox then Layout.FoxHeight else Layout.ConsoleHeight)
  local index=0
  for _,button in buttons do
   if not button.Visible then continue end
   index+=1
   local x,y=Layout.skill(index,count)
   button.Position=UDim2.fromOffset(x,y)
  end
 end
 local function queue()
  if queued then return end
  queued=true
  task.defer(reflow)
 end
 for _,child in panel:GetChildren() do
  if child:IsA("TextButton") and child:GetAttribute("SkillIndex") then
   table.insert(buttons,child)
   child:GetPropertyChangedSignal("Visible"):Connect(queue)
  end
 end
 table.sort(buttons,function(a,b)
  return (a:GetAttribute("SkillIndex") :: number)<(b:GetAttribute("SkillIndex") :: number)
 end)
 player:GetAttributeChangedSignal("HeroId"):Connect(function()
  -- Hero controllers refresh independently. Retire the old bar before the
  -- new family starts showing buttons on its next update.
  for _,button in buttons do button.Visible=false end
  queue()
 end)
 UserInput:GetPropertyChangedSignal("PreferredInput"):Connect(queue)
 for i=1,Items.Slots do
  local slot=panel:FindFirstChild("Item"..i) :: Frame
  slot:GetPropertyChangedSignal("Visible"):Connect(queue)
 end
 gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(queue)
 reflow()
 return setAttackReserved,updateInfo
end

function HUD.Start()
 if started then return end; started=true; Controller.Start()
 local player=Players.LocalPlayer
 local starter=game:GetService("StarterGui")
 starter:SetCoreGuiEnabled(Enum.CoreGuiType.Health,false); starter:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList,false)
 local gui=Instance.new("ScreenGui"); gui.Name="AbilityHUD"; gui.Enabled=not player:GetAttribute("InVillage"); gui.ResetOnSpawn=false; gui.DisplayOrder=8
 gui.ScreenInsets=Enum.ScreenInsets.None; gui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling; gui.Parent=player:WaitForChild("PlayerGui")
 local panel=View.frame(gui,"Abilities",UDim2.fromOffset(Layout.ConsoleWidth,Layout.ConsoleHeight),UDim2.fromScale(.5,1)); panel.AnchorPoint=Vector2.new(.5,1)
 panel.Position=UDim2.new(.5,0,1,-8)
 panel.BackgroundTransparency=1
 local scale=Instance.new("UIScale",panel)
 -- Narrow braided cord links the seals without covering the map between them.
 local cord=View.frame(panel,"Cord",UDim2.new(1,-288,0,7),UDim2.fromOffset(144,28))
 cord.BackgroundColor3=View.Ink
 local braid=View.frame(cord,"Braid",UDim2.new(1,0,0,3),UDim2.fromOffset(0,2))
 braid.BackgroundColor3=Color3.fromRGB(184,66,42)
 for _,side in {0,1} do
  local knot=View.frame(cord,"Knot",UDim2.fromOffset(9,9),UDim2.new(side,if side==0 then 5 else -5,.5,0))
  knot.AnchorPoint=Vector2.new(.5,.5)
  knot.Rotation=45
  knot.BackgroundColor3=View.Brass
  View.rim(knot,View.Ink,1)
  mark(knot,4.5,4.5,4,4,0,View.Ink)
 end
 local card=plate(panel,"CombatStats",UDim2.fromOffset(144,111),UDim2.new())
 local portrait=View.portrait(panel,UDim2.fromOffset(66,66),UDim2.fromOffset(7,7))
 View.round(portrait.viewport)
 View.rim(portrait.viewport,View.Brass,2)
 portrait.viewport.BackgroundColor3=Color3.fromRGB(50,64,83)
 local level=numberLabel(panel,"Level",50,51,25,25,15)
 level.BackgroundTransparency=0
 level.BackgroundColor3=View.Ink
 level.TextColor3=paper
 View.round(level)
 View.rim(level,View.Ember,2)
 -- Kunai, armour and speed marks sit beside the three combat values.
 local steel=Color3.fromRGB(253,159,112)
 mark(card,87,17,4,12,42,steel)
 mark(card,83,22,10,2,42,steel)
 mark(card,81,25,2,5,42,steel)
 mark(card,85,42,10,10,45,soft)
 mark(card,85,39,14,7,0,soft)
 mark(card,85,41,2,9,0,View.Ink)
 for i=0,2 do mark(card,80+i*5,64,3,11,25,paper) end
 local attack=numberLabel(card,"Attack",95,9,45,21,14)
 local defense=numberLabel(card,"Defense",95,32,45,21,14)
 local speed=numberLabel(card,"Speed",95,54,45,21,14)
 local hero=numberLabel(panel,"HeroName",7,85,104,20,14)
 hero.TextColor3=paper
 local function updateHeroName()
  local heroId=player:GetAttribute("HeroId")
  local selected=if typeof(heroId)=="string" then Heroes[heroId] else nil
  I18n.set(hero, if heroId=="Guy" then "Гай" elseif selected then selected.Name:split(" ")[1] else "—")
 end
 player:GetAttributeChangedSignal("HeroId"):Connect(updateHeroName)
 updateHeroName()
 local xpTrack=View.frame(panel,"XP",UDim2.fromOffset(126,4),UDim2.fromOffset(9,79))
 xpTrack.BackgroundColor3=Color3.fromRGB(64,75,88)
 local xpFill=View.frame(xpTrack,"Fill",UDim2.fromScale(0,1),UDim2.new())
 xpFill.BackgroundColor3=View.Brass
 local points=View.label(panel,"AbilityStatus",UDim2.fromOffset(480,34),UDim2.new(.5,0,0,-9),15)
 points.AnchorPoint=Vector2.new(.5,1)
 points.BackgroundTransparency=.07
 points.BackgroundColor3=View.Ink
 points.ZIndex=9
 points.TextWrapped=true
 points.Visible=false
 View.round(points,8)
 View.fit(points,15)
 View.rim(points,trim,1)
 local bag=plate(panel,"Inventory",UDim2.fromOffset(Layout.InventoryInset,111),UDim2.new(1,-Layout.InventoryInset,0,0))
 local gold=View.label(panel,"Gold",UDim2.fromOffset(122,22),UDim2.new(1,-Layout.InventoryInset+11,0,86),16)
 gold.Font=Enum.Font.GothamBold
 gold.TextColor3=paper
 local coin=View.frame(bag,"Ryo",UDim2.fromOffset(15,15),UDim2.fromOffset(15,89))
 View.round(coin)
 coin.BackgroundColor3=Color3.fromRGB(255,194,76)
 View.rim(coin,Color3.fromRGB(157,91,29),1)
 mark(coin,7.5,7.5,6,6,0,View.Ink)
 local shopKey=numberLabel(bag,"ShopKey",110,87,21,19,13)
 shopKey.Text="B"
 shopKey.BackgroundColor3=View.Ink
 shopKey.BackgroundTransparency=0
 View.round(shopKey,5)
 View.rim(shopKey,trim,1)
 local function shopButton(parent: GuiObject, onClick: () -> ())
  local hit = Instance.new("TextButton")
  hit.Name = "OpenShop"
  hit.Text = ""
  hit.BackgroundTransparency = 1
  hit.Size = UDim2.fromScale(1,1)
  hit.ZIndex = 4
  hit.Parent = parent
  hit.Activated:Connect(function() onClick() end)
  return hit
 end
 shopButton(gold,function() Shop.OpenFromHUD:Fire() end)
 local statsToggle=Instance.new("TextButton")
 statsToggle.Name="StatsToggle"
 statsToggle.Text=""
 statsToggle.Size=card.Size
 statsToggle.BackgroundTransparency=1
 statsToggle.ZIndex=4
 statsToggle.Parent=panel
 local info=numberLabel(statsToggle,"Key",111,86,21,19,13)
 info.BackgroundColor3=View.Ink
 info.BackgroundTransparency=0
 info.Text="I"
 View.round(info,5)
 View.rim(info,trim,1)
 local statsPanel=plate(panel,"CharacterStats",UDim2.fromOffset(352,382),UDim2.fromOffset(0,-10))
 statsPanel.AnchorPoint=Vector2.new(0,1)
 statsPanel.Visible=false
 statsPanel.ZIndex=15
 statsPanel.Active=true
 local heading=View.label(statsPanel,"Title",UDim2.fromOffset(280,24),UDim2.fromOffset(16,12),16)
 heading.Font=Enum.Font.GothamBold
 heading.TextXAlignment=Enum.TextXAlignment.Left
 heading.TextColor3=paper
 View.fit(heading,16)
 local kda=View.label(statsPanel,"KDA",UDim2.fromOffset(280,20),UDim2.fromOffset(16,43),13)
 View.fit(kda,13)
 kda.TextXAlignment=Enum.TextXAlignment.Left
 kda.TextColor3=soft
 mark(statsPanel,176,67,320,1,0,trim)
 mark(statsPanel,176,67,8,8,45,View.Ember)
 local close=Instance.new("TextButton")
 close.Name="Close"
 close.BackgroundTransparency=1
 close.Text="×"
 close.TextSize=24
 close.TextColor3=paper
 close.Size=UDim2.fromOffset(44,44)
 close.Position=UDim2.new(1,-48,0,2)
 close.Parent=statsPanel
 local values=View.frame(statsPanel,"Values",UDim2.fromOffset(320,250),UDim2.fromOffset(16,78))
 values.BackgroundTransparency=1
 local fields: {[string]: TextLabel}={}
 local function field(id: string,title: string,x: number,y: number,width: number)
  local caption=View.label(values,id.."Title",UDim2.fromOffset(width-62,20),UDim2.fromOffset(x,y),13)
  I18n.set(caption, title)
  View.fit(caption,13)
  caption.TextColor3=soft
  caption.TextXAlignment=Enum.TextXAlignment.Left
  local value=numberLabel(values,id,x+width-58,y,58,20,14)
  value.TextXAlignment=Enum.TextXAlignment.Right
  fields[id]=value
 end
 for i,pair in {{"Strength","Сила"},{"Agility","Ловкость"},{"Intelligence","Интеллект"}} do
  local badge=plate(values,pair[1],UDim2.fromOffset(100,47),UDim2.fromOffset((i-1)*110,0))
  local caption=View.label(badge,"Title",UDim2.fromOffset(100,20),UDim2.new(),12)
  View.fit(caption,12)
  I18n.set(caption, pair[2])
  caption.TextColor3=soft
  local value=numberLabel(badge,"Value",0,21,100,23,17)
  value.TextColor3=paper
  fields[pair[1]]=value
 end
 for i,pair in {{"Attack","Атака"},{"Defense","Броня"},{"MagicResistance","Маг. защита"},{"HealthRegen","Лечение/с"},
  {"ManaRegen","Чакра/с"},{"AttackDamageMultiplier","Множитель"},{"AttackDamageBonus","Бонус атаки"},
  {"Pierce","Проб. брони"},{"Breach","Проб. магии"}} do
  field(pair[1],pair[2],0,53+(i-1)*22,149)
 end
 mark(values,160,151,1,196,0,Color3.fromRGB(64,77,94))
 for i,pair in {{"Rate","Ударов/с"},{"WalkSpeed","Скорость"},{"Tenacity","Стойкость"},{"Power","Техники"},
  {"Haste","Ускор. КД"},{"Critical","Крит"},{"Drain","Вампиризм"},{"Tempo","Темп"}} do
  field(pair[1],pair[2],172,53+(i-1)*22,148)
 end
 local function available(): boolean
  return gui.Enabled and panel.Visible and not player:GetAttribute("HeroSelectionOpen")
   and not player:GetAttribute("ShopOpen") and not player:GetAttribute("DeveloperConsoleOpen")
 end
 local function setOpen(open: boolean)
  if not open and statsPanel.Visible then Settings.closeLanguage() end
  statsPanel.Visible=open
  player:SetAttribute("StatsOpen",open)
  info.BackgroundColor3=if open then View.Ember else View.Ink
 end
 local function toggle()
  setOpen(not statsPanel.Visible and available())
 end
 close.Activated:Connect(function() setOpen(false) end)
 statsToggle.Activated:Connect(toggle)
 UserInput.InputBegan:Connect(function(input,processed)
  if not processed and not UserInput:GetFocusedTextBox() and input.KeyCode==Enum.KeyCode.I then toggle() end
 end)

 local function bar(name: string,y: number,height: number,top: Color3,bottom: Color3): (Frame,TextLabel,Frame)
  local width=Layout.SkillLeft+Layout.InventoryInset+Layout.InventoryGap
  local track=View.frame(panel,name,UDim2.new(1,-width,0,height),UDim2.fromOffset(Layout.SkillLeft,y))
  track.BackgroundColor3=Color3.fromRGB(32,42,54)
  View.round(track,4)
  View.rim(track,View.Ink,2)
  local fill=View.frame(track,"Fill",UDim2.fromScale(1,1),UDim2.new())
  fill.BackgroundColor3=Color3.new(1,1,1)
  View.round(fill,4)
  View.tint(fill,top,bottom)
  if name=="Health" then
   for i=1,9 do
    local notch=View.frame(track,"Tick",UDim2.fromOffset(1,5),UDim2.fromScale(i/10,0))
    notch.BackgroundTransparency=.36
   end
  end
  local value=View.label(track,"Value",UDim2.fromScale(1,1),UDim2.new(),height-2)
  value.Font=Enum.Font.GothamBold
  value.TextColor3=Color3.new(1,1,1)
  value.TextStrokeTransparency=.24
  return fill,value,track
 end
 local hpFill,hpText=bar("Health",77,17,Color3.fromRGB(84,212,121),Color3.fromRGB(24,124,77))
 local mpFill,mpText=bar("Mana",97,15,Color3.fromRGB(67,175,245),Color3.fromRGB(25,82,163))
 local foxFill,foxText,foxTrack=bar("KuramaChakra",115,14,Color3.fromRGB(255,161,51),Color3.fromRGB(182,63,28))
 local sageFill,sageText,sageTrack=bar("SageChakra",115,14,Color3.fromRGB(150,224,96),Color3.fromRGB(47,132,62))
 sageTrack.Visible=false
 local sageShown=false
 local hover=View.label(panel,"ItemTooltip",UDim2.fromOffset(276,44),UDim2.new(1,0,0,-10),14)
 hover.BackgroundColor3=View.Ink
 hover.BackgroundTransparency=.04
 hover.TextColor3=paper
 hover.AnchorPoint=Vector2.new(1,1)
 hover.ZIndex=10
 hover.Visible=false
 hover.TextWrapped=true
 View.fit(hover,14)
 View.round(hover,7)
 View.rim(hover,trim,1)
 local hovered: number?=nil
 local pressed:InputObject?=nil
 local held=false
 local holdAt=math.huge
 local lastArena=false
 local rarity=numberLabel(panel,"GearGrade",0,0,136,18,14)
 rarity.Position=UDim2.new(1,-140,0,78)
 rarity.Visible=false
 local inventory: {{frame: Frame, name: TextLabel, key: TextLabel, count: TextLabel, rim:UIStroke, id: string?}}={}
 local function useSlot(index: number, fromButton: boolean)
  if Touch.busy() or player:GetAttribute("KamuiAiming") then return end
  local id=inventory[index].id
  if id and Items.Members["Активные"][id] then
   if (Items.Items[id].Throw or Items.Items[id].Aimed) and ThrowInput.selected()~=id then Controller.CancelCloneCommand() end
   ThrowInput.cast(id,fromButton)
  elseif fromButton and not Touch.enabled() and not lastArena then
   Shop.OpenFromHUD:Fire(id)
  end
 end
 UserInput.InputBegan:Connect(function(input,processed)
  if processed or not gui.Enabled or not panel.Visible or UserInput:GetFocusedTextBox() then return end
  local index=ThrowInput.slot(input.KeyCode)
  if index then useSlot(index,false) end
 end)
 for index=1,Items.Slots do
  local x,y=Layout.itemOffset(index)
  local slot=View.frame(panel,"Item"..index,UDim2.fromOffset(Layout.ItemSize,Layout.ItemSize),UDim2.new(1,x,0,y))
  slot.BackgroundColor3=View.Ink
  View.round(slot,5)
  local rim=View.rim(slot,Color3.fromRGB(75,91,112),1)
  slot.Visible=not Touch.enabled()
  mark(slot,18,18,8,8,45,Color3.fromRGB(43,56,75))
  mark(slot,18,18,4,4,45,View.Ink)
  local name=View.label(slot,"Name",UDim2.new(),UDim2.new(),12)
  name.Visible=false
  local key=numberLabel(slot,"Shortcut",0,24,36,12,10)
  key.Text=ThrowInput.Labels[index]
  key.BackgroundTransparency=.1
  key.BackgroundColor3=View.Ink
  key.ZIndex=3
  key.Visible=false
  local count=numberLabel(slot,"Stack",17,-1,20,12,12)
  count.BackgroundColor3=View.Ink
  View.round(count,6)
  count.TextColor3=paper
  count.TextStrokeTransparency=.08
  count.ZIndex=3
  slot.MouseEnter:Connect(function() hovered=index end)
  slot.MouseLeave:Connect(function() if hovered==index then hovered=nil end end)
  table.insert(inventory,{frame=slot,name=name,key=key,count=count,rim=rim,id=nil})
  local hit=shopButton(slot,function()
   if lastArena and Touch.enabled() and (held or (pressed and os.clock()>=holdAt)) then return end
   if require(script.Parent.AbilityPointerInput).hudClick() then useSlot(index,true) end
  end)
  if index==1 then
   hit.InputBegan:Connect(function(input)
    if input.UserInputType~=Enum.UserInputType.Touch then return end
    if pressed then return end
    held=false;pressed=input;holdAt=os.clock()+.35
   end)
   hit.InputEnded:Connect(function(input)
    if input~=pressed then return end
    held=lastArena and os.clock()>=holdAt
    pressed,holdAt=nil,math.huge
   end)
  end
 end
 require(script.Parent.AbilityFamilyController).Start(panel)
 local updateShortcuts=require(script.Parent.TouchQuickBar).mount(panel,statsPanel)
 local setAttackReserved,updateInfo=bindLayout(gui,panel,player,foxTrack,scale)
 local lastTouch:boolean?=nil
 local match=game.ReplicatedStorage:WaitForChild("SurvivalState")
 require(script.Parent.RoundController).Watch(function()
  setOpen(false)
  hovered,pressed,held,lastTouch,holdAt=nil,nil,false,nil,math.huge
  hover.Visible,rarity.Visible=false,false
  View.updatePortrait(portrait,nil)
  for _,slot in inventory do
   slot.id,slot.frame.Visible=nil,false
   Overlay.update(slot.frame,0,0)
   local icon=slot.frame:FindFirstChild("Icon")
   if icon then icon:Destroy() end
  end
 end)
 local nextUpdate=0
 RunService.Heartbeat:Connect(function()
  local now=workspace:GetServerTimeNow(); if now<nextUpdate then return end; nextUpdate=now+.1
  gui.Enabled=not player:GetAttribute("InVillage") and match:GetAttribute("Phase")=="InProgress"
  if not gui.Enabled then return end
  local camera=workspace.CurrentCamera
  local touch=Touch.enabled()
  if touch then
   panel.Visible=not player:GetAttribute("HeroSelectionOpen") and not player:GetAttribute("ShopOpen")
    and match:GetAttribute("Phase")=="InProgress"
  else
   panel.Visible=true
  end
  updateShortcuts()
  if camera and not touch then
   scale.Scale=Layout.panelScale(camera.ViewportSize.X,camera.ViewportSize.Y,panel.Size.X.Offset)
  end
  local model=player.Character
  if touch then
   setAttackReserved(ThrowInput.selected()~=nil or Controller.SelectedAbility()~=nil
    or (model~=nil and Controller.ThrowEquipped(model)))
  else
   View.updatePortrait(portrait,model)
  end
  local state=player:FindFirstChild("HeroState")
  local function number(name: string): number local value=if state then state:GetAttribute(name) else nil; return if typeof(value)=="number" then value else 0 end
  local function shown(name: string,format: string): string local value=if state then state:GetAttribute(name) else nil; return if typeof(value)=="number" then string.format(format,value) else "—" end
  if touch then
   updateInfo(number("TotalKills"),number("TotalDeaths"),number("Assists"))
  else
   local humanoid=if model then model:FindFirstChildOfClass("Humanoid") else nil
   local hp=if humanoid then humanoid.Health else 0; local maximum=if humanoid then humanoid.MaxHealth else 1
   local mana=if model then model:GetAttribute("Mana") else nil; local maxMana=if model then model:GetAttribute("MaxMana") else nil
   local mp=if typeof(mana)=="number" then mana else 0; local maxMP=if typeof(maxMana)=="number" then maxMana else 1
   hpFill.Size=UDim2.fromScale(math.clamp(hp/math.max(1,maximum),0,1),1); hpText.Text=string.format("%d / %d",math.ceil(hp),maximum)
   mpFill.Size=UDim2.fromScale(math.clamp(mp/math.max(1,maxMP),0,1),1); mpText.Text=string.format("%d / %d",math.floor(mp),maxMP)
   -- Nature chakra of Sage Mode: full when the mode starts, empty when it ends.
   local sageOn=foxTrack.Visible and model~=nil and model:GetAttribute("SagePhase")=="Active"
   if sageOn~=sageShown then
    sageShown=sageOn; sageTrack.Visible=sageOn
    local width=Layout.SkillLeft+Layout.InventoryInset+Layout.InventoryGap
    foxTrack.Size=if sageOn then UDim2.new(.5,-width/2-2,0,14) else UDim2.new(1,-width,0,14)
    sageTrack.Size=UDim2.new(.5,-width/2-2,0,14)
    sageTrack.Position=UDim2.new(.5,Layout.SkillLeft-width/2+2,0,115)
   end
   if sageOn and model then
    local readyAt=model:GetAttribute("SageReadyAt"); local expiresAt=model:GetAttribute("SageExpiresAt")
    if typeof(readyAt)=="number" and typeof(expiresAt)=="number" and expiresAt>readyAt then
     local left=math.clamp(expiresAt-workspace:GetServerTimeNow(),0,expiresAt-readyAt)
     sageFill.Size=UDim2.fromScale(left/(expiresAt-readyAt),1)
     I18n.set(sageText, string.format("Природа   %.0fс",math.ceil(left)))
    end
   end
   if foxTrack.Visible then
    local chakra=if model then model:GetAttribute("KuramaChakra") else nil
    local limit=if model then model:GetAttribute("KuramaChakraThreshold") else nil
    local value=if typeof(chakra)=="number" then chakra else 0
    local threshold=if typeof(limit)=="number" and limit>0 then limit else 900+100*math.max(1,number("Level"))
    foxFill.Size=UDim2.fromScale(math.clamp(value/threshold,0,1),1)
    I18n.set(foxText, string.format(if sageShown then "Курама %d/%d" else "Курама   %d / %d",math.floor(value),threshold))
   end
   xpFill.Size=UDim2.fromScale(if number("XPToNextLevel")==0 then 1 else math.clamp(number("CurrentXP")/number("XPToNextLevel"),0,1),1)
  end
  local arenaMode=match:GetAttribute("MatchMode")=="Arena"
  gold.Visible=not arenaMode
  bag.Visible=not touch and not arenaMode
  xpTrack.Visible=not touch and not arenaMode
  gold.Text=shown("Gold","%d")
  if statsPanel.Visible and not available() then setOpen(false) end
  if not touch or statsPanel.Visible then
   level.Text=shown("Level","%d")
   local profile=Combat.Profiles[if model then tostring(model:GetAttribute("CombatProfileId")) else "OrangeNinja"] or Combat.Profiles.OrangeNinja
   local rawAttack=profile.Damage*number("AttackDamageMultiplier")+number("AttackDamageBonus")
   local attacksPerSecond, minPower, maxPower = BasicRules.summary(profile, BasicRules.speed(profile,number("Agility"),number("Tempo")))
   local damage=if profile.DamageDice>0 then string.format("%.0f–%.0f",(rawAttack+profile.DamageDice)*minPower,
    (rawAttack+profile.DamageDice*profile.DamageSides)*maxPower) else string.format("%.1f",rawAttack)
   attack.Text=damage
   defense.Text=shown("Defense","%.1f")
   speed.Text=shown("WalkSpeed","%.1f")
   if statsPanel.Visible then
    I18n.set(heading, I18n.source(hero).."   ·   Уровень "..level.Text)
    kda.Text=string.format("K/D/A   %d / %d / %d      XP   %d / %d",number("TotalKills"),number("TotalDeaths"),
     number("Assists"),number("CurrentXP"),number("XPToNextLevel"))
    for _,id in {"Strength","Agility","Intelligence","Defense","WalkSpeed"} do fields[id].Text=shown(id,"%.1f") end
    for _,id in {"Power","Haste","Critical","Drain","Pierce","Breach","Tenacity","Tempo"} do fields[id].Text=shown(id,"%g%%") end
    fields.Attack.Text=damage
    fields.Rate.Text=string.format("%.2f",attacksPerSecond)
    fields.MagicResistance.Text=shown("MagicResistance","%.0f%%")
    fields.AttackDamageMultiplier.Text=shown("AttackDamageMultiplier","x%.2f")
    fields.AttackDamageBonus.Text=shown("AttackDamageBonus","%+.0f")
    fields.HealthRegen.Text=shown("HealthRegen","%.2f")
    fields.ManaRegen.Text=shown("ManaRegen","%.2f")
   end
  end
  -- Keep surviving items in their slots so consuming or selling a neighbour never moves a shortcut.
  local owned: {[number]: string}={}
  local assigned: {[string]: boolean}={}
  for index,slot in inventory do
   if slot.id and state and state:GetAttribute("Own_"..slot.id) then owned[index]=slot.id;assigned[slot.id]=true end
  end
  local empty=1
  for _,id in Items.Order do
   if assigned[id] or not state or not state:GetAttribute("Own_"..id) then continue end
   while owned[empty] do empty+=1 end
   owned[empty]=id
  end
  local selected=ThrowInput.selected()
  if selected and (not state or not state:GetAttribute("Own_"..selected)) then ThrowInput.cancel() end
  for index,slot in inventory do
   local id=owned[index]
   local usable=id~=nil and Items.Members["Активные"][id]==true
   local visible=if arenaMode then index==1 else not touch or usable
   if index==1 and not touch and (lastArena~=arenaMode or lastTouch~=touch) then
    local x,y=Layout.itemOffset(1)
    slot.frame.Size=if arenaMode then UDim2.fromOffset(58,58) else UDim2.fromOffset(Layout.ItemSize,Layout.ItemSize)
    slot.frame.Position=if arenaMode then UDim2.new(1,-101,0,12) else UDim2.new(1,x,0,y)
    slot.key.Position=if arenaMode then UDim2.fromOffset(11,46) else UDim2.fromOffset(0,24)
   end
   if lastTouch~=touch then
    slot.frame:SetAttribute("RoundArt",touch)
    local corner=slot.frame:FindFirstChildOfClass("UICorner") :: UICorner
    corner.CornerRadius=if touch then UDim.new(1,0) else UDim.new(0,5)
    slot.count.Position=if touch then UDim2.new(1,-17,0,-1) else UDim2.fromOffset(17,-1)
    slot.count.Size=if touch then UDim2.fromOffset(20,16) else UDim2.fromOffset(20,12)
    slot.count.BackgroundTransparency=if touch then .08 else 1
   end
   if slot.id~=id or lastTouch~=touch or lastArena~=arenaMode then
    local old=slot.frame:FindFirstChild("Icon"); if old then old:Destroy() end
    if id and visible then Icons.draw(slot.frame,id) end
    slot.id=id
    slot.frame.Visible=visible
    slot.key.Visible=not touch and usable
    slot.count.Visible=id~=nil and Items.Items[id].Stack==true
    if not visible then Overlay.update(slot.frame,0,0) end
   end
   if not visible then continue end
   local aiming=touch and id~=nil and selected==id
   local tier=if id then Loot.Tier[id] else nil
   slot.rim.Color=if arenaMode and tier and not aiming then Color3.fromHex(Loot.Colors[tier]) elseif aiming then Color3.fromRGB(113,242,233) elseif touch then View.Brass else Color3.fromRGB(75,91,112)
   if index==1 then
    rarity.Visible=arenaMode and not touch
    rarity.TextColor3=slot.rim.Color
    I18n.set(rarity, if tier then string.rep("◆",tier).."  "..Loot.Names[tier] else "Артефакт")
   end
   slot.rim.Thickness=if aiming or arenaMode then 3 elseif touch then 1.5 else 1
   slot.count.Text=if id and Items.Items[id].Stack then "×"..number("Count_"..id) else ""
   local spec=if id then Items.Items[id].Throw else nil
   local active=if id then Items.Items[id].ActiveCooldown else nil
   local passive=if id then Items.Items[id].PassiveCooldown else nil

   if not touch then
    I18n.set(slot.name, if id then (if Items.Items[id].Stack then "×"..number("Count_"..id).." " else "")..Items.Items[id].Name else "—")
   end
   local personal=if id and (spec or active or passive) then number("Ready_"..id) else 0
   local shared=if spec then number("NextThrow") else 0
   Overlay.update(slot.frame,math.max(personal,shared)-now,active or passive or (if spec and personal>=shared then spec.Cooldown else Items.ThrowInterval))
  end
  lastTouch=touch;lastArena=arenaMode
  if pressed and lastArena and os.clock()>=holdAt then held=true end
  local focus=if touch and arenaMode and held and pressed then inventory[1] elseif not touch and hovered and available() and not statsPanel.Visible then inventory[hovered] else nil
  hover.Visible=focus~=nil
  if focus then
   hover.Size=UDim2.fromOffset(276,if arenaMode then 108 else 44)
   hover.Position=if touch then UDim2.new(.5,138,0,-10) else UDim2.new(1,0,0,-10)
   I18n.set(hover, if arenaMode then (if focus.id then Items.Items[focus.id].Name.."  ·  "..Loot.Names[Loot.Tier[focus.id]].."\n"..Items.Items[focus.id].Description else "Подойди к артефакту, чтобы подобрать") elseif not focus.id then "Лавка  [B]" else I18n.source(focus.name).."\n"..(if focus.key.Visible then "Применить   ·   "..focus.key.Text else "В лавке   ·   ЛКМ"))
  end
  local notice = ""
  local kakashi=if player:GetAttribute("HeroId")=="Kakashi" then player.Character else nil
  if kakashi then
   local flags={}
   if kakashi:GetAttribute("KakashiEyeActive") then table.insert(flags,if kakashi:GetAttribute("KakashiMangekyoActive") then "Мангэкё · 12 чакры/с" else "Шаринган · 10 чакры/с") end
   if ((kakashi:GetAttribute("RaikiriUntil") or 0) :: number)>workspace:GetServerTimeNow() then table.insert(flags,if touch then "Райкири · атака" else "Райкири · ЛКМ") end
   if kakashi:GetAttribute("KakashiBuried") then table.insert(flags,if touch then "Под землёй · повтори для выхода" else "Под землёй · 2 — выйти") end
   if #flags>0 then notice = table.concat(flags,"   /   ") end
  end
  local targeting=Controller.SelectedAbility()
  local throw=ThrowInput.selected()
  if targeting then
   notice = Controller.GetMessage()
  elseif model and model:GetAttribute("ObitoDimension") then
   notice = if touch then "Камуи · выбери выход в книге" elseif player:GetAttribute("AbilityFamily")=="ObitoGroup" then "Книга Камуи  ·  E — выбрать выход" else "Камуи  ·  E — выбрать выход"
  elseif throw then
   notice = Items.Items[throw].Name..(if touch then " · коснись цели" else " · ЛКМ — бросить · ПКМ — отмена")
  end
  if model and notice=="" then
   local flags={}
   for _,pair in timedEffects do
    local deadline=model:GetAttribute(pair[1])
    if typeof(deadline)=="number" and deadline>now then
     table.insert(flags,pair[2].." "..math.ceil(deadline-now).." с")
     if #flags==3 then break end
    end
   end
   notice = table.concat(flags,"  ·  ")
  end
  local reason=Controller.Rejection()
  points.TextColor3=if reason then Color3.fromRGB(255,150,110) else View.Gold
  if reason then notice = reason end
  I18n.set(points, notice)
  points.Visible=notice~="" and not Touch.busy() and not statsPanel.Visible and (reason~=nil or not hover.Visible)
  if points.Visible then hover.Visible=false end
 end)
end
return HUD
