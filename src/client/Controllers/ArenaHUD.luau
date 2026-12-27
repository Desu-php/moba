--!strict
local Players=game:GetService("Players")
local me=Players.LocalPlayer
local A=require(game.ReplicatedStorage.Shared.Game.ArenaRules)
local View=require(script.Parent.MobaHUDView)
local Scene=require(script.Parent.ArenaScene)
local Visibility=require(script.Parent.KamuiVisibility)
local Portraits=require(script.Parent.DraftPortraits)
local Http=game:GetService("HttpService")
local Tween=game:GetService("TweenService")
local UI={}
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
 b.Text=value;b.BorderSizePixel=0;b.Parent=parent
 View.round(b,7)
 return b
end
local function announce(parent:Instance)
 local voice:any
 return function(line:string)
  -- Fixed game calls only. Never send player names to speech synthesis.
  pcall(function()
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
local function podium(parent:Frame,row:any,rank:number)
 local w=154
 local x=({192,26,358})[rank]
 local y=({0,22,34})[rank]
 local color=({gold,muted,Color3.fromRGB(202,141,99)})[rank]
 local col=View.frame(parent,"Rank"..rank,UDim2.fromOffset(w,181-y),UDim2.fromOffset(x,y))
 col.BackgroundColor3=View.Card
 View.round(col,9);View.rim(col,color,1)
 local portrait=View.frame(col,"Portrait",UDim2.fromOffset(94,94),UDim2.fromOffset(30,4))
 portrait.BackgroundTransparency=1;portrait.ClipsDescendants=true
 local p=Players:GetPlayerByUserId(row.id)
 local m=p and p.Character
 if m and m:FindFirstChild("UpperTorso") and m:FindFirstChild("Head") and m:FindFirstChild("HumanoidRootPart") then
  local viewport=Instance.new("ViewportFrame",portrait)
  viewport.Size=UDim2.fromScale(1,1);viewport.BackgroundTransparency=1
  viewport.Ambient=Color3.fromRGB(215,214,213)
  local camera=Instance.new("Camera",viewport)
  camera.CFrame=CFrame.lookAt(Vector3.new(0,1,-7),Vector3.new(0,.75,0))
  camera.FieldOfView=40
  viewport.CurrentCamera=camera
  local pivot=(m:FindFirstChild("HumanoidRootPart") :: BasePart).CFrame
  local pose=CFrame.Angles(0,({.1,-.4,.4})[rank],0)
  local arm=if rank==3 then "Left" else "Right"
  local shoulder=m:FindFirstChild(arm.."UpperArm") :: BasePart?
  local joint=if shoulder then pivot:PointToObjectSpace(shoulder.Position)+Vector3.yAxis*.42 else Vector3.zero
  for _,src in m:GetDescendants() do
   if src:IsA("BasePart") and src.Archivable and src.Transparency<1 and (src.Position-pivot.Position).Magnitude<6 then
    local copy=src:Clone()
    for _,child in copy:GetChildren() do
     if not child:IsA("DataModelMesh") and not child:IsA("Decal") and not child:IsA("SurfaceAppearance") then child:Destroy() end
    end
    copy.Anchored=true;copy.LocalTransparencyModifier=0
    local localCF=pivot:ToObjectSpace(src.CFrame)
    if src.Name:sub(1,#arm)==arm and (src.Name:find("Arm") or src.Name:find("Hand")) then
     localCF=CFrame.new(joint)*CFrame.Angles(({2.65,1.25,.7})[rank],0,if rank==3 then -.65 else .45)*CFrame.new(-joint)*localCF
    end
    copy.CFrame=pose*localCF;copy.Parent=viewport
   end
  end
 else
  Portraits.draw(portrait,row.hero)
 end
 text(col,"Name",5,101,w-10,22,16,color).Text=rank.."  "..row.name
 text(col,"Score",5,123,w-10,20,14,View.Text).Text=row.k.."  /  "..row.d.."  /  "..row.a
 col.Position=UDim2.fromOffset(x,y+38)
 Tween:Create(col,TweenInfo.new(.45,Enum.EasingStyle.Back,Enum.EasingDirection.Out,0,false,.1*(3-rank)),{Position=UDim2.fromOffset(x,y)}):Play()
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
 leader.TextWrapped=false;leader.TextScaled=false;leader.TextSize=13;leader.TextTruncate=Enum.TextTruncate.AtEnd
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
 local winners=View.frame(panel,"Podium",tableView.Size,tableView.Position)
 winners.BackgroundTransparency=1
 local toggle=button(panel,"Toggle",192,378,196,44,"Закрыть")
 local replay=button(panel,"Replay",16,378,166,44,"Ещё раз")
 replay.BackgroundColor3=gold;replay.TextColor3=View.Ink
 local exit=button(panel,"Lobby",398,378,166,44,"В лобби")
 local rows={}
 for i=0,10 do
  local row=View.frame(tableView,"Row"..i,UDim2.fromOffset(540,27),UDim2.fromOffset(0,28*i))
  row.BackgroundColor3=View.Card
  row.BackgroundTransparency=if i%2==0 then .25 else .7
  local cells={}
  for n,v in {"#","Игрок","Герой","У","С","П","Урон"} do
   local label=text(row,"Cell"..n,({3,35,186,310,357,405,452})[n],0,({26,146,119,42,42,42,82})[n],27,15,if i==0 then gold else View.Text)
   label.Text=v
   cells[n]=label
  end
  rows[i]=cells
 end
 local function view(show:boolean)
  winners.Visible=show;tableView.Visible=not show
  toggle.Text=if not replay.Visible then "Закрыть" elseif show then "Вся таблица" else "Пьедестал"
 end
 local choice:boolean?=nil
 local function vote(value:boolean)
  choice=value
  local remote=state:FindFirstChild("ArenaReturn")
  if remote and remote:IsA("RemoteEvent") then remote:FireServer(value,state:GetAttribute("RoundId")) end
 end
 replay.Activated:Connect(function() vote(true) end)
 exit.Activated:Connect(function() vote(false) end)
 toggle.Activated:Connect(function() if replay.Visible then view(not winners.Visible) else panel.Visible=false end end)
 open.Activated:Connect(function() panel.Visible=not panel.Visible;view(false) end)
 local last,notice,ended="",0,false
 local list:any={}
 local scene:any=nil
 local markers:{[Model]:BillboardGui}={}
 local function mark(row:any,now:number)
  local p=Players:GetPlayerByUserId(row.id)
  local m=p and p.Character
  local h=m and m:FindFirstChildOfClass("Humanoid")
  if not m or not h then return end
  local hunted=state:GetAttribute("Hunted")==row.id
  local protected=(m:GetAttribute("ArenaShield") or 0)>now
  local textValue=if protected then "◇  ЩИТ" elseif hunted then "◆  ЛИДЕР" elseif row.streak>=2 then "×"..row.streak else ""
  local show=textValue~="" and h.Health>0 and Visibility.presentation(m)<1
  local tag=markers[m]
  if not show then if tag then tag.Enabled=false end;return end
  if not tag then
   tag=Instance.new("BillboardGui")
   tag.Name="ArenaBadge";tag.Size=UDim2.fromOffset(114,22);tag.StudsOffsetWorldSpace=Vector3.new(0,6.7,0)
   tag.Adornee=m:FindFirstChild("Head");tag.AlwaysOnTop=true;tag.MaxDistance=160
   tag.Parent=gui
   local label=text(tag,"Badge",0,0,114,22,14,gold)
   label.TextStrokeTransparency=.18
   markers[m]=tag
  end
  tag.Enabled=true
  local label=tag:FindFirstChild("Badge") :: TextLabel
  label.Text=textValue;label.TextColor3=if protected then Color3.fromRGB(113,231,255) elseif hunted then red else gold
 end
 local function podiumView()
  winners:ClearAllChildren()
  for i=1,math.min(3,#list) do podium(winners,list[i],i) end
  for i,pair in {{"Бог шиноби","k"},{"Разрушитель","damage"},{"Неудержимый","best"},{"Охотник","hunts"},{"Несокрушимый","absorbed"}} do
   local best=nil
   for _,row in list do if row[pair[2]] > 0 and (not best or row[pair[2]] > best[pair[2]]) then best=row end end
   text(winners,"Award",20,186+24*(i-1),500,23,15,if best then View.Text else muted).Text=pair[1].."     ·     "..(if best then best.name.."   "..math.floor(best[pair[2]]) else "—")
  end
 end
 local lastVoice=0
 return function(active:boolean,finished:boolean,now:number)
  for m,tag in markers do
   if not active or finished or not m.Parent then tag:Destroy();markers[m]=nil end
  end
  gui.Enabled=active
  if not active then
   if scene then scene.clear();scene=nil end
   if ended then winners:ClearAllChildren() end
   ended=false;panel.Visible=false;last="";notice=0;choice=nil
   return
  end
  local size=gui.AbsoluteSize
  scale.Scale=math.max(.2,math.min(1,(size.X-18)/580,(size.Y-14)/438))
  stripScale.Scale=math.clamp((size.X-242)/326,.61,1)
  local left=math.max(0,(state:GetAttribute("ArenaEnds") or now)-now)
  local map=workspace:FindFirstChild("Map")
  local radius=map and map:GetAttribute("ArenaRadius")
  if not scene and typeof(radius)=="number" then scene=Scene.build(radius) end
  if scene and not finished then scene.update(state,now,left) end
  local raw=state:GetAttribute("Standings")
  if typeof(raw)~="string" then return end
  local changed=last~=raw
  if changed then
   last=raw;list=Http:JSONDecode(raw)
   for i=1,10 do
    local row=list[i]
    rows[i][1].Parent.Visible=row~=nil
    if not row then continue end
    for n,v in {i,row.name,if row.hero=="OrangeNinja" then "Naruto" else row.hero,row.k,row.d,row.a,math.floor(row.damage)} do
     rows[i][n].Text=tostring(v)
     rows[i][n].TextColor3=if me.UserId==row.id then gold else View.Text
    end
    if row.id==me.UserId then place.Text="#"..i.." / "..#list.."   ·   "..row.k.." ⚔" end
   end
   if list[1] then leader.Text=list[1].k.."  ·  "..list[1].name end
  end
  strip.Visible=not finished
  replay.Visible=finished;exit.Visible=finished
  if finished then
   local winner=state:GetAttribute("Winner")
   title.Text=if winner=="" then "НИЧЬЯ" elseif winner==me:GetAttribute("TeamId") then "ПОБЕДА" else "АРЕНА ЗАВЕРШЕНА"
   replay.Text=(if choice==true then "Готов   " else "Ещё раз   ")..(state:GetAttribute("ReplayVotes") or 0).."/"..#list
   exit.Text=(if choice==false then "Жду лобби  ·  " else "В лобби  ·  ")..math.max(0,math.ceil(25+(state:GetAttribute("FinishedAt") or now)-now))
   if not ended then ended=true;panel.Visible=true;view(true);podiumView() elseif changed then podiumView() end
   return
  end
  title.Text="АРЕНА ШИНОБИ"
  if not panel.Visible then view(false) end
  for _,row in list do mark(row,now) end
  local secs=math.ceil(left)
  clock.Text=string.format("%02d:%02d",math.floor(secs/60),secs%60)
  clock.TextColor3=if secs<=60 then red else View.Text
  local due=state:GetAttribute("ScrollAt") or now
  local kind=state:GetAttribute("ScrollType")
  local respawn=me:GetAttribute("RespawnAt")
  local m=me.Character
  local hp=m and m:FindFirstChildOfClass("Humanoid")
  hpBar.Size=UDim2.fromOffset(if hp and hp.MaxHealth>0 then 152*hp.Health/hp.MaxHealth else 0,3)
  manaBar.Size=UDim2.fromOffset(if m then 152*(m:GetAttribute("Mana") or 0)/math.max(1,m:GetAttribute("MaxMana") or 1) else 0,3)
  local buff=m and m:GetAttribute("ArenaBuff")
  local t=state:GetAttribute("NoticeAt") or 0
  hint.Text=if respawn then "Возрождение через "..math.max(0,math.ceil(respawn-now))
   elseif m and now-(m:GetAttribute("ArenaRefreshAt") or -math.huge)<2 then "Перезарядка техник сброшена"
   elseif buff and m then A.Scrolls[buff].."  ·  "..math.max(0,math.ceil((m:GetAttribute("ArenaBuffUntil") or 0)-now)).." с"
   elseif kind and state:GetAttribute("ScrollPosition") then "Свиток  ·  "..A.Scrolls[kind]..(if due>now then " через "..math.ceil(due-now).." с" else " доступен")
   elseif left>A.Duration-7 then "Ур. 30   ·   Побеждает лучший по убийствам"
   elseif left>A.Duration-13 then "Техники −70% чакры  ·  Глаза бесплатно"
   elseif left<=60 then "Держись внутри круга" else "Свиток через "..math.max(0,math.ceil(due-now)).." с"
  banner.Text=if secs<=10 then tostring(secs) elseif secs<=60 and secs>=57 then "ФИНАЛЬНАЯ БИТВА"
   elseif now-t<3 then state:GetAttribute("ArenaNotice") or "" else ""
  if t>notice then
   notice=t
   local id=state:GetAttribute("LastScorer")
   local actor=if typeof(id)=="number" then Players:GetPlayerByUserId(id) else nil
   local hero=actor and actor.Character
   if hero and Visibility.presentation(hero)==0 then
    local flash=Instance.new("Highlight")
    flash.DepthMode=Enum.HighlightDepthMode.Occluded;flash.FillColor=gold
    flash.OutlineColor=gold;flash.FillTransparency=.52;flash.Parent=hero
    Tween:Create(flash,TweenInfo.new(.75),{OutlineTransparency=1,FillTransparency=1}):Play()
    game:GetService("Debris"):AddItem(flash,.8)
   end
   if now-lastVoice>3 then
    lastVoice=now
    local call=state:GetAttribute("ArenaCall")
    if typeof(call)=="string" then speak(call) end
   end
  end
 end
end
return UI
