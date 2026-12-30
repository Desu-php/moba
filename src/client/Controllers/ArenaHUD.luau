--!strict
local I18n = require(script.Parent.Parent.Localization)
local Players=game:GetService("Players")
local me=Players.LocalPlayer
local A=require(game.ReplicatedStorage.Shared.Game.ArenaRules)
local View=require(script.Parent.MobaHUDView)
local Loot=require(script.Parent.ArenaLootView)
local Scene=require(script.Parent.ArenaScene)
local Http=game:GetService("HttpService")
local Heroes=require(game.ReplicatedStorage.Shared.Config.HeroConfig).Heroes
local UI={}
-- Reuse the decoded leaderboard for every visible copy of a player.
local streaks:{[number]:number}={}
function UI.streak(id:number):number
 return streaks[id] or 0
end
local gold=View.Gold
local muted=Color3.fromRGB(163,186,205)
local red=Color3.fromRGB(255,125,95)
local function text(parent:Instance,id:string,x:number,y:number,w:number,h:number,size:number,color:Color3)
 local t=View.label(parent,id,UDim2.fromOffset(w,h),UDim2.fromOffset(x,y),size)
 t.TextColor3=color
 t.Font=Enum.Font.GothamBold
 View.fit(t,size)
 return t
end
local function button(parent:Instance,id:string,x:number,y:number,w:number,h:number,value:string)
 local b=Instance.new("TextButton")
 b.Name=id;b.Position=UDim2.fromOffset(x,y);b.Size=UDim2.fromOffset(w,h)
 b.BackgroundColor3=View.Card;b.TextColor3=View.Text;b.Font=Enum.Font.GothamBold;b.TextSize=16
 I18n.set(b, value);b.BorderSizePixel=0;b.Parent=parent
 View.round(b,7)
 return b
end
local function announce(parent:Instance)
 local voice:any
 return function(line:string?)
  -- Fixed game calls only. Never send player names to speech synthesis.
  pcall(function()
   if not line then
    if voice then voice:Stop() end
    return
   end
   if not voice then
    voice=Instance.new("AudioTextToSpeech")
    voice.VoiceId="1";voice.Volume=.6;voice.Parent=parent
    local out=Instance.new("AudioDeviceOutput",parent)
    local wire=Instance.new("Wire",voice)
    wire.SourceInstance=voice;wire.TargetInstance=out
   end
   voice:Stop();voice.Text=line;voice:Play()
  end)
 end
