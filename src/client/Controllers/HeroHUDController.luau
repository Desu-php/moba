--!strict
local Players = game:GetService("Players")
local Storage = game:GetService("ReplicatedStorage")
local Input = game:GetService("UserInputService")
local Shared = Storage:WaitForChild("Shared")
local Items = require(Shared.Config.ItemConfig)
local Heroes = require(Shared.Config.HeroConfig).Heroes
local Config = require(Shared.Config.ProgressionConfig)
local Progression=require(Shared.Game.ProgressionRules)
local Rules=Progression.configure(Config,Items.Items)
local Combat=require(Shared.Config.CombatConfig)
local Attack=require(Shared.Combat.BasicAttackRules)
local HeroesStats:{[string]:Progression.Configuration}={
 OrangeNinja=require(Shared.Config.NarutoStatsConfig).Progression,
 Sasuke=require(Shared.Config.SasukeStatsConfig).Progression,
 Madara=require(Shared.Config.MadaraStatsConfig), Obito=require(Shared.Config.ObitoStatsConfig),
 Guy=require(Shared.Config.GuyStatsConfig), Zabuza=require(Shared.Config.ZabuzaStatsConfig), Neji=require(Shared.Config.NejiStatsConfig),
 Kakashi=require(Shared.Config.KakashiStatsConfig), Nagato=require(Shared.Config.NagatoStatsConfig),
 Itachi=require(Shared.Config.ItachiStatsConfig),
}
-- Compare the actual post-recipe inventory, including removed ingredients and caps.
local function preview(hero:string,level:number,owned:{[string]:boolean},id:string):string
 local config=HeroesStats[hero]
 if not config or not Items.Items[id].Permanent or owned[id] then return "" end
 local calc=Progression.configure(config,Items.Items)
 local p=calc.new()
 p.Level=math.max(1,level)
 p.Owned=table.clone(owned)
 local a=calc.stats(p)
 calc.equip(p.Owned,id)
 local b=calc.stats(p)
 local profile=Combat.Profiles[hero]
 local function dps(v:Progression.Stats):number
  local primary=if hero=="Guy" or hero=="Zabuza" or hero=="OrangeNinja" then v.Strength elseif hero=="Nagato" then v.Intelligence else v.Agility
  local hit=profile.Damage+primary+v.AttackDamageBonus+profile.DamageDice*(profile.DamageSides+1)/2
  local rate,lo,hi=Attack.summary(profile,Attack.speed(profile,v.Agility,v.Tempo))
  return rate*hit*(lo+hi)/2*(1+.0065*v.Critical)
 end
 local parts:{string}={}
 local function delta(label:string,x:number,y:number,suffix:string)
  if math.abs(y-x)>.001 and #parts<3 then table.insert(parts,string.format("%s %g→%g%s",label,math.round(x*10)/10,math.round(y*10)/10,suffix)) end
 end
 delta("Техники",a.Power,b.Power,"%")
 delta("Урон/с",dps(a),dps(b),"")
 delta("HP",a.MaxHealth,b.MaxHealth,"")
 delta("Броня",a.Defense,b.Defense,"")
 delta("Маг. защ.",a.MagicResistance,b.MagicResistance,"%")
 delta("Чакра",a.MaxMana,b.MaxMana,"")
 delta("КД −",a.Haste,b.Haste,"%")
 delta("Бег",a.WalkSpeed,b.WalkSpeed,"")
 return table.concat(parts,"  ·  ")
end
local Icons = require(script.Parent.ItemIcons)
local Rounds = require(script.Parent.RoundController)
local View = require(script.Parent.MobaHUDView)
local HUD = { OpenFromHUD = Instance.new("BindableEvent") }
local started = false
local gold, ink, paper = View.Gold, View.Background, View.Text
local muted = Color3.fromRGB(170, 177, 183)
local selectedColor = Color3.fromRGB(66, 59, 47)
local green = Color3.fromRGB(133, 216, 164)
local messages: {[string]: string} = {
 StackFull="Достигнут лимит одного стака", Purchased="Предмет куплен", Sold="Предмет продан", NotOwned="Предмета уже нет в инвентаре",
 PriceChanged="Время полного возврата истекло. Проверь новую цену.", WalletFull="В кошельке недостаточно места",
 NotEnoughGold="Недостаточно золота", InventoryFull="Инвентарь заполнен", FullHealth="Здоровье уже полное",
 TooFar="Подойди к магазину своей базы", Dead="Герой должен быть жив", Busy="Подожди завершения операции",
}

