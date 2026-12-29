--!strict
local I18n = require(script.Parent.Parent.Localization)
local Players = game:GetService("Players")
local Storage = game:GetService("ReplicatedStorage")
local Input = game:GetService("UserInputService")
local Text = game:GetService("TextService")
local Shared = Storage:WaitForChild("Shared")
local Items = require(Shared.Config.ItemConfig)
local Config = require(Shared.Config.ProgressionConfig)
local Progression=require(Shared.Game.ProgressionRules)
local Rules=Progression.configure(Config,Items.Items)
local Suggestions = require(Shared.Game.ShopSuggestions)
local ShopZone = require(Shared.Game.ShopZone)
local QuickShop = require(script.Parent.QuickShopView)
local preview = require(Shared.Game.EquipmentPreview)
local BuildTabs = require(script.Parent.ShopBuildTabs)
local Settings = require(script.Parent.AccountSettings)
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
 NotEnoughGold="Недостаточно золота", InventoryFull="Инвентарь заполнен",
 BaseOnly="Расходники доступны только на своей базе", FullHealth="Здоровье уже полное",
 Dead="Герой должен быть жив", Busy="Подожди завершения операции",
}

-- Fold Latin and Cyrillic text for case- and accent-insensitive searches.
local function fold(text: string): string
 local chars = {}
 local accents = {"aàáâãäåąăạảấầẩẫậắằẳẵặ","cçćč","dđ","eèéêëęẹẻẽếềểễệ","gğ","iìíîïıịỉĩ","lł","nñń","oòóôõöøơọỏốồổỗộớờởỡợ","sśş","uùúûüưụủũứừửữự","yýÿỳỵỷỹ","zżź"}
 for _, cp in utf8.codes(text) do
  if cp >= 0x410 and cp <= 0x42F then cp += 32 end
  if cp == 0x401 or cp == 0x451 then cp = 0x435 end
  if cp>=192 and cp<=222 and cp~=215 then cp+=32 end
  if cp==304 then cp=105 end
  if (cp>=0x100 and cp<=0x137 or cp>=0x14A and cp<=0x177 or cp>=0x1EA0 and cp<=0x1EF9) and cp%2==0 then cp+=1 end
  if (cp>=0x139 and cp<=0x148 or cp>=0x179 and cp<=0x17E) and cp%2==1 then cp+=1 end
  if cp==0x1A0 or cp==0x1AF then cp+=1 end
  local char = utf8.char(cp)
  if cp>127 and cp<0x2000 then
   for _, group in accents do
    if group:find(char,1,true) then char=group:sub(1,1);break end
   end
  end
  table.insert(chars,char)
 end
 return string.lower(table.concat(chars))
end

local function button(parent: Instance, name: string, caption: string): TextButton
 local b = Instance.new("TextButton")
 b.Name = name
 I18n.set(b, caption)
 b.Font = Enum.Font.GothamMedium
 b.TextSize = 13
 b.TextColor3 = paper
 b.BackgroundColor3 = View.Card
 b.BorderSizePixel = 0
 View.round(b,6)
 b.Parent = parent
 return b
end

