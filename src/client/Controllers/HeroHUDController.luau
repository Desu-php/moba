--!strict
local Players = game:GetService("Players")
local Storage = game:GetService("ReplicatedStorage")
local Input = game:GetService("UserInputService")
local Shared = Storage:WaitForChild("Shared")
local Items = require(Shared.Config.ItemConfig)
local Config = require(Shared.Config.ProgressionConfig)
local Rules = require(Shared.Game.ProgressionRules).configure(Config, Items.Items)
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
  local function label(parent: Instance, name: string, caption: string, size: number): TextLabel
   local l = View.label(parent, name, UDim2.new(), UDim2.new(), size)
   l.Text = caption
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
  local sections = {"Для героя","Каталог","Инвентарь"}
  for _, key in sections do tabs[key] = button(panel,key,key) end
  local list = Instance.new("ScrollingFrame")
  list.Name = "Items"
  list.BackgroundTransparency = 1
  list.BorderSizePixel = 0
  list.CanvasSize = UDim2.new()
  list.ScrollBarThickness = 4
  list.ScrollBarImageColor3 = muted
  list.Parent = panel
  local grid = Instance.new("UIGridLayout")
  grid.SortOrder = Enum.SortOrder.LayoutOrder
  grid.CellPadding = UDim2.fromOffset(5,5)
  grid.Parent = list
  grid:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
   list.CanvasSize = UDim2.fromOffset(0,grid.AbsoluteContentSize.Y / scale.Scale)
  end)
  local empty = label(panel,"Empty","",14)
  empty.TextColor3 = muted
  empty.TextWrapped = true
  local detail = View.frame(panel,"Detail",UDim2.new(),UDim2.new())
  detail.BackgroundColor3 = View.Card
  local name = label(detail,"ItemName","",17)
  name.TextWrapped = true
  local description = label(detail,"Bonuses","",13)
  description.TextWrapped = true
  description.TextScaled = true
  local limit = Instance.new("UITextSizeConstraint")
  limit.MinTextSize = 10
  limit.MaxTextSize = 13
  limit.Parent = description
  local note = label(detail,"Build","",12)
  note.TextColor3 = muted
  note.TextWrapped = true
  local parts: {TextButton} = {}
  for index = 1,2 do
   local part = button(detail,"Part"..index,"")
   part.BackgroundColor3 = ink
   part.TextWrapped = true
   part.TextSize = 12
   table.insert(parts,part)
  end
  local action = button(detail,"Trade","")
  action.TextSize = 15
  local status = label(panel,"Status","",12)
  status.TextWrapped = true

  local section = sections[1]
  local selected: string? = nil
  local pending: number? = nil
  local serial = 0
  local quote = 0
  local tiles: {[string]: {button: TextButton, cost: TextLabel, art: Frame, search: string}} = {}
  local refresh: () -> ()
  local function setOpen(open: boolean)
   shade.Visible = open
   player:SetAttribute("ShopOpen",open)
   if not open then search:ReleaseFocus() end
  end
  for index, id in Items.Order do
   local item = Items.Items[id]
   local tile = button(list,id,"")
   tile.LayoutOrder = index
   tile.ClipsDescendants = true
   local art = View.frame(tile,"Art",UDim2.fromOffset(38,38),UDim2.fromScale(.5,0))
   art.Position = UDim2.new(.5,0,0,5)
   art.AnchorPoint = Vector2.new(.5,0)
   local caption = label(tile,"Name",item.Name,12)
   caption.Size = UDim2.new(1,-4,0,28)
   caption.Position = UDim2.fromOffset(2,44)
   caption.TextXAlignment = Enum.TextXAlignment.Center
   caption.TextWrapped = true
   local cost = label(tile,"Price","",12)
   cost.Size = UDim2.new(1,0,0,16)
   cost.Position = UDim2.fromOffset(0,73)
   cost.TextXAlignment = Enum.TextXAlignment.Center
   tiles[id] = {button=tile,cost=cost,art=art,search=fold(item.Name.." "..item.Description)}
   tile.Activated:Connect(function()
    selected = id
    status.Text = ""
    refresh()
   end)
  end

  local function layout()
   local viewport = shade.AbsoluteSize
   if viewport.X < 1 or viewport.Y < 1 then return end
   local narrow = viewport.X < viewport.Y and viewport.X < 700
   local w,h = if narrow then 370 else 760, if narrow then 584 else 460
   scale.Scale = math.min(1,(viewport.X-12)/w,(viewport.Y-12)/h)
   panel.Size = UDim2.fromOffset(w,h)
   place(title,14,8,w-190,34)
   place(balanceLabel,w-177,8,121,34)
   place(close,w-46,8,34,34)
   place(search,12,49,w-24,32)
   for i,key in sections do
    local tabWidth = (w-24)/3
    place(tabs[key],12+(i-1)*tabWidth,88,tabWidth-2,34)
   end
   local listWidth = if narrow then w-24 else 427
   local detailWidth = if narrow then w-24 else w-listWidth-34
   local listHeight = if narrow then 207 else h-171
   place(list,12,131,listWidth,listHeight)
   place(empty,20,139,listWidth-22,48)
   local columns = if narrow then 3 else 4
   grid.CellSize = UDim2.fromOffset(math.floor((listWidth-6-(columns-1)*5)/columns),93)
   local detailHeight = if narrow then 192 else listHeight
   place(detail,if narrow then 12 else listWidth+22,if narrow then 346 else 131,detailWidth,detailHeight)
   place(name,12,5,detailWidth-24,35)
   place(description,12,36,detailWidth-24,54)
   place(note,12,90,detailWidth-24,26)
   for i,b in parts do place(b,12+(i-1)*(detailWidth-20)/2,116,(detailWidth-28)/2,30) end
   place(action,12,detailHeight-41,detailWidth-24,34)
   place(status,14,h-39,w-28,36)
  end
  shade:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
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
   local picks = Items.Picks[tostring(player:GetAttribute("HeroId"))] or {}
   local reasons: {[string]: string} = {}
   local priority: {[string]: number} = {}
   for index,pick in picks do
    reasons[pick.Id] = pick.Reason
    priority[pick.Id] = index
   end
   for catalogIndex,id in Items.Order do
    local item = Items.Items[id]
    local recipe = item.Recipe
    if recipe and #recipe == 1 and owned[recipe[1]] and not owned[id] then
     priority[id] = #picks + catalogIndex
     reasons[id] = "Улучшение предмета «"..Items.Items[recipe[1]].Name.."» в занятом слоте."
    end
   end
   local bag = section == sections[3]
   for _,key in sections do
    local tab = tabs[key]
    tab.BackgroundColor3 = if key == section then gold else View.Card
    tab.TextColor3 = if key == section then ink else muted
   end
   tabs[sections[3]].Text = string.format("Инвентарь %d/%d",count,Items.Slots)
   local query = fold(search.Text)
   local now = workspace:GetServerTimeNow()
   local first: string? = nil
   for catalogIndex,id in Items.Order do
    local tile = tiles[id]
    tile.button.LayoutOrder = if section == sections[1] then priority[id] or catalogIndex else catalogIndex
    local inSection = if bag then owned[id] else section == sections[2] or reasons[id] ~= nil
    tile.button.Visible = inSection == true and tile.search:find(query,1,true) ~= nil
    if tile.button.Visible then
     if not tile.art:FindFirstChild("Icon") then Icons.draw(tile.art,id) end
     if not first or tile.button.LayoutOrder < tiles[first].button.LayoutOrder then first = id end
     tile.cost.Text = if Items.Items[id].Throw then string.format("%d зол. · ×%d", if bag then Rules.saleValue(id,amount("RefundUntil_"..id),now) else Items.Items[id].Cost,amount("Count_"..id)) elseif bag then tostring(Rules.saleValue(id,amount("RefundUntil_"..id),now)).." зол."
      elseif owned[id] then "В инвентаре" else tostring(Rules.purchaseCost(owned,id)).." зол."
     tile.cost.TextColor3 = if owned[id] and not bag then green else gold
    end
   end
   if not selected or not tiles[selected].button.Visible then selected = first end
   for id,tile in tiles do tile.button.BackgroundColor3 = if selected == id then selectedColor else View.Card end
   empty.Visible = first == nil
   empty.Text = if bag and count == 0 then "Инвентарь пуст" else "Предметы не найдены"
   detail.Visible = selected ~= nil
   if not selected then return end
   local id = selected :: string
   local item = Items.Items[id]
   name.Text = item.Name
   description.Text = item.Description
   local base = if item.Recipe and #item.Recipe == 1 then Items.Items[item.Recipe[1]] else nil
   if base then description.Text = base.Description.."\n"..item.Description end
   local deadline = amount("RefundUntil_"..id)
   local cost = Rules.purchaseCost(owned,id)
   local room = Rules.hasRoom(owned,id)
   local fullHealth = item.Heal ~= nil and health >= (amount("MaxHealth"))
   quote = Rules.saleValue(id,deadline,now)
   for index,b in parts do
    local partId = if item.Recipe then item.Recipe[index] else nil
    b.Visible = not bag and partId ~= nil
    if partId then
     local part = Items.Items[partId]
     b.Text = (if owned[partId] then "✓ " else "")..part.Name
     b.TextColor3 = if owned[partId] then green else paper
    end
   end
   if bag then
    local remaining = math.ceil(deadline-now)
    note.Text = (if item.Throw then "За 1 шт. · " else "")..(if remaining > 0 then "Полный возврат ещё "..remaining.." с" else "Возврат 50% стоимости")
    action.Text = (if item.Throw then "Продать 1 шт. за " else "Продать за ")..quote.." зол."
    action.Active = pending == nil and balance + quote <= Config.MaxGold
    if balance + quote > Config.MaxGold then action.Text = "Кошелёк заполнен" end
   else
    note.Text = if section == sections[1] then reasons[id] or "" elseif item.Lore then item.Lore elseif item.Recipe then "Компоненты рецепта" else ""
    if item.Throw then note.Text = string.format("КД %g с · В ячейке %d/%d",item.Throw.Cooldown,amount("Count_"..id),Items.StackLimit) end
    local stackFull = item.Throw ~= nil and amount("Count_"..id)>=Items.StackLimit
    action.Active = not stackFull and pending == nil and (item.Throw ~= nil or not owned[id]) and room and not fullHealth and balance >= cost
    action.Text = if stackFull then "В ячейке уже "..Items.StackLimit.." шт." elseif owned[id] and not item.Throw then "В инвентаре" elseif not room then "Нет места в инвентаре"
     elseif fullHealth then "Здоровье полное" elseif balance < cost then "Не хватает "..(cost-balance).." зол."
     else (if cost < item.Cost then "Собрать за " else "Купить за ")..cost.." зол."
   end
   local map = workspace:FindFirstChild("Map")
   local shops = if map then map:FindFirstChild("Shops") else nil
   local shop = if shops then shops:FindFirstChild(tostring(player:GetAttribute("TeamId"))) else nil
   local root = if player.Character then player.Character:FindFirstChild("HumanoidRootPart") else nil
   if not shop or not shop:IsA("BasePart") or not root or not root:IsA("BasePart")
    or (root.Position-shop.Position).Magnitude > Config.ShopDistance then
    action.Text = "Подойди к своей лавке"
    action.Active = false
   end
   action.AutoButtonColor = action.Active
   action.BackgroundColor3 = if action.Active then gold else ink
   action.TextColor3 = if action.Active then ink else muted
  end
  for index,b in parts do
   b.Activated:Connect(function()
    if not selected then return end
    local recipe = Items.Items[selected].Recipe
    if not recipe then return end
    section = sections[2]
    selected = recipe[index]
    search.Text = ""
    status.Text = ""
    refresh()
   end)
  end
  for _,key in sections do
   tabs[key].Activated:Connect(function()
    section = key
    selected = nil
    search.Text = ""
    list.CanvasPosition = Vector2.zero
    status.Text = ""
    refresh()
   end)
  end
  search:GetPropertyChangedSignal("Text"):Connect(function()
   if section == sections[1] and search.Text ~= "" then section = sections[2] end
   list.CanvasPosition = Vector2.zero
   refresh()
  end)
  action.Activated:Connect(function()
   if not selected or pending or not action.Active then return end
   serial += 1
   local request = serial
   pending = request
   if section == sections[3] then remote:FireServer(request,selected,"Sell",quote,Rounds.Current())
   else remote:FireServer(request,selected,Rounds.Current()) end
   status.Text = ""
   refresh()
   task.delay(4,function()
    if pending ~= request then return end
    pending = nil
    status.Text = "Ответ задержался. Проверь инвентарь."
    refresh()
   end)
  end)
  close.Activated:Connect(function() setOpen(false) end)
  local function browse(id: string?)
   if match:GetAttribute("Phase") ~= "InProgress" or player:GetAttribute("Spectating") then return end
   if id then
    section = sections[3]
    search.Text = ""
    selected = id
   end
   status.Text = ""
   setOpen(true)
   layout()
   refresh()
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
    refresh()
   end
  end)
  Rounds.Watch(function()
   pending = nil
   setOpen(false)
   search.Text = ""
   section = sections[1]
   selected = nil
   status.Text = ""
  end)
  state:GetAttributeChangedSignal("Revision"):Connect(refresh)
  match:GetAttributeChangedSignal("Phase"):Connect(refresh)
  player:GetAttributeChangedSignal("Eliminated"):Connect(refresh)
  player:GetAttributeChangedSignal("HeroId"):Connect(refresh)
  task.spawn(function()
   while gui.Parent do
    task.wait(.25)
    if shade.Visible then refresh() end
   end
  end)
 end)
end
return HUD