-- Luau's string.lower handles ASCII only. The catalogue is in Russian.
local function fold(text: string): string
 local chars = {}
 for _, cp in utf8.codes(text) do
  if cp >= 0x410 and cp <= 0x42F then cp += 32 end
  if cp == 0x401 or cp == 0x451 then cp = 0x435 end
  table.insert(chars, utf8.char(cp))
 end
 return string.lower(table.concat(chars))
end

local function button(parent: Instance, name: string, caption: string): TextButton
 local b = Instance.new("TextButton")
 b.Name = name
 b.Text = caption
 b.Font = Enum.Font.GothamMedium
 b.TextSize = 13
 b.TextColor3 = paper
 b.BackgroundColor3 = View.Card
 b.BorderSizePixel = 0
 b.Parent = parent
 return b
end

function HUD.Start()
 if started then return end
 started = true
 task.spawn(function()
  local player = Players.LocalPlayer
  local state = player:WaitForChild("HeroState")
  local match = Storage:WaitForChild("SurvivalState")
  local remote = Storage:WaitForChild("ItemShop") :: RemoteEvent
  local gui = Instance.new("ScreenGui")
  gui.Name = "HeroHUD"
  gui.DisplayOrder = 10
  gui.ResetOnSpawn = false
  gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
  gui.Parent = player:WaitForChild("PlayerGui")

  local shade = View.frame(gui, "Shop", UDim2.fromScale(1,1), UDim2.new())
  shade.Visible = false
  shade.Active = true
  shade.BackgroundTransparency = .28
  local panel = View.frame(shade, "Window", UDim2.new(), UDim2.fromScale(.5,.5))
  panel.AnchorPoint = Vector2.new(.5,.5)
  View.border(panel, gold)
  local scale = Instance.new("UIScale")
  scale.Parent = panel
  -- UITextSizeConstraint uses screen pixels even inside a scaled shop.
  local limits: {UITextSizeConstraint} = {}
  local function fit(text: TextLabel)
   text.TextWrapped = true
   text.TextScaled = true
   local limit = Instance.new("UITextSizeConstraint")
   limit.MinTextSize = 4
   limit.MaxTextSize = 13
   limit.Parent = text
   table.insert(limits,limit)
  end
  local function label(parent: Instance, name: string, caption: string, size: number): TextLabel
   local l = View.label(parent, name, UDim2.new(), UDim2.new(), size)
   l.Text = caption
   l.TextTruncate = Enum.TextTruncate.None
   l.TextXAlignment = Enum.TextXAlignment.Left
   return l
  end
  local function place(obj: GuiObject, x: number, y: number, w: number, h: number)
   obj.Position = UDim2.fromOffset(x,y)
   obj.Size = UDim2.fromOffset(w,h)
  end
  local title = label(panel,"Title","Лавка шиноби",22)
  local balanceLabel = label(panel,"Gold","",16)
  balanceLabel.TextColor3 = gold
  balanceLabel.TextXAlignment = Enum.TextXAlignment.Right
  local close = button(panel,"Close","×")
  close.TextSize = 22
  local search = Instance.new("TextBox")
  search.Name = "Search"
  search.PlaceholderText = "Поиск по названию или бонусу"
  search.Text = ""
  search.ClearTextOnFocus = false
  search.Font = Enum.Font.GothamMedium
  search.TextSize = 14
  search.TextColor3 = paper
  search.PlaceholderColor3 = muted
  search.BackgroundColor3 = View.Card
  search.BorderSizePixel = 0
  search.Parent = panel

  local tabs: {[string]: TextButton} = {}
  local sections = {"Для героя","Каталог","Инвентарь","Вторая сборка"}
  for _, key in sections do tabs[key] = button(panel,key,key) end
  tabs[sections[2]].Text = "Весь каталог"
  local filters: {[string]: TextButton} = {}
  for _,key in Items.Groups do
   local chip = button(panel,key,key)
   chip.TextSize = 12
   filters[key] = chip
  end
  local list = Instance.new("ScrollingFrame")
  list.Name = "Items"
  list.BackgroundTransparency = 1
  list.BorderSizePixel = 0
  list.CanvasSize = UDim2.new()
  list.ScrollBarThickness = 4
  list.ScrollBarImageColor3 = muted
  list.Parent = panel
  list.ScrollingDirection = Enum.ScrollingDirection.Y
  local core = label(list,"Core","",13)
  local situational = label(list,"Situational","ПО СИТУАЦИИ",13)
  local upgrades = label(list,"Upgrades","УЛУЧШЕНИЯ В ИНВЕНТАРЕ",13)
  core.TextColor3 = gold
  situational.TextColor3 = green
  upgrades.TextColor3 = muted
  local empty = label(panel,"Empty","",14)
  empty.TextColor3 = muted
  empty.TextWrapped = true
  local detail = View.frame(panel,"Detail",UDim2.new(),UDim2.new())
  detail.BackgroundColor3 = View.Card
  local name = label(detail,"ItemName","",17)
  name.TextWrapped = true
  name.TextColor3 = gold
  local description = label(detail,"Bonuses","",13)
  fit(description)
  local note = label(detail,"Build","",12)
  note.TextColor3 = muted
  fit(note)
  local portrait = View.frame(detail,"Artwork",UDim2.new(),UDim2.new())
  local price = label(detail,"Price","",12)
  price.TextColor3 = muted
  local back = button(detail,"Back","Назад")
  back.BackgroundColor3 = ink
  local recipeTitle = label(detail,"Recipe","Компоненты",12)
  recipeTitle.TextColor3 = muted
  local function showArt(parent: Frame,id: string)
   local old = parent:FindFirstChild("Icon")
   if old and old:GetAttribute("ItemId") == id then return end
   if old then old:Destroy() end
   Icons.draw(parent,id)
  end
  type Component = {card: Frame, inspect: TextButton, art: Frame, caption: TextLabel, buy: TextButton}
  local parts: {Component} = {}
  for index = 1,2 do
   local card = View.frame(detail,"Part"..index,UDim2.new(),UDim2.new())
   local inspect = button(card,"Inspect","")
   inspect.Size = UDim2.new(1,0,0,42)
   inspect.BackgroundColor3 = ink
   local art = View.frame(inspect,"Art",UDim2.fromOffset(36,36),UDim2.fromOffset(3,3))
   local caption = label(inspect,"Caption","",12)
   caption.Position = UDim2.fromOffset(45,2)
   caption.Size = UDim2.new(1,-49,1,-4)
   fit(caption)
   local buy = button(card,"Buy","")
   buy.Position = UDim2.fromOffset(0,42)
   buy.Size = UDim2.new(1,0,0,28)
   table.insert(parts,{card=card,inspect=inspect,art=art,caption=caption,buy=buy})
  end
  local action = button(detail,"Trade","")
  action.TextSize = 15
  local status = label(panel,"Status","",12)
  status.TextWrapped = true
  local comparison=label(panel,"Comparison","",12)
  fit(comparison)
  comparison.TextColor3=green
  comparison.TextXAlignment=Enum.TextXAlignment.Center

  local section = sections[1]
  local group: string? = nil
  local listWidth = 0
  local narrow = false
  local selected: string? = nil
  local history: {string} = {}
  local pending: number? = nil
  local serial = 0
  local quote = 0
  local tiles: {[string]: {button: TextButton, cost: TextLabel, art: Frame, badge: TextLabel, search: string}} = {}
  -- Limit live artwork to the viewport and one extra row on either side.
  local queued=false
  local function scheduleArt()
   if queued then return end
   queued=true
   task.defer(function()
    queued=false
    if not shade.Parent then return end
    local first=list.CanvasPosition.Y/math.max(.01,scale.Scale)
    local last=first+list.Size.Y.Offset
    for id,tile in tiles do
     local y=tile.button.Position.Y.Offset
     local visible=shade.Visible and tile.button.Visible and y+94>=first-99 and y<=last+99
     local icon=tile.art:FindFirstChild("Icon")
     if visible and not icon then Icons.draw(tile.art,id)
     elseif not visible and icon then icon:Destroy() end
    end
   end)
  end
  list:GetPropertyChangedSignal("CanvasPosition"):Connect(scheduleArt)
  local refresh: () -> ()
  local function setOpen(open: boolean)
   shade.Visible = open
   player:SetAttribute("ShopOpen",open)
   if not open then search:ReleaseFocus(); scheduleArt() end
  end
  for index, id in Items.Order do
   local item = Items.Items[id]
   local tile = button(list,id,"")
   tile.LayoutOrder = index
   tile.ClipsDescendants = true
   local badge = label(tile,"Order","",13)
   badge.TextColor3 = gold
   place(badge,7,4,24,19)
   local art = View.frame(tile,"Art",UDim2.fromOffset(38,38),UDim2.fromScale(.5,0))
   art.Position = UDim2.new(.5,0,0,5)
   art.AnchorPoint = Vector2.new(.5,0)
   local caption = label(tile,"Name",item.Name,12)
   caption.Size = UDim2.new(1,-6,0,30)
   fit(caption)
   caption.Position = UDim2.fromOffset(3,44)
   caption.TextXAlignment = Enum.TextXAlignment.Center
   local cost = label(tile,"Price","",12)
   cost.Size = UDim2.new(1,0,0,16)
   cost.Position = UDim2.fromOffset(0,76)
   cost.TextXAlignment = Enum.TextXAlignment.Center
   local keywords = item.Name.." "..item.Description
   if item.Recipe and #item.Recipe == 1 then keywords ..= " "..Items.Items[item.Recipe[1]].Description end
   for _,key in Items.Groups do
    if Items.Members[key][id] then keywords ..= " "..key end
   end
   tiles[id] = {button=tile,cost=cost,art=art,badge=badge,search=fold(keywords)}
   tile.Activated:Connect(function()
    table.clear(history)
    selected = id
    status.Text = ""
    refresh()
   end)
  end

  local function layout()
   local viewport = shade.AbsoluteSize
   if viewport.X < 1 or viewport.Y < 1 then return end
   narrow = viewport.X < viewport.Y and viewport.X < 700
   local w,h = if narrow then 382 else 824, if narrow then 825 else 506
   scale.Scale = math.max(.01,math.min(1,(viewport.X-12)/w,(viewport.Y-12)/h))
   for _,limit in limits do limit.MaxTextSize = math.max(5,math.round(13*scale.Scale)) end
   panel.Size = UDim2.fromOffset(w,h)
   place(title,14,8,176,34)
   place(balanceLabel,w-177,8,121,34)
   place(close,w-46,8,34,34)
   if narrow then place(search,12,48,w-24,32) else place(search,202,9,w-404,32) end
   local tabY = if narrow then 86 else 48
   for i,key in sections do
    local tabWidth = (w-24)/#sections
    tabs[key].TextWrapped=true
    tabs[key].TextSize=if narrow then 11 else 13
    place(tabs[key],12+(i-1)*tabWidth,tabY,tabWidth-2,32)
   end
   local across = if narrow then 4 else 6
   local chipWidth = (w-24)/across
   for i,key in Items.Groups do
    place(filters[key],12+(i-1)%across*chipWidth,tabY+37+math.floor((i-1)/across)*33,chipWidth-2,30)
   end
   local top = tabY+41+math.ceil(#Items.Groups/across)*33
   listWidth = if narrow then w-24 else 474
   local detailWidth = if narrow then w-24 else w-listWidth-34
   local listHeight = if narrow then 274 else h-top-36
   place(list,12,top,listWidth,listHeight)
   place(empty,20,top+8,listWidth-22,48)
   local detailHeight = if narrow then 286 else listHeight-6
   place(detail,if narrow then 12 else listWidth+22,if narrow then top+listHeight+4 else top+6,detailWidth,detailHeight)
   place(portrait,12,9,48,48)
   place(name,69,6,detailWidth-81,36)
   place(price,69,41,detailWidth-81,17)
   place(back,detailWidth-73,9,61,31)
   local recipeY = detailHeight-121
   place(description,12,61,detailWidth-24,recipeY-112)
   place(note,12,recipeY-51,detailWidth-24,30)
   place(recipeTitle,12,recipeY-21,detailWidth-24,20)
   for i,part in parts do
    place(part.card,12+(i-1)*(detailWidth-16)/2,recipeY,(detailWidth-32)/2,70)
   end
   place(action,12,detailHeight-41,detailWidth-24,34)
   place(status,14,h-31,w-28,28)
   place(comparison,14,h-31,w-28,28)
  end
  shade:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
   layout()
   refresh()
  end)
  local function amount(attribute: string): number
   local value = state:GetAttribute(attribute)
   return if typeof(value) == "number" then value else 0
  end
  refresh = function()
   if not shade.Visible then return end
   local health = amount("CurrentHealth")
   if health <= 0 or match:GetAttribute("Phase") ~= "InProgress" or player:GetAttribute("Eliminated") then
    setOpen(false)
    return
   end
   local balance = amount("Gold")
   balanceLabel.Text = tostring(balance).." зол."
   local owned: {[string]: boolean} = {}
   local count = 0
   for _,id in Items.Order do
    if state:GetAttribute("Own_"..id) then owned[id] = true; count += 1 end
   end
   -- An upgrade replaces its component. Do not steer the user back to it.
   local upgraded: {[string]: string} = {}
   for id in owned do
    local components: {string} = Items.Items[id].Recipe or {}
    for _,part in components do
     if Items.Items[part].Recipe then upgraded[part] = id end
    end
   end
   local hero = tostring(player:GetAttribute("HeroId"))
   local second=section==sections[4]
   local guide = (section == sections[1] or second) and Items.Picks[hero] ~= nil
   local styles=Items.Styles[hero]
   if styles then
    tabs[sections[1]].Text=styles[1]
    tabs[sections[4]].Text=styles[2]
   end
   local bag = section == sections[3]
   for key,chip in filters do
    chip.BackgroundColor3 = if group == key then gold else View.Card
    chip.TextColor3 = if group == key then ink else paper
   end
   for _,key in sections do
    local tab = tabs[key]
    local active = key == section and group == nil
    tab.BackgroundColor3 = if active then gold else View.Card
    tab.TextColor3 = if active then ink else muted
   end
   tabs[sections[3]].Text = string.format("Инвентарь %d/%d",count,Items.Slots)
   local filter = group
   local query = fold(search.Text)
   local now = workspace:GetServerTimeNow()
   local first: string? = nil
   local nextBuy: string? = nil
   local reasons: {[string]: string} = {}
   local columns = if guide or narrow then 3 else 4
   local width = math.floor((listWidth-6-(columns-1)*5)/columns)
   local x,y = 0,0
   local function heading(header: TextLabel)
    if x > 0 then x = 0; y += 99 end
    place(header,1,y,listWidth-8,24)
    y += 24
   end
   local function show(id: string, badge: string, reason: string?)
    local tile = tiles[id]
    local item = Items.Items[id]
    place(tile.button,x*(width+5),y,width,94)
    x += 1
    if x == columns then x = 0; y += 99 end
    tile.badge.Text = if badge~="" then badge elseif item.ActiveCooldown then "◆" elseif item.PassiveCooldown then "◇" else ""
    if reason then reasons[id] = reason end
    first = first or id
    if bag then
     tile.cost.Text = tostring(Rules.saleValue(id,amount("RefundUntil_"..id),now)).." зол."
    elseif guide and upgraded[id] and not owned[id] then
     tile.cost.Text = "Улучшено"
    elseif owned[id] and not item.Stack then
     tile.cost.Text = "В инвентаре"
    else
     tile.cost.Text = tostring(Rules.purchaseCost(owned,id)).." зол."
    end
    if item.Stack then tile.cost.Text ..= " · ×"..amount("Count_"..id) end
    tile.button:SetAttribute("Upgraded",guide and upgraded[id] ~= nil and not owned[id])
    tile.cost.TextColor3 = if not bag and (owned[id] or (guide and upgraded[id])) then green else gold
   end
   core.Visible = guide
   situational.Visible = guide
   local hasUpgrades = false
   if guide then
    local heroName = Heroes[hero].Name:gsub(" ·.*","")
    core.Text = heroName.."   /   ПОРЯДОК ПОКУПКИ"
    heading(core)
    local picks: {Items.Pick} = if second then Items.Alternate[hero] else Items.Picks[hero]
    for index,pick in picks do
     show(pick.Id,tostring(index),pick.Reason)
     if not owned[pick.Id] and not upgraded[pick.Id] then nextBuy = nextBuy or pick.Id end
    end
    heading(situational)
    for _,pick in Items.Situational[hero] do show(pick.Id,"",pick.Reason) end
   end
   for _,id in Items.Order do
    local tile = tiles[id]
    if guide then
     local recipe = Items.Items[id].Recipe
     if not reasons[id] and recipe and #recipe == 1 and owned[recipe[1]] and not owned[id] then
      if not hasUpgrades then heading(upgrades); hasUpgrades = true end
      show(id,"","Улучшает «"..Items.Items[recipe[1]].Name.."» в занятом слоте.")
     end
     tile.button.Visible = reasons[id] ~= nil
    else
     local matches = (not bag or owned[id] == true) and (not filter or Items.Members[filter][id] == true)
     tile.button.Visible = matches and tile.search:find(query,1,true) ~= nil
     if tile.button.Visible then show(id,"",nil) end
    end
   end
   upgrades.Visible = hasUpgrades
   scheduleArt()
   list.CanvasSize = UDim2.fromOffset(0,y+(if x > 0 then 99 else 0))
   local rootId = history[1] or selected
   if not rootId or not tiles[rootId].button.Visible then
    table.clear(history)
    selected = nextBuy or first
   end
   for id,tile in tiles do tile.button.BackgroundColor3 = if selected == id then selectedColor else View.Card end
   empty.Visible = first == nil
   empty.Text = if bag and count == 0 then "Инвентарь пуст" else "Предметы не найдены"
   detail.Visible = selected ~= nil
   comparison.Visible=not bag and selected~=nil and status.Text==""
   if not selected then return end
   local id = selected :: string
   if comparison.Visible then comparison.Text=preview(hero,amount("Level"),owned,id) end
   local item = Items.Items[id]
   showArt(portrait,id)
   back.Visible = #history > 0
   name.Size = UDim2.new(1,if back.Visible then -147 else -81,0,36)
   name.TextSize = if back.Visible then 14 else 16
   name.Text = item.Name
   description.Text = item.Description
   local base = if item.Recipe and #item.Recipe == 1 then Items.Items[item.Recipe[1]] else nil
   if base then description.Text = base.Description.."\n"..item.Description end
   local deadline = amount("RefundUntil_"..id)
   local cost = Rules.purchaseCost(owned,id)
   local room = Rules.hasRoom(owned,id)
   local fullHealth = item.Heal ~= nil and health >= (amount("MaxHealth"))
   quote = Rules.saleValue(id,deadline,now)
   local map = workspace:FindFirstChild("Map")
   local shops = if map then map:FindFirstChild("Shops") else nil
   local shop = if shops then shops:FindFirstChild(tostring(player:GetAttribute("TeamId"))) else nil
   local root = if player.Character then player.Character:FindFirstChild("HumanoidRootPart") else nil
   local nearby = shop and shop:IsA("BasePart") and root and root:IsA("BasePart")
    and (root.Position-shop.Position).Magnitude <= Config.ShopDistance
   local finished = owned[id] or (guide and upgraded[id] ~= nil)
   price.Text = if cost < item.Cost and not finished and not bag
    then string.format("Осталось %d из %d зол.",cost,item.Cost)
    else tostring(item.Cost).." зол."
   recipeTitle.Visible = not bag and item.Recipe ~= nil
   recipeTitle.Text = if finished then "Компоненты" elseif Input.MouseEnabled then "Состав    ·    Покупка по ПКМ или по цене" else "Состав    ·    Нажми на цену для покупки"
   for index,part in parts do
    local partId = if item.Recipe then item.Recipe[index] else nil
    part.card.Visible = not bag and partId ~= nil
    if partId and not bag then
     local component = Items.Items[partId]
     local paid = owned[partId]
     local amountDue = Rules.purchaseCost(owned,partId)
     local roomForPart = Rules.hasRoom(owned,partId)
     local available = not finished and not paid and nearby and roomForPart and balance >= amountDue and not pending
     showArt(part.art,partId)
     part.caption.Text = component.Name
     part.caption.TextColor3 = if paid then green else paper
     local buy = part.buy
     buy.Active = available == true
     buy.AutoButtonColor = buy.Active
     buy.BackgroundColor3 = if buy.Active then gold elseif paid then Color3.fromRGB(25,59,49) else Color3.fromRGB(41,48,56)
     buy.TextColor3 = if buy.Active then ink elseif paid then green else muted
     buy.Text = if paid then "✓ Куплено" elseif finished then "В составе"
      elseif not roomForPart then "Нет места" else (if buy.Active then "Купить · " else "")..amountDue.." зол."
    end
   end
   if bag then
    local remaining = math.ceil(deadline-now)
    note.Text = (if item.Stack then "За 1 шт. · " else "")..(if remaining > 0 then "Полный возврат ещё "..remaining.." с" else "Возврат 50% стоимости")
    action.Text = (if item.Stack then "Продать 1 шт. за " else "Продать за ")..quote.." зол."
    action.Active = pending == nil and balance + quote <= Config.MaxGold
    if balance + quote > Config.MaxGold then action.Text = "Кошелёк заполнен" end
   else
    note.Text = if guide then reasons[id] or "" elseif group == "Маг. урон" and Items.MagicHints[id] then Items.MagicHints[id] elseif item.Lore then item.Lore else ""
    if item.Stack then note.Text = string.format("КД %g с · В ячейке %d/%d",item.ActiveCooldown or (item.Throw :: any).Cooldown,amount("Count_"..id),Items.StackLimit) end
    local stackFull = item.Stack ~= nil and amount("Count_"..id)>=Items.StackLimit
    action.Active = not stackFull and pending == nil and (item.Stack ~= nil or not owned[id]) and room and not fullHealth and balance >= cost
    action.Text = if stackFull then "В ячейке уже "..Items.StackLimit.." шт." elseif owned[id] and not item.Stack then "В инвентаре" elseif not room then "Нет места в инвентаре"
     elseif fullHealth then "Здоровье полное" elseif balance < cost then "Не хватает "..(cost-balance).." зол."
     else (if cost < item.Cost then "Собрать за " else "Купить за ")..cost.." зол."
   end
   if guide and upgraded[id] and not owned[id] then
    action.Active = false
    action.Text = "Уже улучшено"
    note.Text = "В инвентаре есть улучшение «"..Items.Items[upgraded[id]].Name.."»."
   end
   if not nearby then
    action.Text = "Подойди к своей лавке"
    action.Active = false
   end
   action.AutoButtonColor = action.Active
   action.BackgroundColor3 = if action.Active then gold else ink
   action.TextColor3 = if action.Active then ink else muted
  end
  local function navigate(page: string, filter: string?, id: string?)
   table.clear(history)
   section = page
   group = filter
   selected = id
   search.Text = ""
   list.CanvasPosition = Vector2.zero
   status.Text = ""
   refresh()
   if id and tiles[id] then
    local row = tiles[id].button.Position.Y.Offset
    list.CanvasPosition = Vector2.new(0,math.max(0,row+94-list.Size.Y.Offset)*scale.Scale)
   end
  end
  back.Activated:Connect(function()
   if #history == 0 then return end
   selected = table.remove(history)
   status.Text = ""
   refresh()
  end)
  for _,key in sections do
   tabs[key].Activated:Connect(function() navigate(key,nil,nil) end)
  end
  for _,key in Items.Groups do
   filters[key].Activated:Connect(function() navigate(sections[2],if key == group then nil else key,nil) end)
  end
  search:GetPropertyChangedSignal("Text"):Connect(function()
   table.clear(history)
   if (section == sections[1] or section == sections[4]) and search.Text ~= "" then section = sections[2] end
   list.CanvasPosition = Vector2.zero
   refresh()
  end)
  local function trade(id: string,selling: boolean)
   if pending or not shade.Visible then return end
   serial += 1
   local request = serial
   pending = request
   if selling then remote:FireServer(request,id,"Sell",quote,Rounds.Current())
   else remote:FireServer(request,id,Rounds.Current()) end
   status.Text = ""
   refresh()
   task.delay(4,function()
    if pending ~= request then return end
    pending = nil
    status.Text = "Ответ задержался. Проверь инвентарь."
    refresh()
   end)
  end
  action.Activated:Connect(function()
   if selected and action.Active then trade(selected,section == sections[3]) end
  end)
  for index,part in parts do
   local function component(): string?
    if not selected or not part.card.Visible or section == sections[3] then return nil end
    local recipe = Items.Items[selected].Recipe
    return if recipe then recipe[index] else nil
   end
   part.inspect.Activated:Connect(function()
    local id = component()
    if not id or not selected then return end
    table.insert(history,selected)
    selected = id
    status.Text = ""
    refresh()
   end)
   local function buyPart()
    local id = component()
    if id and part.buy.Active then trade(id,false) end
   end
   part.buy.Activated:Connect(buyPart)
   part.inspect.MouseButton2Click:Connect(buyPart)
   part.buy.MouseButton2Click:Connect(buyPart)
  end
  for id,tile in tiles do
   tile.button.MouseButton2Click:Connect(function()
    if section == sections[3] or not tile.button.Visible or pending then return end
    if tile.button:GetAttribute("Upgraded") then return end
    if not Items.Items[id].Stack and state:GetAttribute("Own_"..id) then return end
    trade(id,false)
   end)
  end
  close.Activated:Connect(function() setOpen(false) end)
  local function browse(id: string?)
   if match:GetAttribute("Phase") ~= "InProgress" or player:GetAttribute("Spectating") then return end
   setOpen(true)
   layout()
   navigate(if id then sections[3] else sections[1],nil,id)
  end
  HUD.OpenFromHUD.Event:Connect(browse)
  Input.InputBegan:Connect(function(input,processed)
   if processed or Input:GetFocusedTextBox() then return end
   if input.KeyCode == Enum.KeyCode.Escape then setOpen(false)
   elseif input.KeyCode == Enum.KeyCode.B then
    if shade.Visible then setOpen(false) else browse(nil) end
   end
  end)
  remote.OnClientEvent:Connect(function(kind,request,success,reason,roundId)
   if not Rounds.Accepts(roundId) then return end
   if kind == "Open" then
    browse(nil)
   elseif kind == "Result" and request == pending then
    pending = nil
    status.Text = messages[reason] or "Операция недоступна"
    status.TextColor3 = if success then green else gold
    task.delay(1.8,function() if request==serial then status.Text="";refresh() end end)
    refresh()
   end
  end)
  Rounds.Watch(function()
   pending = nil
   setOpen(false)
   search.Text = ""
   section = sections[1]
   group = nil
   selected = nil
   status.Text = ""
  end)
  state:GetAttributeChangedSignal("Revision"):Connect(refresh)
  match:GetAttributeChangedSignal("Phase"):Connect(refresh)
  player:GetAttributeChangedSignal("Eliminated"):Connect(refresh)
  player:GetAttributeChangedSignal("HeroId"):Connect(function()
   navigate(sections[1],nil,nil)
  end)
  task.spawn(function()
   while gui.Parent do
    task.wait(.25)
    if shade.Visible then refresh() end
   end
  end)
 end)
end
return HUD
