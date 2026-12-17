--!strict
local Players=game:GetService("Players")
local RunService=game:GetService("RunService")
local UserInput=game:GetService("UserInputService")
local Shared=game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Heroes=require(Shared.Config.HeroConfig).Heroes
local Items=require(Shared.Config.ItemConfig)
local Combat=require(Shared.Config.CombatConfig)
local BasicRules=require(Shared.Combat.BasicAttackRules)
local Nagato=require(Shared.Abilities.NagatoDefinitions)
local Controller=require(script.Parent.AbilityController)
local View=require(script.Parent.MobaHUDView)
local Layout=require(script.Parent.HUDLayout)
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
function HUD.Start()
 if started then return end; started=true; Controller.Start()
 local player=Players.LocalPlayer
 local starter=game:GetService("StarterGui")
 starter:SetCoreGuiEnabled(Enum.CoreGuiType.Health,false); starter:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList,false)
 local gui=Instance.new("ScreenGui"); gui.Name="AbilityHUD"; gui.ResetOnSpawn=false; gui.DisplayOrder=8
 gui.ScreenInsets=Enum.ScreenInsets.None; gui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling; gui.Parent=player:WaitForChild("PlayerGui")
 local panel=View.frame(gui,"Abilities",UDim2.fromOffset(Layout.ConsoleWidth,Layout.ConsoleHeight),UDim2.fromScale(.5,1)); panel.AnchorPoint=Vector2.new(.5,1)
 View.border(panel,View.Gold); local scale=Instance.new("UIScale"); scale.Parent=panel
 local portrait=View.portrait(panel,UDim2.fromOffset(108,132),UDim2.fromOffset(4,25))
 local hero=View.label(panel,"HeroName",UDim2.fromOffset(108,22),UDim2.fromOffset(4,2),13)
 local function updateHeroName()
  panel.Size=UDim2.fromOffset(Layout.ConsoleWidth,Layout.ConsoleHeight)
  local heroId=player:GetAttribute("HeroId")
  local selected=if typeof(heroId)=="string" then Heroes[heroId] else nil
  hero.Text=if selected then selected.HUDName else "—"
 end
 player:GetAttributeChangedSignal("HeroId"):Connect(updateHeroName)
 updateHeroName()
 local level=View.label(panel,"Level",UDim2.fromOffset(30,26),UDim2.fromOffset(82,130),17); level.BackgroundTransparency=0; level.BackgroundColor3=View.Background; level.TextColor3=View.Gold
 local xpTrack=View.frame(panel,"XP",UDim2.fromOffset(108,4),UDim2.fromOffset(4,159)); xpTrack.BackgroundColor3=View.Card
 local xpFill=View.frame(xpTrack,"Fill",UDim2.fromScale(0,1),UDim2.new()); xpFill.BackgroundColor3=View.Gold
 local stats=View.label(panel,"CombatStats",UDim2.fromOffset(116,124),UDim2.fromOffset(119,29),13); stats.TextXAlignment=Enum.TextXAlignment.Left; stats.TextYAlignment=Enum.TextYAlignment.Top
 local kda=View.label(panel,"KDA",UDim2.fromOffset(116,22),UDim2.fromOffset(119,2),12)
 local points=View.label(panel,"AbilityStatus",UDim2.fromOffset(336,16),UDim2.fromOffset(240,0),12); points.TextColor3=View.Gold
 local gold=View.label(panel,"Gold",UDim2.fromOffset(186,27),UDim2.new(1,-Layout.InventoryInset,0,128),17); gold.TextColor3=View.Gold
 local function shopButton(parent: GuiObject, onClick: () -> ())
  local hit = Instance.new("TextButton")
  hit.Name = "OpenShop"
  hit.Text = ""
  hit.BackgroundTransparency = 1
  hit.Size = UDim2.fromScale(1,1)
  hit.ZIndex = 4
  hit.Parent = parent
  hit.Activated:Connect(function() onClick() end)
 end
 shopButton(gold,function() Shop.OpenFromHUD:Fire() end)
 local statsToggle=Instance.new("TextButton"); statsToggle.Name="StatsToggle"; statsToggle.Text="I  Характеристики"; statsToggle.Size=UDim2.fromOffset(116,23); statsToggle.Position=UDim2.fromOffset(119,137); statsToggle.TextSize=10; statsToggle.BackgroundColor3=View.Card; statsToggle.TextColor3=View.Gold; statsToggle.Parent=panel
 local statsPanel=View.frame(panel,"CharacterStats",UDim2.fromOffset(350,374),UDim2.fromOffset(0,-384)); statsPanel.Visible=false; View.border(statsPanel,View.Gold)
 local statsText=View.label(statsPanel,"Values",UDim2.new(1,-24,1,-24),UDim2.fromOffset(12,12),14); statsText.TextXAlignment=Enum.TextXAlignment.Left; statsText.TextYAlignment=Enum.TextYAlignment.Top
 local function toggle() statsPanel.Visible=not statsPanel.Visible; player:SetAttribute("StatsOpen",statsPanel.Visible) end
 statsToggle.Activated:Connect(toggle)
 UserInput.InputBegan:Connect(function(input,processed) if not processed and not UserInput:GetFocusedTextBox() and input.KeyCode==Enum.KeyCode.I then toggle() end end)
 local function bar(name: string,y: number,color: Color3): (Frame,TextLabel,Frame)
  local track=View.frame(panel,name,UDim2.new(1,-(Layout.SkillLeft+Layout.InventoryInset+Layout.InventoryGap),0,17),UDim2.fromOffset(Layout.SkillLeft,y)); track.BackgroundColor3=View.Card
  local fill=View.frame(track,"Fill",UDim2.fromScale(1,1),UDim2.new()); fill.BackgroundColor3=color
  local text=View.label(track,"Value",UDim2.fromScale(1,1),UDim2.new(),12); text.TextStrokeTransparency=.35; return fill,text,track
 end
 local hpFill,hpText,hpTrack=bar("Health",124,Color3.fromRGB(74,144,57))
 local mpFill,mpText,mpTrack=bar("Mana",143,Color3.fromRGB(42,105,171))
 local foxFill,foxText,foxTrack=bar("KuramaChakra",146,Color3.fromRGB(197,88,23))
 local function layoutBars()
  local fox=player:GetAttribute("HeroId")=="OrangeNinja"
  foxTrack.Visible=fox
  for i,track in {hpTrack,mpTrack,foxTrack} do
   track.Position=UDim2.fromOffset(Layout.SkillLeft,if fox then 112+(i-1)*17 else 124+(i-1)*19)
   track.Size=UDim2.new(1,-(Layout.SkillLeft+Layout.InventoryInset+Layout.InventoryGap),0,if fox then 15 else 17)
  end
 end
 player:GetAttributeChangedSignal("HeroId"):Connect(layoutBars)
 layoutBars()
 local inventory: {{frame: Frame, name: TextLabel, key: TextLabel, id: string?}}={}
 local function useSlot(index: number, fromButton: boolean)
  local id=inventory[index].id
  if id and (Items.Items[id].Throw or Items.Items[id].ActiveCooldown) then
   ThrowInput.cast(id,fromButton)
  elseif fromButton then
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
  local slot=View.frame(panel,"Item"..index,UDim2.fromOffset(58,48),UDim2.new(1,x,0,y)); slot.BackgroundColor3=View.Card
  local name=View.label(slot,"Name",UDim2.new(1,0,0,20),UDim2.new(0,0,1,-20),9); name.BackgroundColor3=Color3.fromRGB(16,21,30); name.ZIndex=2; name.TextWrapped=true; name.TextTruncate=Enum.TextTruncate.None; name.TextStrokeTransparency=.15
  View.border(slot,Color3.fromRGB(91,97,103))
  local key=View.label(slot,"Shortcut",UDim2.fromOffset(39,12),UDim2.fromOffset(1,1),9)
  key.Text=ThrowInput.Labels[index]
  key.BackgroundTransparency=.25
  key.ZIndex=3
  key.Visible=false
  table.insert(inventory,{frame=slot,name=name,key=key,id=nil})
  shopButton(slot,function()
   if require(script.Parent.AbilityPointerInput).hudClick() then useSlot(index,true) end
  end)
 end
 local itemTitle=View.label(panel,"Inventory",UDim2.fromOffset(186,22),UDim2.new(1,-Layout.InventoryInset,0,0),11); itemTitle.Text="ПРЕДМЕТЫ"
 require(script.Parent.AbilityFamilyController).Start(panel)
 local nextUpdate=0
 RunService.Heartbeat:Connect(function()
  local now=workspace:GetServerTimeNow(); if now<nextUpdate then return end; nextUpdate=now+.1
  local camera=workspace.CurrentCamera
  if camera then
   scale.Scale=Layout.scale(camera.ViewportSize.X,camera.ViewportSize.Y,panel.Size.X.Offset)
  end
  local model=player.Character; View.updatePortrait(portrait,model)
  local state=player:FindFirstChild("HeroState")
  local function number(name: string): number local value=if state then state:GetAttribute(name) else nil; return if typeof(value)=="number" then value else 0 end
  local function shown(name: string,format: string): string local value=if state then state:GetAttribute(name) else nil; return if typeof(value)=="number" then string.format(format,value) else "—" end
  local humanoid=if model then model:FindFirstChildOfClass("Humanoid") else nil
  local hp=if humanoid then humanoid.Health else 0; local maximum=if humanoid then humanoid.MaxHealth else 1
  local mana=if model then model:GetAttribute("Mana") else nil; local maxMana=if model then model:GetAttribute("MaxMana") else nil
  local mp=if typeof(mana)=="number" then mana else 0; local maxMP=if typeof(maxMana)=="number" then maxMana else 1
  hpFill.Size=UDim2.fromScale(math.clamp(hp/math.max(1,maximum),0,1),1); hpText.Text=string.format("%d / %d",math.ceil(hp),maximum)
  mpFill.Size=UDim2.fromScale(math.clamp(mp/math.max(1,maxMP),0,1),1); mpText.Text=string.format("%d / %d",math.floor(mp),maxMP)
  if foxTrack.Visible then
   local chakra=if model then model:GetAttribute("KuramaChakra") else nil
   local limit=if model then model:GetAttribute("KuramaChakraThreshold") else nil
   local value=if typeof(chakra)=="number" then chakra else 0
   local threshold=if typeof(limit)=="number" and limit>0 then limit else 900+100*math.max(1,number("Level"))
   foxFill.Size=UDim2.fromScale(math.clamp(value/threshold,0,1),1)
   foxText.Text=string.format("Курама   %d / %d",math.floor(value),threshold)
  end
  level.Text=shown("Level","%d"); gold.Text=shown("Gold","%d зол.  ·  Лавка [B]")
  kda.Text=string.format("K/D/A  %d / %d / %d",number("TotalKills"),number("TotalDeaths"),number("Assists"))
  xpFill.Size=UDim2.fromScale(if number("XPToNextLevel")==0 then 1 else math.clamp(number("CurrentXP")/number("XPToNextLevel"),0,1),1)
  local profile=Combat.Profiles[if model then tostring(model:GetAttribute("CombatProfileId")) else "OrangeNinja"] or Combat.Profiles.OrangeNinja
  local rawAttack=profile.Damage*number("AttackDamageMultiplier")+number("AttackDamageBonus")
  local attacksPerSecond, minPower, maxPower = BasicRules.summary(profile, BasicRules.speed(profile,number("Agility"),number("Tempo")))
  stats.Text="STR  "..shown("Strength","%.1f").."\nAGI  "..shown("Agility","%.1f").."\nINT   "..shown("Intelligence","%.1f")..string.format("\nАтака %s · %.2f/с",if profile.DamageDice>0 then string.format("%.0f–%.0f",(rawAttack+profile.DamageDice)*minPower,(rawAttack+profile.DamageDice*profile.DamageSides)*maxPower) else string.format("%.1f",rawAttack),attacksPerSecond).."\nБроня  "..shown("Defense","%.1f").."\nСкор.  "..shown("WalkSpeed","%.1f")
  statsText.Text=hero.Text.."  •  Уровень "..shown("Level","%d").."\nXP "..shown("CurrentXP","%d").." / "..shown("XPToNextLevel","%d").."\n\n"..stats.Text.."\nМаг. сопротивление  "..shown("MagicResistance","%.0f%%").."\n\nМножитель M1  "..shown("AttackDamageMultiplier","x%.2f").."\nБонус M1  "..shown("AttackDamageBonus","+%.0f").."\nРеген. маны  "..shown("ManaRegen","%.2f/с")
  statsText.Text..=string.format("\nРеген. здоровья  %.2f/с\nТехники +%g%%  ·  КД −%g%%\nКрит %g%%  ·  Вампиризм %g%%\nПробивание брони %g%%\nМаг. пробивание %g%%\nСтойкость %g%%  ·  Темп +%g%%",number("HealthRegen"),number("Power"),number("Haste"),number("Critical"),number("Drain"),number("Pierce"),number("Breach"),number("Tenacity"),number("Tempo"))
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
  for index,slot in inventory do
   local id=owned[index]
   if slot.id~=id then
    local old=slot.frame:FindFirstChild("Icon"); if old then old:Destroy() end
    if id then Icons.draw(slot.frame,id) end
    slot.id=id
   end
   slot.name.BackgroundTransparency=if id then .36 else 1
   local spec=if id then Items.Items[id].Throw else nil
   local active=if id then Items.Items[id].ActiveCooldown else nil
   local passive=if id then Items.Items[id].PassiveCooldown else nil
   slot.key.Visible=spec~=nil or active~=nil
   slot.name.Text=if id then (if Items.Items[id].Stack then "×"..number("Count_"..id).." " else "")..Items.Items[id].Name else "—"
   local personal=if id and (spec or active or passive) then number("Ready_"..id) else 0
   local shared=if spec then number("NextThrow") else 0
   Overlay.update(slot.frame,math.max(personal,shared)-now,active or passive or (if spec and personal>=shared then spec.Cooldown else Items.ThrowInterval))
  end
  points.Text=""
  local kakashi=if player:GetAttribute("HeroId")=="Kakashi" then player.Character else nil
  if kakashi then
   local flags={}
   if kakashi:GetAttribute("KakashiEyeActive") then table.insert(flags,if kakashi:GetAttribute("KakashiMangekyoActive") then "Мангэкё · 12 чакры/с" else "Шаринган · 10 чакры/с") end
   if ((kakashi:GetAttribute("RaikiriUntil") or 0) :: number)>workspace:GetServerTimeNow() then table.insert(flags,"Райкири · ЛКМ") end
   if kakashi:GetAttribute("KakashiBuried") then table.insert(flags,"Под землёй · 2 — выйти") end
   if #flags>0 then points.Text=table.concat(flags,"   /   ") end
  end
  local targeting=Controller.SelectedAbility()
  if targeting and player:GetAttribute("HeroId")=="Kakashi" then
   local spell=require(Shared.Abilities.KakashiDefinitions).Spells[targeting]
   if spell then points.Text=spell.name.." · ЛКМ применить · ПКМ отменить" end
  end
  if targeting and player:GetAttribute("HeroId")=="Nagato" and Nagato.Spells[targeting] then
   points.Text=Nagato.Spells[targeting].name.." · ЛКМ применить · ПКМ отменить"
  end
  if model and points.Text=="" then
   local flags={}
   for _,pair in timedEffects do
    local deadline=model:GetAttribute(pair[1])
    if typeof(deadline)=="number" and deadline>now then
     table.insert(flags,pair[2].." "..math.ceil(deadline-now).." с")
     if #flags==3 then break end
    end
   end
   points.Text=table.concat(flags,"  ·  ")
  end
  local reason=Controller.Rejection()
  points.TextColor3=if reason then Color3.fromRGB(255,150,110) else View.Gold
  if reason then points.Text=reason end
 end)
end
return HUD
