--!strict
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Icons = require(script.Parent.HUDIcons)
local Portraits = require(script.Parent.DraftPortraits)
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
  player:SetAttribute("HeroSelectionOpen",true)
  repeat lobby:GetAttributeChangedSignal("Started"):Wait() until lobby:GetAttribute("Started")
 end
 local event=RS:WaitForChild("HeroSelection") :: RemoteEvent
 local selected,shown=1,0
 local requestAt: number?=nil
 local errorText,errorUntil="",0
 local gui=Instance.new("ScreenGui");gui.Name="HeroSelection";gui.ResetOnSpawn=false;gui.DisplayOrder=30
 gui.ScreenInsets=Enum.ScreenInsets.None;gui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling;gui.Parent=player:WaitForChild("PlayerGui")
 local function frame(parent:Instance,name:string,x:number,y:number,w:number,h:number,color:Color3):Frame
  local f=Instance.new("Frame");f.Name=name;f.BorderSizePixel=0;f.Position=UDim2.fromOffset(x,y);f.Size=UDim2.fromOffset(w,h);f.BackgroundColor3=color;f.Parent=parent;return f
 end
 local function label(parent:Instance,name:string,text:string,x:number,y:number,w:number,h:number,size:number,color:Color3?):TextLabel
  local l=Instance.new("TextLabel");l.Name=name;l.BackgroundTransparency=1;l.Position=UDim2.fromOffset(x,y);l.Size=UDim2.fromOffset(w,h)
  l.Text=text;l.TextColor3=color or Color3.fromRGB(235,238,245);l.Font=Enum.Font.GothamMedium;l.TextSize=size;l.TextXAlignment=Enum.TextXAlignment.Left;l.TextWrapped=true;l.Parent=parent;return l
 end
 local backdrop=frame(gui,"Frame",0,0,0,0,Color3.fromRGB(9,13,22));backdrop.Size=UDim2.fromScale(1,1)
 local gradient=Instance.new("UIGradient");gradient.Rotation=25;gradient.Color=ColorSequence.new(Color3.fromRGB(80,104,137),Color3.fromRGB(23,24,38));gradient.Parent=backdrop
 local panel=frame(backdrop,"Draft",0,0,1374,640,Color3.fromRGB(18,24,36));panel.AnchorPoint=Vector2.new(.5,.5);panel.Position=UDim2.fromScale(.5,.5)
 local scale=Instance.new("UIScale");scale.Parent=panel
 local muted=Color3.fromRGB(149,163,184)
 label(panel,"Mode","ВЫБОР ГЕРОЕВ",34,18,270,24,14,Color3.fromRGB(235,188,109))
 local heading=label(panel,"Heading","ВЫБЕРИ СВОЕГО ШИНОБИ",34,44,740,35,27)
 local phaseLabel=label(panel,"Phase","ПОДГОТОВКА К МАТЧУ",785,33,240,24,12,muted);phaseLabel.TextXAlignment=Enum.TextXAlignment.Right
 local teams: {{name:TextLabel,pick:TextLabel,status:TextLabel,id:string}}={}
 for index,definition in {{id="Blue",name="АЛЬЯНС ШИНОБИ",color=Color3.fromRGB(99,170,255)},{id="Red",name="АКАЦУКИ",color=Color3.fromRGB(255,114,116)}} do
  local team=frame(panel,definition.id,34+(index-1)*510,98,482,99,Color3.fromRGB(27,35,49));frame(team,"Accent",0,0,3,99,definition.color)
  label(team,"Team",definition.name,18,10,280,18,12,definition.color)
  local name=label(team,"Player","Ожидание игрока…",18,35,440,25,18)
  local pick=label(team,"Hero","Не выбран",18,69,210,18,13,muted)
  local status=label(team,"Ready","СВОБОДНО",249,69,215,18,12,muted);status.TextXAlignment=Enum.TextXAlignment.Right
  table.insert(teams,{name=name,pick=pick,status=status,id=definition.id})
 end
 label(panel,"RosterLabel","ДОСТУПНЫЕ ГЕРОИ",34,214,480,25,12,muted)
 local cards: {{button:TextButton,stroke:UIStroke,tag:TextLabel}}={}
 for index,hero in heroes do
  local card=Instance.new("TextButton");card.Name=hero.id;card.Text="";card.AutoButtonColor=false;card.Position=UDim2.fromOffset(34+(index-1)*102,252);card.Size=UDim2.fromOffset(96,256)
  card.BackgroundColor3=Color3.fromRGB(33,41,57);card.BorderSizePixel=0;card.Parent=panel
  local stroke=Instance.new("UIStroke");stroke.ApplyStrokeMode=Enum.ApplyStrokeMode.Border;stroke.Thickness=2;stroke.Parent=card
  local art = frame(card,"Portrait",3,12,90,105,hero.color)
  art.ClipsDescendants = true
  Portraits.draw(art,hero.id)
  label(card,"Name",hero.name,4,142,88,48,15,hero.color);label(card,"Role",hero.role,4,192,88,34,10,muted)
  local tag=label(card,"Selected","",4,229,88,20,10)
  card.Activated:Connect(function()
   if player:GetAttribute("HeroChosenRound")==state:GetAttribute("RoundId") or requestAt then return end
   selected=index;errorUntil=0
  end)
  table.insert(cards,{button=card,stroke=stroke,tag=tag})
 end
 local details=frame(panel,"Details",854,252,478,256,Color3.fromRGB(24,31,45))
 local name=label(details,"Name","",24,14,430,32,25)
 local description=label(details,"Description","",24,57,430,82,16,muted);description.TextYAlignment=Enum.TextYAlignment.Top
 local skills=frame(details,"Skills",24,153,430,87,Color3.new());skills.BackgroundTransparency=1
 local notice=label(panel,"Notice","",34,528,555,48,16,muted)
 local confirm=Instance.new("TextButton");confirm.Name="Confirm";confirm.Position=UDim2.fromOffset(620,530);confirm.Size=UDim2.fromOffset(406,54);confirm.BorderSizePixel=0
 confirm.Font=Enum.Font.GothamBold;confirm.TextSize=16;confirm.TextColor3=Color3.fromRGB(18,24,36);confirm.Parent=panel
 label(panel,"Hint","Выбор фиксируется до конца матча • Одинаковые герои разрешены",34,600,992,20,12,muted)
 confirm.Activated:Connect(function()
  local phase=state:GetAttribute("Phase")
  if requestAt or player:GetAttribute("Spectating")==true or player:GetAttribute("HeroChosenRound")==state:GetAttribute("RoundId") or phase~="SelectingHeroes" then return end
  requestAt=os.clock();errorUntil=0;event:FireServer(heroes[selected].id)
 end)
 event.OnClientEvent:Connect(function(ok:boolean,message:string)
  requestAt=nil;if not ok then errorText=message;errorUntil=os.clock()+4 end
 end)
 local function update()
  local phase=state:GetAttribute("Phase")
  local visible=state:GetAttribute("HeroSelectionRequired")~=false and (phase=="WaitingForPlayers" or phase=="SelectingHeroes" or phase=="Preparing")
  backdrop.Visible=visible
  if player:GetAttribute("HeroSelectionOpen")~=visible then player:SetAttribute("HeroSelectionOpen",visible) end
  if not visible then return end
  local camera=workspace.CurrentCamera
  if camera then scale.Scale=math.max(.1,math.min(1,(camera.ViewportSize.X-32)/1374,(camera.ViewportSize.Y-32)/640)) end
  local roundId=state:GetAttribute("RoundId")
  local chosen=roundId~=nil and player:GetAttribute("HeroChosenRound")==roundId
  local spectator=player:GetAttribute("Spectating")==true
  if chosen then for index,hero in heroes do if hero.id==player:GetAttribute("HeroId") then selected=index end end end
  if requestAt and os.clock()-requestAt>8 then requestAt=nil;errorText="Ответ задерживается. Попробуй ещё раз.";errorUntil=os.clock()+4 end
  local hero=heroes[selected]
  for index,card in cards do
   card.stroke.Color=if index==selected then hero.color else Color3.fromRGB(45,55,73)
   card.tag.Text=if index==selected then (if chosen then "✓ ПОДТВЕРЖДЁН" else "ВЫБРАН ДЛЯ ПРОСМОТРА") else ""
   card.button.Selectable=not chosen and not spectator and requestAt==nil
  end
  if shown~=selected then
   shown=selected;name.Text=hero.name;name.TextColor3=hero.color;description.Text=hero.description;skills:ClearAllChildren()
   for index,id in hero.skills do
    Icons.draw(frame(skills,id,(index-1)*143,0,54,54,hero.color),id)
    label(skills,"Name"..index,hero.names[index],(index-1)*143,61,130,19,12)
   end
  end
  local count=0
  for _,slot in teams do
   local members,readyNames={},{}
   for _,candidate in Players:GetPlayers() do
    if candidate:GetAttribute("TeamId")==slot.id and candidate:GetAttribute("Spectating")~=true then
     table.insert(members,candidate.DisplayName)
     if candidate:GetAttribute("HeroChosenRound")==roundId then
      table.insert(readyNames,heroNames[tostring(candidate:GetAttribute("HeroId"))] or candidate.DisplayName)
     end
    end
   end
   count+=#members
   slot.name.Text=if #members>0 then table.concat(members,", ") else "Нет игроков"
   slot.name.TextWrapped=false;slot.name.TextTruncate=Enum.TextTruncate.AtEnd
   slot.pick.Text=table.concat(readyNames,", ");slot.pick.TextWrapped=false;slot.pick.TextTruncate=Enum.TextTruncate.AtEnd
   slot.status.Text=if #members>0 then string.format("ВЫБРАЛИ ГЕРОЯ  %d / %d",#readyNames,#members) else ""
   slot.status.TextColor3=if #readyNames==#members then Color3.fromRGB(127,216,166) else muted
  end
  phaseLabel.Text=string.format("ИГРОКОВ В МАТЧЕ  %d",count)
  local canChoose=not chosen and not spectator and requestAt==nil and phase=="SelectingHeroes"
  confirm.Active=canChoose;confirm.Selectable=canChoose;confirm.AutoButtonColor=canChoose
  confirm.BackgroundColor3=if canChoose then hero.color else Color3.fromRGB(60,72,90)
  confirm.TextColor3=if canChoose then Color3.fromRGB(18,24,36) else Color3.fromRGB(208,218,232)
  heading.Text="ВЫБЕРИ СВОЕГО ШИНОБИ"
  if phase=="Preparing" then
   local ends=state:GetAttribute("PreparationEnds")
   local seconds=math.max(0,math.ceil((if typeof(ends)=="number" then ends else 0)-workspace:GetServerTimeNow()))
   heading.Text="ГЕРОИ ГОТОВЫ К БОЮ";confirm.Text="НАЧАЛО ЧЕРЕЗ "..seconds;notice.Text="Уничтожь вражеский трон, чтобы победить."
  elseif spectator then
   confirm.Text="НАБЛЮДЕНИЕ";notice.Text="Ты наблюдаешь за матчем."
  elseif chosen then
   confirm.Text="✓ ГЕРОЙ ПОДТВЕРЖДЁН";notice.Text=if count==1 then "Загружаем героя…" else "Ждём выбора и загрузки героев…"
  else
   confirm.Text=if requestAt then "ПОДТВЕРЖДАЕМ…" else "ПОДТВЕРДИТЬ ВЫБОР";notice.Text="Выбери героя и подтверди готовность."
  end
  if os.clock()<errorUntil then notice.Text=errorText end
 end
 update()
 local nextUpdate=0
 RunService.Heartbeat:Connect(function() if os.clock()<nextUpdate then return end;nextUpdate=os.clock()+.1;update() end)
end
return C