end
function UI.mount(state:Instance)
 local gui=Instance.new("ScreenGui")
 gui.Name="ArenaHUD";gui.DisplayOrder=18;gui.ResetOnSpawn=false;gui.Enabled=false
 gui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
 gui.ScreenInsets=Enum.ScreenInsets.DeviceSafeInsets
 gui.Parent=me:WaitForChild("PlayerGui")
 local speak=announce(gui)
 local strip=View.frame(gui,"Scores",UDim2.fromOffset(326,38),UDim2.new(.5,0,0,5))
 strip.AnchorPoint=Vector2.new(.5,0)
 strip.BackgroundColor3=View.Ink
 View.round(strip,9);View.rim(strip,View.Brass,1)
 local stripScale=Instance.new("UIScale",strip)
 local leader=text(strip,"Leader",9,2,112,34,15,gold)
 leader.AutoLocalize=false;leader.TextWrapped=false;leader.TextScaled=false;leader.TextSize=13;leader.TextTruncate=Enum.TextTruncate.AtEnd
 local clock=text(strip,"Timer",126,2,74,34,21,View.Text)
 local place=text(strip,"Me",205,2,114,34,15,muted)
 local open=button(strip,"Standings",0,0,326,38,"")
 open.BackgroundTransparency=1
 local hint=text(strip,"Event",-13,42,352,22,15,View.Text)
 hint.TextStrokeTransparency=.3
 local banner=text(strip,"Banner",-17,67,360,29,21,gold)
 banner.TextStrokeTransparency=.18
 local panel=View.frame(gui,"Results",UDim2.fromOffset(580,438),UDim2.fromScale(.5,.5))
 panel.AnchorPoint=Vector2.new(.5,.5);panel.BackgroundColor3=View.Ink
 panel.Active=true;panel.Visible=false
 View.round(panel,14);View.rim(panel,gold,1.5)
 local scale=Instance.new("UIScale",panel)
 local hpBar=View.frame(strip,"Health",UDim2.fromOffset(152,3),UDim2.fromOffset(9,33))
 hpBar.BackgroundColor3=Color3.fromRGB(102,226,134)
 local manaBar=View.frame(strip,"Chakra",UDim2.fromOffset(152,3),UDim2.fromOffset(165,33))
 manaBar.BackgroundColor3=Color3.fromRGB(90,180,255)
 local title=text(panel,"Title",24,10,532,36,26,gold)
 local tableView=View.frame(panel,"Table",UDim2.fromOffset(540,312),UDim2.fromOffset(20,52))
 tableView.BackgroundTransparency=1
 local toggle=button(panel,"Close",192,378,196,44,"Закрыть")
 local updateLoot=Loot.mount(gui,state,panel)
 local gearIcons:{[number]:Frame}={}
 local mine:string?=nil
 local rows={}
 for i=0,10 do
  local row=View.frame(tableView,"Row"..i,UDim2.fromOffset(540,27),UDim2.fromOffset(0,28*i))
  row.BackgroundColor3=View.Card
  row.BackgroundTransparency=if i%2==0 then .25 else .7
  local cells={}
  for n,v in {"#","Игрок","Герой","У","С","П","Урон"} do
   local label=text(row,"Cell"..n,({3,35,172,310,357,405,452})[n],0,({26,134,100,42,42,42,82})[n],27,15,if i==0 then gold else View.Text)
   if i==0 then I18n.set(label, v) else label.AutoLocalize=false end
   cells[n]=label
  end
  local icon=View.frame(row,"Gear",UDim2.fromOffset(21,21),UDim2.fromOffset(279,3))
  icon.Visible=false;gearIcons[i]=icon
  if i==0 then I18n.set(text(row,"Item",274,0,32,27,12,gold), "Вещь") end
  rows[i]=cells
 end
 toggle.Activated:Connect(function() panel.Visible=false end)
 open.Activated:Connect(function() panel.Visible=not panel.Visible end)
 local last,notice="",0
 local scene:any=nil
 local lastVoice=0
 I18n.set(title, "АРЕНА ШИНОБИ")
 return function(active:boolean,now:number)
  gui.Enabled=active
  if not active then
   updateLoot(false,now,0,nil);mine=nil
   if last~="" then table.clear(streaks);speak(nil) end
   if scene then scene.clear();scene=nil end
   if last~="" then
    for _,icon in gearIcons do Loot.icon(icon,nil) end
    place.Text=""
    I18n.set(leader, "")
    I18n.set(banner, "")
    I18n.set(hint, "")
   end
   panel.Visible=false;last="";notice=0;lastVoice=0
   return
  end
  local size=gui.AbsoluteSize
  scale.Scale=math.max(.2,math.min(1,(size.X-18)/580,(size.Y-14)/438))
  stripScale.Scale=math.clamp((size.X-242)/326,.61,1)
  local left=math.max(0,((state:GetAttribute("ArenaEnds") :: number?) or now)-now)
  local map=workspace:FindFirstChild("Map")
  local radius=map and map:GetAttribute("ArenaRadius")
  if not scene and typeof(radius)=="number" then scene=Scene.build(radius) end
  if scene then scene.update(state,now,left) end
  local raw=state:GetAttribute("Standings")
  if typeof(raw)~="string" then return end
  local changed=last~=raw
  if changed then
   last=raw;local list=Http:JSONDecode(raw)
   table.clear(streaks)
   mine=nil
   for _,row in list do streaks[row.id]=row.streak;if row.id==me.UserId then mine=row.item end end
   for i=1,10 do
    local row=list[i]
    local stripRow=rows[i][1].Parent :: Frame
    stripRow.Visible=row~=nil
    if not row then continue end
    Loot.icon(gearIcons[i],row.item)
    for n,v in {i,row.name,if row.hero=="OrangeNinja" then "Naruto" else row.hero,row.k,row.d,row.a,math.floor(row.damage)} do
     if n==3 and Heroes[row.hero] then I18n.set(rows[i][n], Heroes[row.hero].Name:split(" · ")[1])
     elseif n==2 and row.bot then I18n.set(rows[i][n], row.name)
     elseif n==2 or n==3 then I18n.set(rows[i][n], "{player}", tostring(v))
     else rows[i][n].Text=tostring(v) end
     rows[i][n].TextColor3=if me.UserId==row.id then gold else View.Text
    end
    if row.id==me.UserId then place.Text="#"..i.." / "..#list.."   ·   "..row.k.." ⚔" end
   end
   local top=list[1]
   if top then I18n.set(leader, top.k.."  ·  "..(if top.bot then top.name else "{player}"),top.name) end
  end
  local warning=updateLoot(true,now,left,mine)
  local secs=math.ceil(left)
  clock.Text=string.format("%02d:%02d",math.floor(secs/60),secs%60)
  clock.TextColor3=if secs<=60 then red else View.Text
  local due=(state:GetAttribute("ScrollAt") :: number?) or now
  local kind=state:GetAttribute("ScrollType") :: number?
  local respawn=me:GetAttribute("RespawnAt") :: number?
  local m=me.Character
  local hp=m and m:FindFirstChildOfClass("Humanoid")
  hpBar.Size=UDim2.fromOffset(if hp and hp.MaxHealth>0 then 152*hp.Health/hp.MaxHealth else 0,3)
  manaBar.Size=UDim2.fromOffset(if m then 152*((m:GetAttribute("Mana") :: number?) or 0)/math.max(1,(m:GetAttribute("MaxMana") :: number?) or 1) else 0,3)
  local buff=m and m:GetAttribute("ArenaBuff") :: number?
  local t=(state:GetAttribute("NoticeAt") :: number?) or 0
  I18n.set(hint, if respawn then "Возрождение через "..math.max(0,math.ceil(respawn-now))
   elseif m and A.outside(m,left,0,0) then "Камуи вне круга! Вернись на арену."
   elseif m and now-((m:GetAttribute("ArenaRefreshAt") :: number?) or -math.huge)<2 then "Перезарядка техник сброшена"
   elseif buff and m then A.Scrolls[buff].."  ·  "..math.max(0,math.ceil(((m:GetAttribute("ArenaBuffUntil") :: number?) or 0)-now)).." с"
   elseif kind and state:GetAttribute("ScrollPosition") then "Свиток  ·  "..A.Scrolls[kind]..(if due>now then " через "..math.ceil(due-now).." с" else " доступен")
   elseif left>A.Duration-7 then "Ур. 30   ·   Побеждает лучший по убийствам"
   elseif left>A.Duration-13 then "КД −50%  ·  Чакра −70%  ·  Глаза бесплатно"
   elseif left<=60 then "Держись внутри круга" else "Свиток через "..math.max(0,math.ceil(due-now)).." с")
  local waiting=state:GetAttribute("OpponentEnds")
  if typeof(waiting)=="number" and waiting>now then
   I18n.set(hint, "Ждём возвращения игрока  ·  "..math.ceil(waiting-now).." с")
   I18n.set(banner, "")
   return
  end
  local noticeName = (state:GetAttribute("ArenaAnnouncer") :: string?) or ""
  local noticeText = state:GetAttribute("ArenaNotice") :: string?
  I18n.set(banner, if warning then "Легендарный артефакт в центре через "..warning.." с" elseif secs<=10 then tostring(secs) elseif secs<=60 and secs>=57 then "ФИНАЛЬНАЯ БИТВА"
   elseif now-t<3 and noticeText then (if state:GetAttribute("ArenaBot") then noticeName else "{player}").."  ·  "..noticeText else "",noticeName)
  if t>notice then
   notice=t
   if now-lastVoice>3 then
    lastVoice=now
    local call=state:GetAttribute("ArenaCall")
    if typeof(call)=="string" then speak(call) end
   end
  end
 end
end
return UI
