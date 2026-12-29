--!strict
local I18n = require(script.Parent.Parent.Localization)
local Text = game:GetService("TextService")
local Catalog = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config.ItemConfig)
local View = require(script.Parent.MobaHUDView)
local Tabs = {}

-- Only the tabs scroll horizontally. The info button stays reachable even
-- when the last build is off screen. Keep the controls across gold updates.
function Tabs.new(panel: Frame, choose: (string) -> (), toggleInfo: () -> ())
 local strip = Instance.new("ScrollingFrame")
 strip.Name = "BuildTabs"
 strip.BorderSizePixel = 0
 strip.BackgroundTransparency = 1
 strip.ScrollingDirection = Enum.ScrollingDirection.X
 strip.ScrollBarThickness = 2
 strip.ScrollBarImageColor3 = View.Brass
 strip.Visible = false
 strip.Parent = panel
 local function button(parent: Instance, id: string, text: string)
  local b = Instance.new("TextButton")
  b.Name = id
  I18n.set(b, text)
  b.TextSize = 13
  b.Font = Enum.Font.GothamMedium
  b.BorderSizePixel = 0
  View.round(b,7)
  b.Parent = parent
  return b
 end
 local info = button(panel,"BuildInfo","i")
 info.TextSize = 19
 info.Font = Enum.Font.GothamBold
 info.Visible = false
 local entries: {{button: TextButton, width: number, caption: string}} = {}
 local previous: {Catalog.Build}? = nil
 local selected: Catalog.Build? = nil
 local lastWidth = 0
 info.Activated:Connect(function() toggleInfo() end)
 local function hide()
  strip.Visible = false
  info.Visible = false
  selected = nil
 end
 local function show(builds: {Catalog.Build}, active: Catalog.Build, mobile: boolean, expanded: boolean,
                     y: number, width: number, scale: number): number
  local height = if mobile then 40 else 32
  local available = width - (if mobile then height + 6 else 0)
  strip.Visible = true
  strip.Position = UDim2.fromOffset(12,y)
  strip.Size = UDim2.fromOffset(available,height+4)
  info.Visible = mobile
  info.Size = UDim2.fromOffset(height,height)
  info.Position = UDim2.fromOffset(12+available+6,y)
  info.BackgroundColor3 = if expanded then View.Gold else View.Card
  info.TextColor3 = if expanded then View.Ink else View.Gold
  if previous ~= builds then
   for _,entry in entries do entry.button:Destroy() end
   table.clear(entries)
   previous = builds
   for i,build in builds do
    local b = button(strip,build.Id,build.Name)
    b.Activated:Connect(function() choose(build.Id) end)
    entries[i] = {button=b,width=0,caption=""}
   end
  end
  local needed = -5
  for _,entry in entries do
   local b = entry.button
   if entry.caption ~= b.Text then
    entry.caption = b.Text
    entry.width = math.max(72,math.ceil(Text:GetTextSize(b.Text,b.TextSize,b.Font,Vector2.new(4096,height)).X)+20)
    selected = nil
   end
   needed += entry.width+5
  end
  local spare = math.max(0,available-needed)
  local x, left, right = 0, 0, 0
  for i,entry in entries do
   local b = entry.button
   local w = entry.width + math.floor(spare*i/#entries) - math.floor(spare*(i-1)/#entries)
   local current = builds[i] == active
   b.Size = UDim2.fromOffset(w,height)
   b.Position = UDim2.fromOffset(x,0)
   b.BackgroundColor3 = if current then View.Gold else View.Card
   b.TextColor3 = if current then View.Ink else View.Text
   if current then left,right = x,x+w end
   x += w+5
  end
  strip.CanvasSize = UDim2.fromOffset(x-5,0)
  if selected ~= active or lastWidth ~= available then
   local pos = math.clamp(strip.CanvasPosition.X,math.max(0,right-available)*scale,left*scale)
   strip.CanvasPosition = Vector2.new(pos,0)
   selected,lastWidth = active,available
  end
  return height+6
 end
 return {show=show,hide=hide}
end
return Tabs
