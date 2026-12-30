--!strict
-- One active Arena at a time. clear() releases the board and restores the scene.
local Players=game:GetService("Players")
local CombatMetrics = require(script.Parent.CombatMetrics)
local Http=game:GetService("HttpService")
local Shared=game.ReplicatedStorage.Shared
local A=require(Shared.Game.ArenaRules)
local origin=require(Shared.Config.MapConfig).Origin+Vector3.yAxis
local Gear=require(Shared.Game.EquipmentRules)
local loot:any=nil
local Arena={}
local board:{[number]:any}={}
type TrainingSeat = {model:Model,profile:any,recalculate:()->()}
local bots:{[number]:TrainingSeat}={}
local combos={"","Двойное убийство","Тройное убийство","Четыре убийства","Пять убийств","Резня"}
local function row(id:number,name:string,hero:string,spawn:number)
 return {id=id,name=name,hero=hero,k=0,d=0,a=0,damage=0,absorbed=0,hunts=0,collected=0,
  guardTime=0,treasure=0,streak=0,best=0,combo=0,last=-100,spawn=spawn}
end
local function participant(id:number):Model?
 if bots[id] then return bots[id].model end
 local p=Players:GetPlayerByUserId(id)
 return if p then p.Character else nil
end
local hits:{[Model]:{[number]:{amount:number,time:number}}}=setmetatable({},{__mode="k"}) :: any
local state:Folder
local world:Folder
local saved:{Instance}={}
local radius,deadline,nextStep,lastStep,scrollAt,nextPublish=0,0,0,0,0,0
local target:number?=nil
local pickup:Vector3?=nil
local buff=0
local dirty=false
local running=false
local restoreMana:(Model,number)->boolean
local refreshSpeed:(Model)->()
local resetCooldowns:(Player)->()
local function point(i:number,n:number,r:number):Vector3
 local a=2*math.pi*i/n
 return origin+Vector3.new(math.cos(a)*r,0,math.sin(a)*r)
end
local function alive(m:Model?):(Model?,Humanoid?,BasePart?)
 local h=m and m:FindFirstChildOfClass("Humanoid")
 local root=m and m:FindFirstChild("HumanoidRootPart")
 if m and h and h.Health>0 and root and root:IsA("BasePart") then return m,h,root end
 return nil,nil,nil
end
local function publish():number?
 local list={}
 for _,row in board do
  if bots[row.id] or Players:GetPlayerByUserId(row.id) then table.insert(list,row) end
 end
 local winner=A.rank(list)
 if #list==1 then winner=list[1].id end
 target=A.hunted(list)
 state:SetAttribute("Hunted",target)
 state:SetAttribute("Standings",Http:JSONEncode(list))
 dirty=false
 return winner
end
function Arena.clear()
 if loot then loot.close();loot=nil end
 running=false
 dirty=false
 target=nil
 pickup=nil
 table.clear(board)
 table.clear(bots)
 table.clear(hits)
 if world then
  local ground=world:FindFirstChild("Ground")
  if ground and ground:GetAttribute("ArenaGround") then ground:Destroy() end
  for _,obj in saved do obj.Parent=world end
  table.clear(saved)
  world:SetAttribute("BattlefieldMode",nil)
  world:SetAttribute("BattlefieldReady",nil)
  world:SetAttribute("ArenaRadius",nil)
 end
 if state then
  for _,key in {"ArenaEnds","Hunted","Standings","ScrollAt","ScrollPosition","ScrollType","ArenaNotice","ArenaAnnouncer","ArenaBot","NoticeAt","ArenaCall"} do state:SetAttribute(key,nil) end
 end
end
local function wall(folder:Folder,frame:CFrame,size:Vector3)
 local p=Instance.new("Part")
 p.Name="ArenaWall"
 p.Anchored=true
 p.CanTouch=false
 p.Transparency=1
 p.CFrame=frame
 p.Size=size
 p.Parent=folder
