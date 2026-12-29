--!nonstrict
-- Run in the isolated LootDuel or LootQA place after the Refresh check.
return function(env)
 local state,s,waitFor,mark=env.state,env.s,env.waitFor,env.mark
 local a,b=table.unpack(env.group)
 local teams=require(s.TeamService)
 local prog=require(s.HeroProgressionService)
 local effects=require(s.EquipmentEffects)
 local damage=require(s.DamageService)
 local rules=require(game.ReplicatedStorage.Shared.Game.ArenaLoot)
 local folder=assert(state:FindFirstChild("ArenaLoot"))
 local function find(id)
  local node,count=nil,0
  for _,v in folder:GetChildren() do
   if v:IsA("Vector3Value") then
    local item=v:GetAttribute("Item")
    if (id and item==id) or (not id and rules.Tier[item]==5) then node=v count+=1 end
   end
  end
  return node,count
 end
 local function equipped(profile,id)
  local n=0
  for _,owned in profile.Owned do if owned then n+=1 end end
  return n==1 and profile.Owned[id]
 end
 local function standings(p)
  for _,entry in game:GetService("HttpService"):JSONDecode(state:GetAttribute("Standings")) do
   if entry.id==p.UserId then return entry end
  end
 end
 local pa,pb=assert(prog.Get(a)),assert(prog.Get(b))
 waitFor("mirror",function() return find("Mirror") end)
 local pos=find("Mirror").Value
 env.place(a,pos+Vector3.xAxis*3.5)
 env.place(b,pos-Vector3.xAxis*3.5)
 waitFor("claim",function() return pa.Owned.Mirror or pb.Owned.Mirror end)
 assert(pa.Owned.Mirror~=pb.Owned.Mirror and not find("Mirror"),"duplicate claim")
 if pb.Owned.Mirror then a,b=b,a pa,pb=pb,pa end
 assert(equipped(pa,"Mirror") and not next(pb.Owned),"slots")
 assert(not a.Character:GetAttribute("ArenaShield"),"shield on pickup")
 env.place(b,env.center-Vector3.zAxis*12)
 mark("one winner at same artifact")
 waitFor("vest",function() return find("JoninVest") end)
 waitFor("throw available",function() return require(s.CombatService).CanThrow(a.Character) end)
 local ack=Instance.new("RemoteEvent")
 ack.Name="LootChecked"
 local checked={}
 ack.OnServerEvent:Connect(function(p,step)
  if p==a then checked[step]=true end
 end)
 ack:SetAttribute("Finish",env.mode=="LootQA")
 ack.Parent=state
 state:SetAttribute("LootTester",a.UserId)
 waitFor("Mirror activation",function() return pa.ReadyAt.Mirror and a.Character:GetAttribute("MirrorUntil") end)
 local due=pa.ReadyAt.Mirror
 assert(due-workspace:GetServerTimeNow()>30,"incorrect active cooldown")
 env.place(a,find("JoninVest").Value)
 waitFor("exchange",function() return equipped(pa,"JoninVest") end)
 local mirror,count=find("Mirror")
 assert(count==1 and mirror:GetAttribute("Ready")==due and not pa.ReadyAt.Mirror,"cooldown not transferred")
 assert(not a.Character:GetAttribute("MirrorUntil"),"stale active buff")
 waitFor("exchange back",function() return equipped(pa,"Mirror") end)
 waitFor("client saw second exchange",function() return checked.exchange end)
 assert(pa.ReadyAt.Mirror==due and not find("Mirror"),"second activation")
 local _,vests=find("JoninVest")
 assert(vests==1 and not effects.startCooldown(a.Character,"Mirror",workspace:GetServerTimeNow()),"duplicate exchange")
 mark("single slot, swap twice, cooldown intact")
 env.place(a,env.center+Vector3.xAxis*12)
 env.place(b,env.center-Vector3.xAxis*12)
 local body=a.Character
 assert(damage.Apply(b.Character,body.Humanoid,100000,"Pure")>0,"first hit")
 waitFor("death drop",function() return find("Mirror") end)
 local node,total=find("Mirror")
 assert(total==1 and node:GetAttribute("Ready")==due and not pa.Owned.Mirror,"missing death cooldown")
 env.place(b,node.Value)
 waitFor("death transfer",function() return equipped(pb,"Mirror") end)
 assert(pb.ReadyAt.Mirror==due and not effects.startCooldown(b.Character,"Mirror",workspace:GetServerTimeNow()))
 waitFor("respawn",function() return a.Character and a.Character~=body and teams.IsSpawnReady(a) end)
 assert(not next(prog.Get(a).Owned),"item copied on respawn")
 mark("death drop, transfer, respawn")
 waitFor("legend",function() return find(nil) end)
 local first=find(nil)
 local id=first:GetAttribute("Item")
 env.place(a,first.Value)
 waitFor("legend equipped",function() return equipped(prog.Get(a),id) end)
 task.wait(1.2)
 assert(damage.Apply(b.Character,a.Character.Humanoid,100000,"Pure")>0,"legend hit")
 waitFor("legendary dropped",function() return find(id) end)
 waitFor("kill credit",function() return standings(b).treasure==1 end)
 local owner,killer=standings(a),standings(b)
 assert(owner.collected==3 and owner.guardTime>=1 and not owner.item,"collection credit")
 assert(killer.item=="Mirror" and killer.k==2 and owner.d==2 and killer.treasure==1,"repeat kill")
 mark("2 kills, 1 treasure award, held time")
 waitFor("second distinct legend",function()
  local _,n=find(nil)
  return n==2
 end)
 local _,same=find(id)
 assert(same==1,"repeated legendary")
 mark("two separate legendary events")
 if env.mode=="LootQA" then
  waitFor("finish",function() return state:GetAttribute("Phase")=="Finished" end,25)
  assert(not folder.Parent,"loot folder survived finish")
  waitFor("podium",function() return checked.podium end)
  mark("loot cleanup and podium awards")
  return
 end
 -- Exercise the real PlayerRemoving handler's snapshot operation. Keep the
 -- Studio client connected for EndTest and prevent immediate auto-repickup.
 local ready=b.Character:GetAttribute("ArenaCombat")
 local position=b.Character:GetPivot().Position
 teams.Disconnect(b)
 b.Character:SetAttribute("CombatDisabled",true)
 local ticket=assert(teams.Snapshot(b.UserId),"missing disconnect snapshot")
 local drop,drops=find("Mirror")
 assert(drops==1 and drop:GetAttribute("Ready")==due and (drop.Value-position).Magnitude<6,"disconnect drop")
 assert(not ticket.profile.Owned.Mirror and not ticket.profile.ReadyAt.Mirror,"item duplicated into snapshot")
 assert(ticket.life and ticket.life.effects.ArenaCombat==ready and ready>workspace:GetServerTimeNow(),"effect deadline reset")
 require(s.ArenaService).leave(b)
 local _,again=find("Mirror")
 assert(again==1,"duplicate departure drop")
 mark("disconnect handler, cooldown and snapshot, no duplicate drop")
end
