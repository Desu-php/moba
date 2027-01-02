--!strict
local I18n = require(script.Parent.Parent.Localization)
local Settings = require(script.Parent.AccountSettings)
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Input = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Icons = require(script.Parent.HUDIcons)
local Portraits = require(script.Parent.DraftPortraits)
local Bots = require(RS.Shared.Game.TrainingRules).heroes
local SelectionRules = require(RS.Shared.Game.HeroSelectionRules)
local C = {}
local started = false
local heroes = {
 {id="OrangeNinja",name="НАРУТО УЗУМАКИ",role="КЛОНЫ • БЛИЖНИЙ БОЙ",color=Color3.fromRGB(244,167,72),
  description="Создавай теневых клонов, сближайся с противником и атакуй Расенганом. По мере прокачки открывай режим мудреца и силу Курамы.",skills={"ShadowClones","Rasengan","SageMode"},names={"Клоны","Расенган","Мудрец"}},
 {id="Sasuke",name="САСКЕ УЧИХА",role="МОЛНИЯ • ОГОНЬ • ДОДЗЮЦУ",color=Color3.fromRGB(163,143,255),
  description="Комбинируй Чидори с огненными техниками. Развивай Шаринган и Сусаноо, чтобы усиливать героя в течение матча.",skills={"Chidori","SasukeFireball","Sharingan"},names={"Чидори","Огонь","Шаринган"}},
 {id="Nagato",name="Нагато Узумаки",role="КОНТРОЛЬ • ПОДДЕРЖКА",color=Color3.fromRGB(213,158,236),
  description="Притягивает врага под удар и отбрасывает тех, кто подошёл слишком близко. Адская статуя лечит союзников, а Чибаку Тенсей стягивает врагов в одну точку.",skills={"ShinraTensei","KingOfHell","NagatoChibaku"},names={"Шинра Тенсей","Адская статуя","Чибаку Тенсей"}},
 {id="Obito",name="Обито Учиха",role="КАМУИ • КОНТРОЛЬ",color=Color3.fromRGB(193,174,218),
  description="Обито времён Четвёртой войны шиноби. Уходит в Камуи, удерживает врага Мокутоном и защищает союзников огненным барьером.",skills={"ObitoFire","ObitoDimension","RinneStatue"},names={"Катон","Камуи","Гедо Мазо"}},
 {id="Kakashi",name="Какаши Хатаке",role="Молния • Защита",color=Color3.fromRGB(148,190,165),
  description="Заряжает Райкири для удара рукой, волка или связки с клоном. Находит врага нинкэнами, заходит под землю и открывает левый Шаринган для гендзюцу и Камуи.",skills={"KakashiRaikiri","KakashiWaterWall","KakashiKamui"},names={"Райкири","Суйтон","Камуи"}},
 {id="Madara",name="Мадара Учиха",role="КАТОН • КОНТРОЛЬ",color=Color3.fromRGB(225,127,112),
  description="Сдерживает линию Катоном и веером Гунбай. С развитием глаз открывает Сусаноо и Риннеган. Древесные клоны и дракон сражаются самостоятельно.",skills={"DragonFlames","MadaraSusanoo","TengaiShinsei"},names={"Катон","Сусаноо","Тенгай Шинсей"}},
 {id="Guy",name="Майто Гай",role="ТАЙДЗЮЦУ • РЫВОК",color=Color3.fromRGB(106,219,146),
  description="Сближается прыжком и атакует сериями ударов. Врата открывают Лотос, Полуденного тигра и Ночного Гая. Мощные техники расходуют здоровье.",skills={"GuySenpu","GuyGate","GuyNight"},names={"Горики Сенпу","Восемь врат","Ночной Гай"}},
 {id="Neji",name="Неджи Хьюга",role="ТАЙДЗЮЦУ • КОНТРОЛЬ",color=Color3.fromRGB(174,214,246),
  description="Видит врагов сквозь стены и бьёт по точкам чакры. Кайтен отражает натиск, а серия из 64 ладоней лишает противника возможности применять техники.",skills={"NejiEye","NejiSpin","Neji64"},names={"Бьякуган","Кайтен","64 ладони"}},
 {id="Zabuza",name="Забуза Момочи",role="МЕЧНИК • КОНТРОЛЬ",color=Color3.fromRGB(89,211,224),
  description="Кубикирибочо задевает врагов рядом с целью. Исчезни в тумане, ударь из засады и удерживай противника в водяной тюрьме, пока клоны атакуют.",skills={"ZabuzaClones","ZabuzaMist","ZabuzaDragon"},names={"Клоны","Туман","Водяной дракон"}},
 {id="Itachi",name="Итачи Учиха",role="ГЕНДЗЮЦУ • ОБМАН",color=Color3.fromRGB(247,116,115),
  description="Обманывает врагов подменой и воронами. Лишает цели чакры и обращает урон против атакующего. Мангэкё открывает чёрное пламя, Цукуёми и Сусаноо.",skills={"ItachiCrow","ItachiTsuki","ItachiSusanoo"},names={"Карасу","Цукуёми","Сусаноо"}},
}
local heroNames: {[string]:string}={}
for _,hero in heroes do heroNames[hero.id]=hero.name end
function C.Start()
 if started then return end; started=true
 local player=Players.LocalPlayer
 local state=RS:WaitForChild("SurvivalState")
 if not state:GetAttribute("HeroSelectionRequired") then return end
 local lobby = state:WaitForChild("HostLobby")
 if not lobby:GetAttribute("Started") then
  repeat lobby:GetAttributeChangedSignal("Started"):Wait() until lobby:GetAttribute("Started")
 end
 local event=RS:WaitForChild("HeroSelection") :: RemoteEvent
 local selected,shown=1,0
 local epoch: number?=nil
 local mountedAt=0
 local highlighted=false
 local function inDraft():boolean
  return epoch~=nil and state:GetAttribute("RoundId")==epoch and state:GetAttribute("Phase")=="SelectingHeroes"
   and not player:GetAttribute("Spectating") and not player:GetAttribute("InVillage")
   and player:GetAttribute("HeroChosenRound")~=epoch
 end
 local function taken(heroId:string):boolean
  if not epoch or player:GetAttribute("Spectating") then return false end
  if player:GetAttribute("HeroChosenRound")==epoch and player:GetAttribute("HeroId")==heroId then return false end
  local key=SelectionRules.pickKey(lobby:GetAttribute("Mode") :: string,player:GetAttribute("TeamId") :: string?,heroId)
  return key~=nil and state:GetAttribute(key)==epoch
 end
 local requestAt: number?=nil
 local errorText,errorUntil="",0
 local gui=Instance.new("ScreenGui");gui.Name="HeroSelection";gui.ResetOnSpawn=false;gui.DisplayOrder=30
 gui.ScreenInsets=Enum.ScreenInsets.None;gui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling;gui.Parent=player:WaitForChild("PlayerGui")
 local function frame(parent:Instance,name:string,x:number,y:number,w:number,h:number,color:Color3):Frame
  local f=Instance.new("Frame");f.Name=name;f.BorderSizePixel=0;f.Position=UDim2.fromOffset(x,y);f.Size=UDim2.fromOffset(w,h);f.BackgroundColor3=color;f.Parent=parent;return f
 end
 local function label(parent:Instance,name:string,text:string,x:number,y:number,w:number,h:number,size:number,color:Color3?):TextLabel
  local l=Instance.new("TextLabel");l.Name=name;l.BackgroundTransparency=1;l.Position=UDim2.fromOffset(x,y);l.Size=UDim2.fromOffset(w,h)
  I18n.set(l, text);l.TextColor3=color or Color3.fromRGB(235,238,245);l.Font=Enum.Font.GothamMedium;l.TextSize=size;l.TextXAlignment=Enum.TextXAlignment.Left;l.TextWrapped=true;l.Parent=parent;return l
 end
 local backdrop=frame(gui,"Frame",0,0,0,0,Color3.fromRGB(9,13,22));backdrop.Size=UDim2.fromScale(1,1)
 local gradient=Instance.new("UIGradient");gradient.Rotation=25;gradient.Color=ColorSequence.new(Color3.fromRGB(80,104,137),Color3.fromRGB(23,24,38));gradient.Parent=backdrop
 local panel=frame(backdrop,"Draft",0,0,1374,690,Color3.fromRGB(18,24,36));panel.AnchorPoint=Vector2.new(.5,.5);panel.Position=UDim2.fromScale(.5,.5)
 local scale=Instance.new("UIScale");scale.Parent=panel
 -- Reflow the existing cards and labels on input changes. Both layouts use
 -- the same portraits, selection state, and Activated connections.
 local variants: {(boolean)->()} = {}
 local function compact(item: GuiObject, x:number, y:number, w:number, h:number, fontSize:number?)
  local pos, size = item.Position, item.Size
  local desktopFont = if item:IsA("TextLabel") then item.TextSize else 0
  local cap: UITextSizeConstraint? = nil
  -- Team rosters truncate whole lists. Keep localized information and
  -- actions within their own boxes as the input layout changes.
  if fontSize and item:IsA("TextLabel") and not item.TextScaled and item.Name~="Player" and item.Name~="Hero" then
   item.TextScaled=true
   cap=Instance.new("UITextSizeConstraint")
   cap.Parent=item
  end
  table.insert(variants, function(touch:boolean)
   item.Position = if touch then UDim2.fromOffset(x,y) else pos
   item.Size = if touch then UDim2.fromOffset(w,h) else size
   if fontSize and item:IsA("TextLabel") then
    item.TextSize = if touch then fontSize else desktopFont
    if cap then cap.MaxTextSize = item.TextSize end
   end
  end)
 end
 local muted=Color3.fromRGB(149,163,184)
 local mode=label(panel,"Mode","ВЫБОР ГЕРОЕВ",34,18,270,24,14,Color3.fromRGB(235,188,109))
 local heading=label(panel,"Heading","ВЫБЕРИ СВОЕГО ШИНОБИ",34,44,740,35,27)
 local phaseLabel=label(panel,"Phase","ПОДГОТОВКА К МАТЧУ",1088,33,244,24,12,muted);phaseLabel.TextXAlignment=Enum.TextXAlignment.Right
 local teams: {{name:TextLabel,pick:TextLabel,status:TextLabel,id:string}}={}
 for index,definition in {{id="Blue",name="АЛЬЯНС ШИНОБИ",color=Color3.fromRGB(99,170,255)},{id="Red",name="АКАЦУКИ",color=Color3.fromRGB(255,114,116)}} do
  local team=frame(panel,definition.id,34+(index-1)*658,98,640,99,Color3.fromRGB(27,35,49))
  local accent=frame(team,"Accent",0,0,3,99,definition.color)
  local title=label(team,"Team",definition.name,18,10,280,18,12,definition.color)
  local name=label(team,"Player","Ожидание игрока…",18,35,606,25,18)
  local pick=label(team,"Hero","Не выбран",18,69,370,18,13,muted)
  local status=label(team,"Ready","СВОБОДНО",407,69,215,18,12,muted);status.TextXAlignment=Enum.TextXAlignment.Right
  compact(team,8+(index-1)*338,6,334,45)
  compact(accent,0,0,3,45)
  compact(title,10,2,151,20,13)
  compact(status,162,2,163,20,13)
  compact(name,10,22,150,20,13)
  compact(pick,166,22,159,20,13)
  table.insert(teams,{name=name,pick=pick,status=status,id=definition.id})
 end
 local rosterLabel=label(panel,"RosterLabel","ДОСТУПНЫЕ ГЕРОИ",34,214,480,25,12,muted)
 local roster=Instance.new("ScrollingFrame")
 roster.Name="Roster";roster.BackgroundTransparency=1;roster.BorderSizePixel=0
 roster.Size=UDim2.fromOffset(820,310);roster.Position=UDim2.fromOffset(30,244)
 roster.ScrollingDirection=Enum.ScrollingDirection.Y;roster.ScrollBarThickness=4
 roster.ScrollBarImageColor3=muted
 roster.Parent=panel
 local padding=Instance.new("UIPadding");padding.PaddingLeft=UDim.new(0,4);padding.PaddingTop=UDim.new(0,4);padding.Parent=roster
 local grid=Instance.new("UIGridLayout")
 grid.FillDirection=Enum.FillDirection.Horizontal;grid.FillDirectionMaxCells=5
 grid.SortOrder=Enum.SortOrder.LayoutOrder;grid.Parent=roster
 local cards: {{button:TextButton,stroke:UIStroke,tag:TextLabel,shade:Frame}}={}
 for index,hero in heroes do
  local card=Instance.new("TextButton");card.Name=hero.id;card.Text="";card.AutoButtonColor=false;card.LayoutOrder=index
  card.BackgroundColor3=Color3.fromRGB(33,41,57);card.BorderSizePixel=0;card.Parent=roster
  local stroke=Instance.new("UIStroke");stroke.ApplyStrokeMode=Enum.ApplyStrokeMode.Border;stroke.Thickness=2;stroke.Parent=card
  local art = frame(card,"Portrait",2,2,152,118,hero.color)
  art.ClipsDescendants = true
  -- Keep the same square face on both layouts and crop the top/bottom evenly on desktop.
  local face = frame(art,"Face",0,-17,152,152,hero.color)
  Portraits.draw(face,hero.id)
  local caption=label(card,"Name",hero.name,3,120,150,26,15,hero.color)
  caption.TextXAlignment=Enum.TextXAlignment.Center
  caption.TextScaled=true
  local limit=Instance.new("UITextSizeConstraint",caption);limit.MaxTextSize=15
  local shade=frame(art,"Taken",0,0,0,0,Color3.fromRGB(9,13,22))
  shade.Size=UDim2.fromScale(1,1);shade.BackgroundTransparency=.28;shade.ZIndex=4
  local tag=label(card,"Selected","",132,4,20,20,15)
  compact(art,2,2,58,58)
  compact(face,0,0,58,58)
  compact(caption,2,61,58,27,13)
  compact(tag,44,3,15,15,12)
  local shortName = if hero.id=="Guy" then "Гай" else string.split(hero.name," ")[1]
  table.insert(variants,function(touch:boolean)
   limit.MaxTextSize=if touch then 13 else 15
   I18n.set(caption, if touch then shortName else hero.name)
  end)
  tag.TextXAlignment=Enum.TextXAlignment.Center;tag.BackgroundColor3=Color3.fromRGB(18,24,36)
  tag.TextColor3=hero.color;tag.ZIndex=5
  card.Activated:Connect(function()
   if not inDraft() or requestAt then return end
   if taken(hero.id) then
    errorText="Героя уже выбрал союзник";errorUntil=os.clock()+4
    return
   end
   -- Only an intentional activation counts. Drawing the initial portrait must not opt an AFK player in.
   selected=index;errorUntil=0;highlighted=true
   event:FireServer(hero.id,epoch,"Highlight")
  end)
  table.insert(cards,{button=card,stroke=stroke,tag=tag,shade=shade})
 end
 local details=frame(panel,"Details",862,248,470,300,Color3.fromRGB(24,31,45))
 local name=label(details,"Name","",24,14,430,32,25)
 local role=label(details,"Role","",24,49,422,23,13,muted)
 local description=label(details,"Description","",24,85,426,98,16,muted);description.TextYAlignment=Enum.TextYAlignment.Top
 local skills=frame(details,"Skills",24,193,426,90,Color3.new());skills.BackgroundTransparency=1
 local notice=label(panel,"Notice","",34,568,790,48,16,muted)
 local confirm=Instance.new("TextButton");confirm.Name="Confirm";confirm.Position=UDim2.fromOffset(862,570);confirm.Size=UDim2.fromOffset(470,54);confirm.BorderSizePixel=0
 confirm.Font=Enum.Font.GothamBold;confirm.TextSize=16;confirm.TextColor3=Color3.fromRGB(18,24,36);confirm.Parent=panel
 confirm.TextScaled=true
 local confirmCap=Instance.new("UITextSizeConstraint",confirm);confirmCap.MaxTextSize=16
 local hint=label(panel,"Hint","",34,628,992,20,12,muted)
 local exit=require(script.Parent.TrainingGuide).exitButton(panel,state)
 exit.Position,exit.Size=UDim2.fromOffset(1160,634),UDim2.fromOffset(172,40)
 compact(exit,237,270,108,42)
 compact(roster,8,55,344,194)
 compact(details,358,59,322,188)
 compact(name,10,2,302,24,19)
 compact(role,10,26,302,19,13)
 compact(description,10,47,302,85,14)
 compact(skills,10,134,302,52)
 compact(notice,12,252,332,34,14)
 compact(hint,12,286,332,31,12)
 compact(confirm,358,255,322,58)
 local touch = false
 local function layout()
  touch = Input.PreferredInput == Enum.PreferredInput.Touch
  gui.ScreenInsets = if touch then Enum.ScreenInsets.CoreUISafeInsets else Enum.ScreenInsets.None
  panel.Size = if touch then UDim2.fromOffset(688,320) else UDim2.fromOffset(1374,690)
  for _,apply in variants do apply(touch) end
  mode.Visible, heading.Visible, phaseLabel.Visible, rosterLabel.Visible = not touch, not touch, not touch, not touch
  grid.CellSize = if touch then UDim2.fromOffset(62,90) else UDim2.fromOffset(156,146)
  grid.CellPadding = if touch then UDim2.fromOffset(6,6) else UDim2.fromOffset(8,8)
  local rows = math.ceil(#heroes/grid.FillDirectionMaxCells)
  roster.CanvasSize = UDim2.fromOffset(0,rows*grid.CellSize.Y.Offset+(rows-1)*grid.CellPadding.Y.Offset+8)
  shown=0
 end
 layout()
 Input:GetPropertyChangedSignal("PreferredInput"):Connect(layout)
 confirm.Activated:Connect(function()
  if requestAt or not inDraft() or taken(heroes[selected].id) then return end
  requestAt=os.clock();errorUntil=0;event:FireServer(heroes[selected].id,epoch,"Confirm")
 end)
 event.OnClientEvent:Connect(function(ok:boolean,message:string,roundId:number)
  if roundId~=epoch or state:GetAttribute("RoundId")~=epoch then return end
  requestAt=nil;if not ok then errorText=message;errorUntil=os.clock()+4 end
 end)
 local function update()
  local phase=state:GetAttribute("Phase")
  local visible=lobby:GetAttribute("Started")==true and not player:GetAttribute("InVillage") and (phase=="WaitingForPlayers" or phase=="SelectingHeroes" or phase=="Preparing")
  backdrop.Visible=visible
  if player:GetAttribute("HeroSelectionOpen")~=visible then player:SetAttribute("HeroSelectionOpen",visible) end
  local roundId=state:GetAttribute("RoundId") :: number?
  if epoch~=roundId or not visible then
   epoch=roundId
   selected,shown,requestAt,errorUntil=1,0,nil,0
   mountedAt,highlighted=0,false
   if not visible then return end
  end
  if touch then
   scale.Scale=math.max(.1,math.min(1.75,gui.AbsoluteSize.X/688,gui.AbsoluteSize.Y/320))
  else
   local camera=workspace.CurrentCamera
   if camera then scale.Scale=math.max(.1,math.min(1,(camera.ViewportSize.X-32)/1374,(camera.ViewportSize.Y-32)/690)) end
  end
  local chosen=roundId~=nil and player:GetAttribute("HeroChosenRound")==roundId
  local spectator=player:GetAttribute("Spectating")==true
  exit.Visible=workspace:GetAttribute("TrainingSize")~=nil and not spectator
  if touch then
   local width=if exit.Visible then 220 else 332
   notice.Size,hint.Size=UDim2.fromOffset(width,34),UDim2.fromOffset(width,31)
  end
  if inDraft() and player:GetAttribute("DraftReadyRound")~=epoch and os.clock()>=mountedAt then
   mountedAt=os.clock()+1
   event:FireServer(nil,roundId,"Ready")
  end
  if not highlighted and player:GetAttribute("DraftReadyRound")==epoch then
   for index,hero in heroes do
    if player:GetAttribute("DraftHighlight")==hero.id then selected,highlighted=index,true;break end
   end
  end
  if chosen then
   for index,hero in heroes do
    if hero.id==player:GetAttribute("HeroId") then
     selected=index
     if Settings.hero()~=hero.id then Settings.remember(hero.id) end
     break
    end
   end
  elseif not highlighted and not requestAt then
   -- Preview only. Never emit Highlight, Confirm or change the AFK timeout.
   for index,hero in heroes do if hero.id==Settings.hero() then selected=index;break end end
   if taken(heroes[selected].id) then
    for index,hero in heroes do if not taken(hero.id) then selected=index;break end end
   end
  end
  if requestAt and os.clock()-requestAt>8 then requestAt=nil;errorText="Ответ задерживается. Попробуй ещё раз.";errorUntil=os.clock()+4 end
  local hero=heroes[selected]
  local blocked=taken(hero.id)
  for index,card in cards do
   local occupied=taken(heroes[index].id)
   local focused=index==selected and not occupied
   card.shade.Visible=occupied
   card.stroke.Color=if focused then hero.color else Color3.fromRGB(45,55,73)
   card.tag.Text=if occupied then "×" elseif chosen then "✓" else "◆"
   card.tag.TextColor3=if occupied then Color3.fromRGB(255,191,150) else heroes[index].color
   card.tag.Visible=occupied or focused;card.tag.BackgroundTransparency=0
   card.stroke.Thickness=if focused then 3 else 1
   card.button.Selectable=not occupied and not chosen and not spectator and requestAt==nil
  end
  if shown~=selected then
   shown=selected;I18n.set(role, hero.role);I18n.set(name, hero.name);name.TextColor3=hero.color;I18n.set(description, hero.description);skills:ClearAllChildren()
   for index,id in hero.skills do
    local x = (index-1)*(if touch then 101 else 143)
    local size = if touch then 32 else 54
    Icons.draw(frame(skills,id,if touch then x+34 else x,0,size,size,hero.color),hero.id,id)
    local caption=label(skills,"Name"..index,hero.names[index],x,if touch then 33 else 61,if touch then 100 else 130,19,12)
    if touch then caption.TextXAlignment=Enum.TextXAlignment.Center end
    caption.TextScaled=true
    local limit=Instance.new("UITextSizeConstraint");limit.MaxTextSize=12;limit.Parent=caption
   end
  end
  local arena=lobby:GetAttribute("Mode")=="Arena"
  local size=workspace:GetAttribute("TrainingSize")
  local bots=if typeof(size)=="number" then math.min(#Bots,size-1) else 0
  I18n.set(mode, if bots>0 then (if arena then "ТРЕНИРОВКА  ·  АРЕНА" else "ТРЕНИРОВКА  ·  ДОЛИНА") else "ВЫБОР ГЕРОЕВ")
  local count=0
  for _,slot in teams do
   local title=assert(slot.name.Parent):FindFirstChild("Team") :: TextLabel
   I18n.set(title, if arena then (if slot.id=="Blue" then "КАЖДЫЙ ЗА СЕБЯ" else "10 МИН  ·  УР. 30") elseif slot.id=="Blue" then "АЛЬЯНС ШИНОБИ" else "АКАЦУКИ")
   local members,readyNames={},{}
   for _,candidate in Players:GetPlayers() do
    if candidate:GetAttribute("TeamId")==slot.id and candidate:GetAttribute("Spectating")~=true then
     table.insert(members,candidate.DisplayName)
     if candidate:GetAttribute("HeroChosenRound")==roundId then
      table.insert(readyNames,heroNames[tostring(candidate:GetAttribute("HeroId"))] or "—")
     end
    end
   end
   count+=#members
   if #members>0 then I18n.set(slot.name, "{player}", table.concat(members,", ")) else I18n.set(slot.name, "Нет игроков") end
   slot.name.TextWrapped=false;slot.name.TextTruncate=Enum.TextTruncate.AtEnd
   I18n.set(slot.pick, table.concat(readyNames,", "));slot.pick.TextWrapped=false;slot.pick.TextTruncate=Enum.TextTruncate.AtEnd
   I18n.set(slot.status, if #members>0 then string.format("ВЫБРАЛИ ГЕРОЯ  %d / %d",#readyNames,#members) else "")
   slot.status.TextColor3=if #readyNames==#members then Color3.fromRGB(127,216,166) else muted
   if bots>0 and #members==0 and player:GetAttribute("TeamId")~=slot.id then
    local names={}
    for index=1,bots do table.insert(names,Bots[index].name) end
    I18n.set(slot.name, if bots==1 then "Противник · бот" else "Противники · "..bots.." бота")
    I18n.set(slot.pick, table.concat(names,", "))
    I18n.set(slot.status, "ТРЕНИРОВКА")
   end
  end
  I18n.set(phaseLabel, if bots>0 then "ТЫ И БОТЫ  ·  "..(count+bots) else string.format("ИГРОКОВ В МАТЧЕ  %d",count))
  local canChoose=inDraft() and requestAt==nil and not blocked
  confirm.Active=canChoose;confirm.Selectable=canChoose;confirm.AutoButtonColor=canChoose
  confirm.BackgroundColor3=if canChoose then hero.color else Color3.fromRGB(60,72,90)
  confirm.TextColor3=if canChoose then Color3.fromRGB(18,24,36) else Color3.fromRGB(208,218,232)
  I18n.set(heading, "ВЫБЕРИ СВОЕГО ШИНОБИ")
  I18n.set(hint, if arena then "Выбор фиксируется до конца матча • Одинаковые герои разрешены" else "В команде герои не повторяются")
  hint.TextColor3=muted
  notice.TextColor3=muted
  if phase=="Preparing" then
   local ends=state:GetAttribute("PreparationEnds")
   local seconds=math.max(0,math.ceil((if typeof(ends)=="number" then ends else 0)-workspace:GetServerTimeNow()))
   I18n.set(heading, "ГЕРОИ ГОТОВЫ К БОЮ");I18n.set(confirm, "НАЧАЛО ЧЕРЕЗ "..seconds);I18n.set(notice, if arena then "Больше убийств за 10 минут. Техники дешевле на 70%." else "Уничтожь вражеский трон, чтобы победить.")
  elseif spectator then
   I18n.set(confirm, "НАБЛЮДЕНИЕ");I18n.set(notice, "Ты наблюдаешь за матчем.")
  elseif chosen then
   I18n.set(confirm, "✓ ГЕРОЙ ПОДТВЕРЖДЁН");I18n.set(notice, if count==1 then "Загружаем героя…" else "Ждём выбора и загрузки героев…")
  else
   I18n.set(confirm, if requestAt then "ПОДТВЕРЖДАЕМ…" else "ПОДТВЕРДИТЬ ВЫБОР");I18n.set(notice, "Выбери героя и подтверди готовность.")
  end
  if phase=="SelectingHeroes" then
   local now=workspace:GetServerTimeNow()
   local ends=state:GetAttribute("DraftEnds")
   local loading=state:GetAttribute("LoadingEnds")
   if typeof(ends)=="number" and ends>0 then
    local seconds=math.max(0,math.ceil(ends-now))
    local urgent=not chosen and seconds<=5
    notice.TextColor3=if urgent then Color3.fromRGB(255,153,111) else Color3.fromRGB(246,206,136)
    if seconds==0 then
     confirm.Active,confirm.Selectable=false,false
     I18n.set(notice, "Проверяем состав…")
    elseif not spectator then
     local prompt=if chosen then "Ждём остальных" elseif blocked then "В команде герои не повторяются"
      elseif highlighted then "Автовыбор — "..hero.name else "Нажми на портрет или подтверди выбор"
     I18n.set(notice, seconds.." с  ·  "..prompt)
     if not chosen then
      I18n.set(hint, if highlighted then "Когда время выйдет, герой будет выбран автоматически." else "Без выбора ты вернёшься в деревню.")
      hint.TextColor3=if urgent then notice.TextColor3 else muted
     end
    end
   elseif not spectator then
    I18n.set(notice, "Игроки загружаются…"..(if typeof(loading)=="number" and loading>now then "  "..math.ceil(loading-now).." с" else ""))
   end
  end
  local returnAt=state:GetAttribute("OpponentEnds")
  if typeof(returnAt)=="number" and returnAt>workspace:GetServerTimeNow() then
   I18n.set(hint, "Ждём возвращения игрока  ·  "..math.ceil(returnAt-workspace:GetServerTimeNow()).." с")
   hint.TextColor3=Color3.fromRGB(246,206,136)
   if chosen then I18n.set(notice, "Состав неполный") end
  end
  if os.clock()<errorUntil then I18n.set(hint, errorText);hint.TextColor3=Color3.fromRGB(255,153,111) end
  if blocked and inDraft() and not requestAt then
   I18n.set(confirm, "Героя уже выбрал союзник")
   I18n.set(hint, if highlighted then "Выбери другого героя. Когда время выйдет, получишь свободного." else "Без выбора ты вернёшься в деревню.")
   hint.TextColor3=Color3.fromRGB(255,153,111)
  end
 end
 update()
 local nextUpdate=0
 RunService.Heartbeat:Connect(function() if os.clock()<nextUpdate then return end;nextUpdate=os.clock()+.1;update() end)
end
return C