local function scroll(parent: GuiObject, name: string, thickness: number): ScrollingFrame
 local frame = Instance.new("ScrollingFrame")
 frame.Name = name
 frame.BackgroundTransparency = 1
 frame.BorderSizePixel = 0
 frame.CanvasSize = UDim2.new()
 frame.ScrollBarThickness = thickness
 frame.ScrollBarImageColor3 = muted
 frame.ScrollingDirection = Enum.ScrollingDirection.Y
 frame.Parent = parent
 return frame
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
  local function visibility() gui.Enabled = not player:GetAttribute("InVillage") end
  player:GetAttributeChangedSignal("InVillage"):Connect(visibility)
  visibility()
  gui.DisplayOrder = 10
  gui.ResetOnSpawn = false
  gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
  gui.Parent = player:WaitForChild("PlayerGui")

  local shade = View.frame(gui, "Shop", UDim2.fromScale(1,1), UDim2.new())
  shade.Visible = false
  shade.Active = true
  shade.BackgroundTransparency = .52
  local panel = View.frame(shade, "Window", UDim2.new(), UDim2.fromScale(.5,.5))
  panel.AnchorPoint = Vector2.new(.5,.5)
  panel.BackgroundColor3 = View.Ink
  View.round(panel,12)
  View.rim(panel,View.Brass,1.5)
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
   I18n.set(l, caption)
   l.TextTruncate = Enum.TextTruncate.None
   l.TextXAlignment = Enum.TextXAlignment.Left
   return l
  end
  local function place(obj: GuiObject, x: number, y: number, w: number, h: number)
   obj.Position = UDim2.fromOffset(x,y)
   obj.Size = UDim2.fromOffset(w,h)
  end
  local title = label(panel,"Title","Лавка шиноби",22)
  title.Font = Enum.Font.GothamBold
  title.TextColor3 = gold
  local balanceLabel = label(panel,"Gold","",16)
  balanceLabel.TextColor3 = gold
  balanceLabel.TextXAlignment = Enum.TextXAlignment.Right
  local close = button(panel,"Close","×")
  close.TextSize = 22
  local search = Instance.new("TextBox")
  search.Name = "Search"
  I18n.set(search, "Поиск по названию или бонусу")
  search.Text = ""
  search.ClearTextOnFocus = false
  search.Font = Enum.Font.GothamMedium
  search.TextSize = 14
  search.TextColor3 = paper
  search.PlaceholderColor3 = muted
  search.BackgroundColor3 = View.Card
  search.BorderSizePixel = 0
  View.round(search,6)
  search.Parent = panel

  local tabs: {[string]: TextButton} = {}
  local guidePage, catalogPage, bagPage = "Для героя","Каталог","Инвентарь"
  local sections = {guidePage,catalogPage,bagPage}
  for _,key in sections do tabs[key] = button(panel,key,key) end
  I18n.set(tabs[guidePage], "Сборки")
  local filters: {[string]: TextButton} = {}
  local rail = scroll(panel,"Categories",3)
  rail.Visible = false
  for _,key in Items.Groups do
   local chip = button(panel,key,key)
   chip.TextSize = 12
   filters[key] = chip
  end
  local list = scroll(panel,"Items",4)
  local summary = label(list,"BuildDescription","",13)
  summary.TextWrapped = true
  summary.TextColor3 = muted
  local due = label(list,"Remaining","",13)
  due.TextColor3 = gold
  due.TextXAlignment = Enum.TextXAlignment.Right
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
  detail.BackgroundColor3 = Color3.fromRGB(28,40,55)
  View.round(detail,9)
  local name = label(detail,"ItemName","",17)
  name.TextWrapped = true
  name.TextColor3 = gold
  local description = label(detail,"Bonuses","",13)
  fit(description)
  local note = label(detail,"Build","",12)
  note.TextColor3 = muted
  fit(note)
  -- Keep prices and purchase targets fixed while a long description scrolls.
  local info = scroll(detail,"Details",3)
  info.Visible = false
  info.AutomaticCanvasSize = Enum.AutomaticSize.Y
  local stack = Instance.new("UIListLayout")
  stack.SortOrder = Enum.SortOrder.LayoutOrder
  stack.Padding = UDim.new(0,4)
  stack.Parent = info
  note.LayoutOrder = 1
  local described: string? = nil
  local portrait = View.frame(detail,"Artwork",UDim2.new(),UDim2.new())
  View.rim(portrait,View.Brass,1)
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
  for index = 1,3 do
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
  action.TextSize = 14
  action.TextWrapped = true
  local pin = button(detail,"Priority","Приоритет")
  View.rim(pin,View.Brass,1)
  local status = label(panel,"Status","",12)
  status.TextWrapped = true
  local comparison=label(panel,"Comparison","",12)
  fit(comparison)
  comparison.TextColor3=green
  comparison.TextXAlignment=Enum.TextXAlignment.Center

  local section = guidePage
  local expanded = false
  local priority: string? = nil
  local group: string? = nil
  local catalogX, catalogWidth, listTop, listHeight = 0,0,0,0
  local narrow = false
  local touch = false
  local tradeHeight = 34
  local selected: string? = nil
  local history: {string} = {}
  local pending: number? = nil
  local serial = 0
  local quote = 0
  local trade: (string, boolean) -> ()
  local quick = QuickShop.new(gui,function() HUD.OpenFromHUD:Fire() end,function(id)
   if not shade.Visible then trade(id,false) end
  end)
  local tiles: {[string]: {button: TextButton, cost: TextLabel, art: Frame, badge: TextLabel, caption: TextLabel, rim: UIStroke, keywords: string, search: string}} = {}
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
  local buildTabs = BuildTabs.new(panel,function(id)
   local hero = tostring(player:GetAttribute("HeroId"))
   local active = Suggestions.build(hero,Settings.build(hero))
   if not active or active.Id == id then return end
   Settings.selectBuild(hero,id)
   priority = nil
   selected = nil
   expanded = false
   table.clear(history)
   list.CanvasPosition = Vector2.zero
   I18n.set(status, "")
   refresh()
  end,function()
   expanded = not expanded
   list.CanvasPosition = Vector2.zero
   refresh()
  end)
  local function setOpen(open: boolean)
   if open and match:GetAttribute("MatchMode")=="Arena" then return end
   shade.Visible = open
   quick.dock.Visible = false
   player:SetAttribute("ShopOpen",open)
   if not open then search:ReleaseFocus(); scheduleArt(); refresh() end
  end
  for index, id in Items.Order do
   local item = Items.Items[id]
   local tile = button(list,id,"")
   tile.LayoutOrder = index
   tile.ClipsDescendants = true
   local badge = label(tile,"Order","",13)
   badge.TextColor3 = gold
   place(badge,1,1,18,18)
   badge.TextXAlignment = Enum.TextXAlignment.Center
   badge.ZIndex = 2
   badge.BackgroundColor3 = View.Ink
   View.round(badge,5)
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
   local rim = View.rim(tile,gold,1.6)
   rim.Enabled = false
   tiles[id] = {button=tile,cost=cost,art=art,badge=badge,caption=caption,rim=rim,keywords=keywords,search=fold(keywords.." "..I18n.text(keywords))}
   tile.Activated:Connect(function()
    table.clear(history)
    selected = id
    I18n.set(status, "")
    refresh()
   end)
  end

  local function layout()
   local viewport = shade.AbsoluteSize
   if viewport.X < 1 or viewport.Y < 1 then return end
   narrow = viewport.X < viewport.Y and viewport.X < 700
   touch = Input.PreferredInput == Enum.PreferredInput.Touch and not narrow
   local compact = viewport.X < 850 or viewport.Y < 460
   local w = if narrow then 382 elseif compact then 784 else 904
   local h = if narrow then 825 elseif compact then 420 else 480
   if touch then
    -- Fill the safe area first. Scale down only when even two columns and
    -- the recipe cannot fit alongside each other at their native size.
    local factor = math.max(.01,math.min(1,(viewport.X-12)/568,(viewport.Y-12)/364))
    w = math.clamp(math.floor((viewport.X-12)/factor),568,1040)
    h = math.clamp(math.floor((viewport.Y-12)/factor),364,560)
   end
   scale.Scale = math.max(.01,math.min(1,(viewport.X-12)/w,(viewport.Y-12)/h))
   for _,limit in limits do limit.MaxTextSize = math.max(5,math.round(13*scale.Scale)) end
   panel.Size = UDim2.fromOffset(w,h)
   title.Visible = not touch or w*scale.Scale >= 820
   place(title,if touch then math.ceil(182/scale.Scale) else 14,8,176,34)
   place(balanceLabel,w-177,8,if touch then 114 else 121,34)
   place(close,if touch then w-50 else w-49,6,if touch then 44 else 38,if touch then 42 else 38)
   I18n.set(search, if touch then "Найти предмет" else "Поиск по названию или бонусу")
   if touch then
    -- Leave the top-left corner free for Roblox menu and chat buttons.
    local left = title.Position.X.Offset+(if title.Visible then 188 else 0)
    place(search,left,6,w-left-178,42)
   elseif narrow then place(search,12,48,w-24,32) else place(search,202,9,w-404,32) end
   local tabY = if narrow then 86 elseif touch then 56 else 48
   local mobileDetailWidth = math.clamp(math.floor(w*.414),256,352)
   local tabWidth = (if touch then w-30-mobileDetailWidth else w-24)/#sections
   for i,key in sections do
    tabs[key].TextWrapped=true
    tabs[key].TextSize=if narrow then 11 elseif touch and tabWidth < 110 then 12 else 13
    place(tabs[key],12+(i-1)*tabWidth,tabY,tabWidth-2,if touch then 40 else 32)
   end
   local across = if narrow then 4 else 1
   local chipWidth = if narrow then (w-24)/across elseif touch then 94 elseif compact then 104 else 114
   local chipStep = if narrow then 33 elseif touch then 44 else (h-tabY-73)/#Items.Groups
   local top = if narrow then tabY+41+math.ceil(#Items.Groups/across)*33 elseif touch then tabY+46 else tabY+37
   listHeight = if narrow then 274 else h-top-36
   if touch then
    place(rail,10,top,chipWidth+3,listHeight)
    rail.CanvasSize = UDim2.fromOffset(0,chipStep*#Items.Groups)
   end
   for i,key in Items.Groups do
    filters[key].Parent = if touch then rail else panel
    local x = if touch then 0 else 12+(i-1)%across*chipWidth
    local y = (if touch then 0 else tabY+37)+math.floor((i-1)/across)*chipStep
    place(filters[key],x,y,chipWidth-2,chipStep-3)
   end
   local listX = if narrow then 12 else chipWidth+20
   local listWidth = if narrow then w-24 elseif touch then w-listX-mobileDetailWidth-22 elseif compact then 326 else 414
   catalogX,catalogWidth,listTop = listX,listWidth,top
   local detailWidth = if narrow then w-24 else w-listX-listWidth-22
   place(empty,listX+8,top+8,listWidth-22,48)
   local detailHeight = if narrow then 286 elseif touch then h-tabY-36 else listHeight
   place(detail,if narrow then 12 else listX+listWidth+10,if narrow then top+listHeight+4 elseif touch then tabY else top,detailWidth,detailHeight)
   place(portrait,12,9,48,48)
   place(name,69,6,detailWidth-81,36)
   place(price,69,41,detailWidth-81,17)
   place(back,detailWidth-73,9,61,if touch then 40 else 31)
   tradeHeight = if touch then 42 else 34
   local partHeight = if touch then 82 else 70
   local recipeY = detailHeight-tradeHeight-partHeight-17
   info.Visible = touch
   for _,line in {description,note} do
    line.Parent = if touch then info else detail
    line.TextScaled = not touch
    line.AutomaticSize = Enum.AutomaticSize.None
   end
   if not touch then
    place(description,12,61,detailWidth-24,recipeY-112)
    place(note,12,recipeY-51,detailWidth-24,30)
   end
   place(recipeTitle,12,recipeY-21,detailWidth-24,20)
   for i,part in parts do
    place(part.card,12+(i-1)*(detailWidth-16)/2,recipeY,(detailWidth-32)/2,partHeight)
    part.buy.Size = UDim2.new(1,0,0,partHeight-42)
    part.buy.TextSize = if touch then 12 else 13
   end
   place(pin,12,detailHeight-tradeHeight-7,if touch then 90 else 110,tradeHeight)
   pin.TextSize = if touch then 12 else 13
   action.TextSize = if touch then 13 else 14
   place(status,14,h-31,w-28,28)
   place(comparison,14,h-31,w-28,28)
  end
  local function amount(attribute: string): number
   local value = state:GetAttribute(attribute)
   return if typeof(value) == "number" then value else 0
  end
  local function inBase(): boolean
   local model = player.Character
   local root = if model then model:FindFirstChild("HumanoidRootPart") else nil
   return root ~= nil and root:IsA("BasePart") and ShopZone.contains(player:GetAttribute("TeamId"),root.Position)
  end
  local function playing(): boolean
   return match:GetAttribute("MatchMode")~="Arena" and match:GetAttribute("Phase") == "InProgress" and amount("CurrentHealth") > 0
    and not player:GetAttribute("Eliminated") and not player:GetAttribute("Spectating")
    and not player:GetAttribute("HeroSelectionOpen") and player:GetAttribute("HeroId") ~= nil
  end
  local onBase = false
  local owned: {[string]: boolean} = {}
  local count = 0
  local function inventory()
   table.clear(owned)
   count = 0
   for _,id in Items.Order do
    if state:GetAttribute("Own_"..id) then owned[id] = true; count += 1 end
   end
  end
  refresh = function()
   if not playing() then
    if shade.Visible then setOpen(false) end
    quick.dock.Visible = false
    return
   end
   local hero = tostring(player:GetAttribute("HeroId"))
   local build = Suggestions.build(hero,Settings.build(hero))
   local balance = amount("Gold")
   local upgraded = Suggestions.upgrades(owned)
   if priority and (owned[priority] or upgraded[priority]) then priority = nil end
   if not shade.Visible then
    if Input.PreferredInput == Enum.PreferredInput.Touch and (player:GetAttribute("TouchSkillHeld") or player:GetAttribute("SelectingCloneTarget")
     or player:GetAttribute("SelectingItem") or player:GetAttribute("StatsOpen") or player:GetAttribute("DeveloperConsoleOpen")) then
     quick.dock.Visible = false
     return
    end
    quick.show(balance,Suggestions.offers(owned,balance,if build then Suggestions.path(owned,build) else {},priority),pending ~= nil,I18n.source(status),status.TextColor3)
    return
   end
   local health = amount("CurrentHealth")
   onBase = inBase()
   I18n.set(balanceLabel, tostring(balance).." зол.")
   local guide = section == guidePage and build ~= nil
   local bag = section == bagPage
   local mobile = Input.PreferredInput == Enum.PreferredInput.Touch
   local listWidth = catalogWidth
   rail.Visible = touch and not guide
   if guide and build then
    listWidth += catalogX-12
    local top = if narrow then 126 else listTop
    local bar = buildTabs.show(Items.Builds[hero],build,mobile,expanded,top,listWidth,scale.Scale)
    place(list,12,top+bar,listWidth,listTop+listHeight-top-bar)
   else
    buildTabs.hide()
    place(list,catalogX,listTop,listWidth,listHeight)
   end
   for key,chip in filters do
    chip.Visible = not guide
    chip.BackgroundColor3 = if group == key then gold else View.Card
    chip.TextColor3 = if group == key then ink else paper
   end
   for _,key in sections do
    local tab = tabs[key]
    local active = key == section and group == nil
    tab.BackgroundColor3 = if active then gold else View.Card
    tab.TextColor3 = if active then ink else muted
   end
   I18n.set(tabs[bagPage], string.format("Инвентарь %d/%d",count,Items.Slots))
   local filter = group
   local query = fold(search.Text)
   local now = workspace:GetServerTimeNow()
   local first: string? = nil
   local nextBuy: string? = nil
   local reasons: {[string]: string} = {}
   local compactTiles = guide and (mobile or listWidth < 450)
   local columns = if guide then Items.Slots elseif touch and listWidth < 286 then 2 elseif listWidth < 400 then 3 else 4
   local gap = if compactTiles then 4 else 6
   local width = math.floor((listWidth-8-(columns-1)*gap)/columns)
   local tileHeight = if compactTiles then math.clamp(math.floor((list.Size.Y.Offset-54)/2),60,72) else 94
   local step = tileHeight+gap
   local x,y = 0,0
   local function heading(header: TextLabel)
    if x > 0 then x = 0; y += step end
    local h = if compactTiles then 22 else 28
    place(header,2,y,listWidth-10,h)
    y += h
   end
   local function show(id: string, badge: string, reason: string?)
    local tile = tiles[id]
    local item = Items.Items[id]
    place(tile.button,2+x*(width+gap),y+2,width,tileHeight)
    x += 1
    if x == columns then x = 0; y += step end
    local done = guide and (owned[id] or upgraded[id] ~= nil)
    local nextItem = guide and id == nextBuy
    tile.rim.Enabled = nextItem or item.Legendary==true
    tile.rim.Color = if nextItem then gold else Color3.fromRGB(225,145,58)
    tile.caption.Visible = not compactTiles
    local side = if compactTiles then math.min(width-4,tileHeight-22,48) else 38
    tile.art.Size = UDim2.fromOffset(side,side)
    tile.cost.Position = UDim2.fromOffset(0,tileHeight-18)
    I18n.set(tile.badge, if done and not compactTiles then "✓" elseif priority==id then "★" elseif badge~="" then badge elseif item.ActiveCooldown then "◆" elseif item.PassiveCooldown then "◇" else "")
    tile.badge.Visible = tile.badge.Text ~= ""
    tile.badge.TextColor3 = if done or nextItem then View.Ink else gold
    tile.badge.BackgroundColor3 = if done then green elseif nextItem then gold else View.Ink
    tile.badge.BackgroundTransparency = if guide then 0 else 1
    if reason then reasons[id] = reason end
    first = first or id
    local costText
    if bag then
     costText = tostring(Rules.saleValue(id,amount("RefundUntil_"..id),now)).." зол."
    elseif not item.Permanent and not onBase then
     costText = "На базе · "..item.Cost
    elseif done then
     costText = if compactTiles then "✓" elseif owned[id] then "Куплено" else "Улучшено"
    elseif owned[id] and not item.Stack then
     costText = "В инвентаре"
    else
     costText = tostring(Rules.purchaseCost(owned,id))..(if guide then "" else " зол.")
    end
    if item.Stack and (bag or onBase) then costText ..= " · ×"..amount("Count_"..id) end
    I18n.set(tile.cost, costText)
    tile.button:SetAttribute("Upgraded",guide and upgraded[id] ~= nil and not owned[id])
    tile.cost.TextColor3 = if not bag and not item.Permanent and not onBase then muted
     elseif not bag and (owned[id] or (guide and upgraded[id])) then green else gold
   end
   core.Visible = guide
   due.Visible = guide
   summary.Visible = guide and (not mobile or expanded)
   situational.Visible = false
   local hasUpgrades = false
   if guide and build then
    local progress = Suggestions.progress(owned,build.Items,upgraded)
    nextBuy = progress.nextBuy
    if summary.Visible then
     I18n.set(summary, build.Description)
     local bounds = Text:GetTextSize(summary.Text,summary.TextSize,summary.Font,Vector2.new(listWidth-14,1000))
     y = bounds.Y+8
     place(summary,2,0,listWidth-10,y)
    end
    I18n.set(core, (if listWidth < 355 then "СБОРКА" else "ПОРЯДОК ПОКУПКИ").."  "..progress.completed.."/"..#build.Items)
    I18n.set(due, if progress.remaining == 0 then "Собрано ✓" else "Осталось "..progress.remaining..(if compactTiles then "" else " из "..progress.total.." зол."))
    due.TextColor3 = if progress.remaining == 0 then green else gold
    heading(core)
    due.Position,due.Size = core.Position,core.Size
    for index,id in build.Items do
     show(id,tostring(index),Items.advice(id))
    end
    heading(upgrades)
    hasUpgrades=true
    I18n.set(upgrades, "ПОЗДНЯЯ ИГРА")
    if progress.completed==#build.Items then nextBuy=Suggestions.progress(owned,build.Late,upgraded).nextBuy end
    for _,id in build.Late do
     if not reasons[id] then show(id,"",Items.advice(id)) end
    end
    if #build.Situational > 0 then
     situational.Visible = true
     heading(situational)
     for _,id in build.Situational do if not reasons[id] then show(id,"",Items.advice(id)) end end
    end
   end
   for _,id in Items.Order do
    local tile = tiles[id]
    if guide then
     local recipe = Items.Items[id].Recipe
     if not reasons[id] and recipe and (#recipe==1 or Items.Items[id].Legendary) and Rules.purchaseCost(owned,id)<Items.Items[id].Cost and not owned[id] then
      if not hasUpgrades then heading(upgrades); hasUpgrades = true end
      show(id,"","Заменяет купленные компоненты в инвентаре.")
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
   list.CanvasSize = UDim2.fromOffset(0,y+(if x > 0 then step else 0))
   local rootId = history[1] or selected
   if not rootId or not tiles[rootId].button.Visible then
    table.clear(history)
    selected = nextBuy or first
   end
   for id,tile in tiles do tile.button.BackgroundColor3 = if selected == id then selectedColor else View.Card end
   empty.Visible = first == nil
   I18n.set(empty, if bag and count == 0 then "Инвентарь пуст" else "Предметы не найдены")
   detail.Visible = selected ~= nil
   comparison.Visible=not bag and selected~=nil and status.Text==""
   if not selected then return end
   local id = selected :: string
   if comparison.Visible then I18n.set(comparison, preview(hero,amount("Level"),owned,id)) end
   local item = Items.Items[id]
   showArt(portrait,id)
   back.Visible = #history > 0
   name.Size = UDim2.new(1,if back.Visible then -147 else -81,0,36)
   name.TextSize = if back.Visible then (if touch then 12 else 14) elseif touch then 14 else 16
   I18n.set(name, item.Name)
   I18n.set(description, item.Description)
   local base = if item.Recipe and #item.Recipe == 1 then Items.Items[item.Recipe[1]] else nil
   if base then I18n.set(description, base.Description.."\n"..item.Description) end
   local deadline = amount("RefundUntil_"..id)
   local cost = Rules.purchaseCost(owned,id)
   local room = Rules.hasRoom(owned,id)
   local fullHealth = item.Heal ~= nil and health >= (amount("MaxHealth"))
   quote = Rules.saleValue(id,deadline,now)
   local finished = owned[id] or (guide and upgraded[id] ~= nil)
   I18n.set(price, if cost < item.Cost and not finished and not bag
    then string.format("Осталось %d из %d зол.",cost,item.Cost)
    else tostring(item.Cost).." зол.")
   recipeTitle.Visible = not bag and item.Recipe ~= nil and (not touch or detail.Size.Y.Offset >= 320)
   I18n.set(recipeTitle, if finished then "Компоненты" elseif touch then "Компоненты  ·  Нажми на цену" elseif Input.MouseEnabled then "Состав    ·    Покупка по ПКМ или по цене" else "Состав    ·    Нажми на цену для покупки")
   if touch then
    local bottom = if recipeTitle.Visible then recipeTitle.Position.Y.Offset elseif not bag and item.Recipe then parts[1].card.Position.Y.Offset else pin.Position.Y.Offset
    place(info,12,61,detail.Size.X.Offset-20,bottom-65)
    if described ~= id then info.CanvasPosition = Vector2.zero; described = id end
   end
   for index,part in parts do
    local partId = if item.Recipe then item.Recipe[index] else nil
    part.card.Visible = not bag and partId ~= nil
    if partId and not bag then
     local count=if item.Recipe then #item.Recipe else 1
     local stride=(detail.Size.X.Offset-16)/count
     part.card.Position=UDim2.fromOffset(12+(index-1)*stride,part.card.Position.Y.Offset)
     part.card.Size=UDim2.fromOffset(stride-8,part.card.Size.Y.Offset)
     part.caption.Visible=stride>=116
     part.art.Position=if part.caption.Visible then UDim2.fromOffset(3,3) else UDim2.new(.5,-18,0,3)
     local component = Items.Items[partId]
     local paid = owned[partId]
     local amountDue = Rules.purchaseCost(owned,partId)
     local roomForPart = Rules.hasRoom(owned,partId)
     local available = not finished and not paid and roomForPart and balance >= amountDue and not pending
     showArt(part.art,partId)
     I18n.set(part.caption, component.Name)
     part.caption.TextColor3 = if paid then green else paper
     local buy = part.buy
     buy.Active = available == true
     buy.AutoButtonColor = buy.Active
     buy.BackgroundColor3 = if buy.Active then gold elseif paid then Color3.fromRGB(25,59,49) else Color3.fromRGB(41,48,56)
     buy.TextColor3 = if buy.Active then ink elseif paid then green else muted
     buy.TextScaled=stride<116
     I18n.set(buy, if paid then "✓ Куплено" elseif finished then "В составе"
      elseif not roomForPart then "Нет места" else (if buy.Active then "Купить · " else "")..amountDue.." зол.")
    end
   end
   if bag then
    local remaining = math.ceil(deadline-now)
    I18n.set(note, (if item.Stack then "За 1 шт. · " else "")..(if remaining > 0 then "Полный возврат ещё "..remaining.." с" else "Возврат 50% стоимости"))
    I18n.set(action, (if item.Stack then "Продать 1 шт. за " else "Продать за ")..quote.." зол.")
    action.Active = pending == nil and balance + quote <= Config.MaxGold
    if balance + quote > Config.MaxGold then I18n.set(action, "Кошелёк заполнен") end
   else
    I18n.set(note, if guide then reasons[id] or "" elseif group == "Маг. урон" and Items.MagicHints[id] then Items.MagicHints[id] elseif item.Lore then item.Lore else "")
    if item.Stack then I18n.set(note, string.format("КД %g с · В ячейке %d/%d",item.ActiveCooldown or (item.Throw :: any).Cooldown,amount("Count_"..id),Items.StackLimit)) end
    local stackFull = item.Stack ~= nil and amount("Count_"..id)>=Items.StackLimit
    action.Active = not stackFull and pending == nil and (item.Stack ~= nil or not owned[id]) and room and not fullHealth and balance >= cost
    I18n.set(action, if stackFull then "В ячейке уже "..Items.StackLimit.." шт." elseif owned[id] and not item.Stack then "В инвентаре" elseif not room then "Нет места в инвентаре"
     elseif fullHealth then "Здоровье полное" elseif balance < cost then "Не хватает "..(cost-balance).." зол."
     else (if cost < item.Cost then "Собрать за " else "Купить за ")..cost.." зол.")
   end
   if guide and upgraded[id] and not owned[id] then
    action.Active = false
    I18n.set(action, "Уже улучшено")
    I18n.set(note, "В инвентаре есть улучшение «"..Items.Items[upgraded[id]].Name.."».")
   end
   if not bag and not item.Permanent and not onBase then
    I18n.set(action, "Только на своей базе")
    action.Active = false
   end
   if touch then
    -- Size wrapped text explicitly inside the scaled, scrollable recipe pane.
    -- AutomaticSize can report a single line after switching input devices.
    local textWidth = info.Size.X.Offset-7
    for _,line in {description,note} do
     local bounds = Text:GetTextSize(line.Text,line.TextSize,line.Font,Vector2.new(textWidth-6,2048))
     line.Size = UDim2.fromOffset(textWidth,bounds.Y+4)
    end
   end
   pin.Visible = not bag and item.Permanent and not owned[id] and not upgraded[id]
   I18n.set(pin, if priority == id then "Снять ★" else "В приоритет")
   pin.BackgroundColor3 = if priority == id then gold else View.Ink
   pin.TextColor3 = if priority == id then View.Ink else gold
   local offset = if pin.Visible then pin.Size.X.Offset+22 else 12
   action.Position = UDim2.fromOffset(offset,detail.Size.Y.Offset-tradeHeight-7)
   action.Size = UDim2.new(1,-offset-12,0,tradeHeight)
   action.AutoButtonColor = action.Active
   action.BackgroundColor3 = if action.Active then gold else ink
   action.TextColor3 = if action.Active then ink else muted
  end
  local function navigate(page: string, filter: string?, id: string?)
   table.clear(history)
   section = page
   expanded = false
   group = filter
   selected = id
   search.Text = ""
   list.CanvasPosition = Vector2.zero
   I18n.set(status, "")
   refresh()
   if id and tiles[id] then
    local row = tiles[id].button.Position.Y.Offset
    list.CanvasPosition = Vector2.new(0,math.max(0,row+94-list.Size.Y.Offset)*scale.Scale)
   end
  end
  pin.Activated:Connect(function()
   if not pin.Visible or not selected then return end
   priority = if priority == selected then nil else selected
   I18n.set(status, "")
   refresh()
  end)
  back.Activated:Connect(function()
   if #history == 0 then return end
   selected = table.remove(history)
   I18n.set(status, "")
   refresh()
  end)
  for _,key in sections do
   tabs[key].Activated:Connect(function() navigate(key,nil,nil) end)
  end
  for _,key in Items.Groups do
   filters[key].Activated:Connect(function() navigate(catalogPage,if key == group then nil else key,nil) end)
  end
  local language = I18n.Changed:Connect(function()
   for _,tile in tiles do tile.search=fold(tile.keywords.." "..I18n.text(tile.keywords)) end
   refresh()
  end)
  local loaded = Settings.loaded:Connect(refresh)
  gui.Destroying:Connect(function() language:Disconnect();loaded:Disconnect() end)
  search:GetPropertyChangedSignal("Text"):Connect(function()
   table.clear(history)
   if section == guidePage and search.Text ~= "" then section = catalogPage end
   list.CanvasPosition = Vector2.zero
   refresh()
  end)
  local function notify(message: string, success: boolean)
   local request = serial
   I18n.set(status, message)
   status.TextColor3 = if success then green else gold
   refresh()
   task.delay(1.8,function()
    if request == serial and I18n.source(status) == message then I18n.set(status, ""); refresh() end
   end)
  end
  trade = function(id: string,selling: boolean)
   if pending or not playing() then return end
   if not selling and not Items.Items[id].Permanent and not inBase() then
    notify(messages.BaseOnly,false)
    return
   end
   serial += 1
   local request = serial
   pending = request
   if selling then remote:FireServer(request,id,"Sell",quote,Rounds.Current())
   else remote:FireServer(request,id,Rounds.Current()) end
   I18n.set(status, "")
   refresh()
   task.delay(4,function()
    if pending ~= request then return end
    pending = nil
    notify("Ответ задержался. Проверь инвентарь.",false)
   end)
  end
  action.Activated:Connect(function()
   if selected and action.Active then trade(selected,section == bagPage) end
  end)
  for index,part in parts do
   local function component(): string?
    if not selected or not part.card.Visible or section == bagPage then return nil end
    local recipe = Items.Items[selected].Recipe
    return if recipe then recipe[index] else nil
   end
   part.inspect.Activated:Connect(function()
    local id = component()
    local parentId = selected
    if not id or not parentId then return end
    table.insert(history,parentId)
    selected = id
    I18n.set(status, "")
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
    if section == bagPage or not tile.button.Visible or pending then return end
    if tile.button:GetAttribute("Upgraded") then return end
    if not Items.Items[id].Stack and state:GetAttribute("Own_"..id) then return end
    trade(id,false)
   end)
  end
  close.Activated:Connect(function() setOpen(false) end)
  local function browse(id: string?)
   if not playing() then return end
   setOpen(true)
   layout()
   if id then navigate(bagPage,nil,id)
   elseif priority then navigate(catalogPage,nil,priority)
   else navigate(guidePage,nil,nil) end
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
   if kind == "Result" and request == pending then
    pending = nil
    inventory()
    notify(messages[reason] or "Операция недоступна",success)
   end
  end)
  Rounds.Watch(function()
   pending = nil
   priority = nil
   section = guidePage
   group = nil
   selected = nil
   I18n.set(status, "")
   search.Text = ""
   setOpen(false)
  end)
  state:GetAttributeChangedSignal("Revision"):Connect(function()
   inventory()
   refresh()
  end)
  local alive = amount("CurrentHealth") > 0
  state:GetAttributeChangedSignal("CurrentHealth"):Connect(function()
   local nextAlive = amount("CurrentHealth") > 0
   if alive ~= nextAlive or (shade.Visible and selected and Items.Items[selected].Heal) then
    alive = nextAlive
    refresh()
   end
  end)
  match:GetAttributeChangedSignal("Phase"):Connect(refresh)
  for _,key in {"Eliminated","Spectating","HeroSelectionOpen","TeamId"} do
   player:GetAttributeChangedSignal(key):Connect(refresh)
  end
  for _,key in {"TouchSkillHeld","SelectingCloneTarget","SelectingItem","StatsOpen","DeveloperConsoleOpen"} do
   player:GetAttributeChangedSignal(key):Connect(function()
    if Input.PreferredInput == Enum.PreferredInput.Touch and not shade.Visible then refresh() end
   end)
  end
  player:GetAttributeChangedSignal("HeroId"):Connect(function()
   priority = nil
   navigate(guidePage,nil,nil)
  end)
  inventory()
  local function reflow()
   gui.ScreenInsets = if Input.PreferredInput == Enum.PreferredInput.Touch then Enum.ScreenInsets.DeviceSafeInsets else Enum.ScreenInsets.CoreUISafeInsets
   layout()
   refresh()
  end
  shade:GetPropertyChangedSignal("AbsoluteSize"):Connect(reflow)
  Input:GetPropertyChangedSignal("PreferredInput"):Connect(reflow)
  reflow()
  task.spawn(function()
   while gui.Parent do
    task.wait(.25)
    if shade.Visible and (section == bagPage or onBase ~= inBase()) then refresh() end
   end
  end)
 end)
end
return HUD