end
function Arena.start(map:Folder,replica:Folder,match:any,participants:{Player},progress:any,stats:any,effects:any,
 speed:(Model)->(),reset:(Player)->())
 restoreMana,refreshSpeed,resetCooldowns=effects.restore,speed,reset
 world,state=map,replica
 local count=(workspace:GetAttribute("TrainingSize") or #participants)::number
 radius=A.radius(count)
 deadline=match.startedAt+A.Duration
 lastStep=match.startedAt
 nextStep,nextPublish,scrollAt=0,0,lastStep+A.interval(A.Duration)
 pickup=nil
 running=true
 for _,name in {"Bases","Decorations","Ground"} do
  local part=map:FindFirstChild(name)
  if part then table.insert(saved,part);part.Parent=game:GetService("ServerStorage") end
 end
 local stadium=Instance.new("Folder")
 stadium.Name="Ground"
 stadium:SetAttribute("ArenaGround",true)
 local floor=Instance.new("Part")
 floor.Name="Arena"
 floor.Material=Enum.Material.Sand
 floor.Anchored=true
 floor.Size=Vector3.new(2*radius+6,2,2*radius+6)
 floor.CFrame=CFrame.new(origin-Vector3.yAxis)
 floor.Color=Color3.fromRGB(164,125,89)
 floor.Parent=stadium
 for i=1,32 do
  local cf=CFrame.new(origin)*CFrame.Angles(0,math.pi*2*i/32,0)
  wall(stadium,cf*CFrame.new(0,18,-radius-1),Vector3.new(radius*.21,44,3))
 end
 for i=1,6 do
  local cf=CFrame.new(origin)*CFrame.Angles(0,math.pi*i/3+math.pi/6,0)*CFrame.new(0,2.6,-radius*.59)
  wall(stadium,cf*CFrame.Angles(0,.27,0),Vector3.new(9,5.2,6))
 end
 stadium.Parent=map
 map:SetAttribute("ArenaRadius",radius)
 map:SetAttribute("BattlefieldMode","Arena")
 map:SetAttribute("BattlefieldReady",true)
 state:SetAttribute("ArenaEnds",deadline)
 state:SetAttribute("ScrollAt",scrollAt)
 table.sort(participants,function(a:Player,b:Player) return a.UserId<b.UserId end)
 for i,p in participants do
  board[p.UserId]=row(p.UserId,p.DisplayName,tostring(p:GetAttribute("HeroId")),i)
 end
 loot=require(script.Parent.ArenaLootService).start(state,match,board,count,radius,progress,stats,effects,function() dirty=true end)
 publish()
end
function Arena.restore(p:Player,profile:any)
 local row=board[p.UserId]
 if row then profile.TotalKills=row.k;profile.TotalDeaths=row.d;profile.Assists=row.a;dirty=true end
end
-- Include departed participants and bots in the final report, without
-- admitting either one into the active roster or the rematch vote.
function Arena.standings():string
 local list,departed={},{}
 for id, entry in board do
  if bots[id] or Players:GetPlayerByUserId(id) then
   table.insert(list,entry)
  else
   local row=table.clone(entry)
   row.departed=true
   table.insert(departed,row)
  end
 end
 A.rank(list)
 A.rank(departed)
 for _, entry in departed do table.insert(list,entry) end
 return Http:JSONEncode(list)
end
local function place(id:number,m:Model,initial:boolean)
 local row=board[id]
 if not running or not row then return end
 local now=workspace:GetServerTimeNow()
 local r=A.zone(radius,deadline-now)*.83
 local best=point(row.spawn,(workspace:GetAttribute("TrainingSize") or #Players:GetPlayers())::number,r)
 if not initial then
  local score=-1
  -- Between cover sectors, even when the safe zone crosses the rocks.
  for i=1,12 do
   local pos=point(i-.5,12,r)
   local nearest=math.huge
   for other in board do
    if other==id then continue end
    local _,_,root=alive(participant(other))
    if root then nearest=math.min(nearest,(root.Position-pos).Magnitude) end
   end
   if nearest>score then score=nearest;best=pos end
  end
 end
 m:PivotTo(CFrame.lookAt(best+4*Vector3.yAxis,origin+4*Vector3.yAxis))
 if workspace:GetAttribute("TrainingSize") then m:SetAttribute("TrainingSpawn",m:GetPivot()) end
 m:SetAttribute("ArenaShield",now+A.SpawnShield)
end
function Arena.place(p:Player,m:Model,initial:boolean)
 place(p.UserId,m,initial)
end
function Arena.addBot(id:number,model:Model,slot:number,profile:any,recalculate:()->())
 if not running then return end
 local initial=board[id]==nil
 bots[id]={model=model,profile=profile,recalculate=recalculate}
 if initial then
  board[id]=row(id,model.Name,tostring(model:GetAttribute("HeroId")),slot)
  board[id].bot=true
 end
 place(id,model,initial)
 publish()
end
function Arena.exchangeBot(model:Model,node:Vector3Value,expected:string,now:number):boolean
 local id=model:GetAttribute("TrainingBotId")
 local seat=if typeof(id)=="number" then bots[id] else nil
 if not running or not loot or not seat or seat.model~=model then return false end
 if not loot.exchange(nil,model,node,expected,model:GetAttribute("RoundId"),now,seat.profile) then return false end
 seat.recalculate()
 return true
end
function Arena.hit(attacker:Model,victim:Model,amount:number,blocked:number,now:number)
 if not running or now>=deadline then return end
 local player=Players:GetPlayerFromCharacter(attacker)
 local id=if player then player.UserId else attacker:GetAttribute("TrainingBotId") or attacker:GetAttribute("SummonOwner")
 local owner=if typeof(id)=="number" then board[id] else nil
 local enemy=Players:GetPlayerFromCharacter(victim)
 local victimId=if enemy then enemy.UserId else victim:GetAttribute("TrainingBotId")
 if not owner or typeof(victimId)~="number" or victimId==id then return end
 local row=board[victimId]
 if not row then return end
 local model=participant(owner.id)
 if model then
  model:SetAttribute("ArenaShield",nil)
  if ((model:GetAttribute("ArenaCombat") :: number?) or 0)<now+A.Rest-.2 then model:SetAttribute("ArenaCombat",now+A.Rest) end
 end
 if ((victim:GetAttribute("ArenaCombat") :: number?) or 0)<now+A.Rest-.2 then victim:SetAttribute("ArenaCombat",now+A.Rest) end
 owner.damage+=amount
 if not bots[owner.id] then CombatMetrics.tierDamage(owner.id,amount) end
 row.absorbed+=math.max(0,blocked)
 local recent=hits[victim] or {}
 hits[victim]=recent
 local hit=recent[owner.id]
 recent[owner.id]={amount=amount+(if hit and now-hit.time<=10 then hit.amount else 0),time=now}
 dirty=true
end
local function heal(model:Model?,hp:number,mana:number)
 local m,h=alive(model)
 if not m or not h then return end
 h.Health=math.min(h.MaxHealth,h.Health+h.MaxHealth*hp*Gear.healing(m,workspace:GetServerTimeNow()))
 if mana>0 then
  restoreMana(m,((m:GetAttribute("MaxMana") or 0)::number)*mana)
 end
end
function Arena.death(event:any,plan:any,_recipients:{[number]:Player})
 local now=event.at
 if not running or now>=deadline or event.kind~="Hero" or not board[event.victimUserId] then return end
 local victim=board[event.victimUserId]
 local recent=hits[event.model] or {}
 hits[event.model]=nil
 local hp=event.model:FindFirstChildOfClass("Humanoid")
 local legendary=loot.drop(victim.id,now,event.position)
 victim.d+=1
 victim.streak,victim.combo,victim.last=0,0,-100
 for id,grant in plan do
  local row=board[id]
  if not row or id==victim.id then continue end
  if grant.Kills>0 then
   local bounty=target==victim.id
   A.kill(row,now)
   if legendary then row.treasure+=1 end
   if bounty then row.hunts+=1 end
   heal(participant(id),if bounty then .5 else .25,.4)
   local kills=math.min(row.combo,#A.Combos)
   local combo=combos[kills] or A.Combos[kills]
   local title=A.Titles[row.streak]
   local text=if bounty then "Охота завершена" elseif title then title else combo
   if text~="" then
    state:SetAttribute("ArenaCall",if combo~="" then A.Combos[kills] elseif bounty then "Shutdown" else "Killing spree")
    state:SetAttribute("ArenaAnnouncer",row.name)
    state:SetAttribute("ArenaBot",row.bot==true)
    state:SetAttribute("ArenaNotice",text..(if title and combo~="" then "  ·  "..combo else ""))
    state:SetAttribute("NoticeAt",now)
   end
  elseif grant.Assists>0 then
   row.a+=1
   local contribution=recent[id]
   heal(participant(id),if hp and contribution and contribution.amount>=hp.MaxHealth*.3 then .1 else 0,.15)
  end
 end
 publish()
end
local function roll(now:number)
 local center=math.random()<.3
 local gear=state:FindFirstChild("ArenaLoot")
 if center and gear then
  for _,v in gear:GetChildren() do
   if v:IsA("Vector3Value") and (v.Value-origin).Magnitude<10 then center=false;break end
  end
 end
 local pos=point(math.random(1,8),8,if center then 0 else radius*.36)
 pickup=pos
 buff=math.random(1,#A.Scrolls)
 state:SetAttribute("ScrollPosition",pos)
 state:SetAttribute("ScrollType",buff)
end
local function schedule(now:number)
 pickup=nil
 state:SetAttribute("ScrollPosition",nil)
 scrollAt=now+A.interval(deadline-now)
 state:SetAttribute("ScrollAt",scrollAt)
end
function Arena.step(now:number):boolean
 if not running then return false end
 if now>=deadline then return true end
 if now<nextStep then return false end
 nextStep=now+.1
 local dt=math.min(now-lastStep,.5)
 lastStep=now
 local zone=A.zone(radius,deadline-now)
 loot.step(now,zone)
 if not pickup and now>=scrollAt-A.Warning then roll(now) end
 if now>=scrollAt+A.PickupTime then schedule(scrollAt) end
 for id in board do
  local bot=bots[id]
  local p=if bot then nil else Players:GetPlayerByUserId(id)
  local m,h,root=alive(if bot then bot.model elseif p then p.Character else nil)
  if not m or not h or not root then continue end
  if m:GetAttribute("ArenaBuff") and ((m:GetAttribute("ArenaBuffUntil") :: number?) or 0)<=now then
   m:SetAttribute("ArenaBuff",nil)
   refreshSpeed(m)
  end
  local inRoom=m:GetAttribute("ObitoRealm") or m:GetAttribute("KakashiDimension")
  local delta=(root.Position-origin)*Vector3.new(1,0,1)
  if not inRoom and (delta.Magnitude>radius+1 or root.Position.Y<origin.Y-8) then
   local offset=if delta.Magnitude>0 then delta.Unit*(zone-6) else Vector3.zero
   m:PivotTo(CFrame.new(origin+offset+Vector3.yAxis*4))
  end
  if A.outside(m,deadline-now,delta.Magnitude,zone) then
   local before = h.Health
   h.Health=math.max(0,h.Health-h.MaxHealth*.09*dt)
   if p then CombatMetrics.zone(id,before-h.Health,h.Health<=0) end
   m:SetAttribute("ArenaCombat",now+A.Rest)
  elseif not inRoom and ((m:GetAttribute("ArenaCombat") :: number?) or 0)<=now and h.Health<h.MaxHealth then
   heal(m,.03*dt,0)
  end
  if inRoom then continue end
  if h.Health>0 then
   if bot then
    if loot.auto(nil,m,root.Position,now,bot.profile) then bot.recalculate() end
   elseif p then loot.auto(p,m,root.Position,now) end
  end
  if h.Health>0 and pickup and now>=scrollAt and (root.Position-pickup).Magnitude<=6 and not m:GetAttribute("ObitoPhase") then
   -- Claim first so a single scroll cannot refresh two overlapping heroes.
   schedule(scrollAt)
   if p then CombatMetrics.scroll(id,buff) end
   if buff==A.RefreshScroll then
    if p then resetCooldowns(p)
    else
     for key in m:GetAttributes() do
      if key:sub(1,6)=="Ready_" then m:SetAttribute(key,nil) end
     end
    end
    m:SetAttribute("ArenaRefreshAt",now)
   elseif buff==A.HealScroll then
    heal(m,.4,0)
   else
    m:SetAttribute("ArenaBuff",buff)
    m:SetAttribute("ArenaBuffUntil",now+A.PickupTime)
    refreshSpeed(m)
   end
  end
 end
 if dirty and now>=nextPublish then nextPublish=now+.5;publish() end
 return false
end
function Arena.stop(now:number)
 if not running then return end
 running=false
 loot.close(now)
end
function Arena.finish(match:any)
 Arena.stop(deadline)
 local id=publish()
 match.phase="Finished"
 match.finishedAt=deadline
 match.winner=if id then A.team(id) else nil
end
function Arena.leave(p:Player,position:Vector3?)
 if running and loot then
  local m=p.Character
  loot.drop(p.UserId,workspace:GetServerTimeNow(),position or (if m then m:GetPivot().Position else origin))
 end
 dirty=true
end
return Arena
