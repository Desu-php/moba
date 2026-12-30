--!nonstrict
-- Studio only. Keep the Player, replace the rig and exercise the real snapshot
-- adapters. The independent Player replacement test lives in reconnect-mock.
assert(game:GetService("RunService"):IsStudio())
local S=game.ServerScriptService.Server.Services
local R=game.ReplicatedStorage
local p=game.Players:GetPlayers()[1] or game.Players.PlayerAdded:Wait()
local driver=Instance.new("RemoteEvent")
driver.Name="TrainingRoundDriver"
driver.Parent=R
local replica=R:WaitForChild("SurvivalState",60)
local teams=require(S.TeamService)
local state=teams.GetState()
local econ=require(S.EconomyService)
local profiles=require(S.HeroProgressionService)
local shop=require(S.ItemShopService)
local ledger=require(S.DamageService)
local roster=require(R.Shared.Game.MatchRoster)
local recovery=require(S.ReconnectState)
local report={}
local function mark(s)
 table.insert(report,s)
 workspace:SetAttribute("RecoveryReport",table.concat(report," / "))
 print("[Recovery]",s)
end
local function untilReady(fn,seconds)
 local start=os.clock()
 repeat task.wait(.1); if fn() then return end until os.clock()-start>seconds
 error("Timeout "..state.phase)
end
local function run()
 untilReady(function() return p:GetAttribute("InVillage") and teams.IsSpawnReady(p) end,50)
 mark("started")
 task.wait(1)
 local config=require(R.Shared.Config.VillageLobby)
 p.Character:PivotTo(CFrame.new(config.Origin+config.Pads.SingleLaneTraining.Offset+Vector3.new(0,4,0)))
 untilReady(function()return state.phase=="SelectingHeroes" and replica:GetAttribute("DraftEnds") end,35)
 R.TrainingRoundDriver:FireClient(p,1,"Confirm")
 untilReady(function()return state.phase=="InProgress" end,20)
 local before=econ.GetGold(p)
 local ok,err=shop.HandleRequest(p,1,"IronBlade",1)
 assert(ok,err)
 assert(not shop.HandleRequest(p,1,"IronBlade",1))
 assert(econ.GetGold(p)==before-require(R.Shared.Config.ItemConfig).Items.IronBlade.Cost)
 mark("one debit")
 local victim=require(S.MinionSpawnerService).Spawn("Red","Mid","Melee",1)
 local hp=victim:FindFirstChildOfClass("Humanoid")
 assert(ledger.Apply(p.Character,hp,100000,"Pure")>0)
 untilReady(function()return profiles.Get(p).TotalMinionKills==1 end,3)
 assert(ledger.Apply(p.Character,hp,100000,"Pure")==0 and profiles.Get(p).TotalMinionKills==1)
 mark("one reward")
 profiles.AddXP(p,1200)
 local old=p.Character
 local hero=old:FindFirstChildOfClass("Humanoid")
 hero.Health=hero.MaxHealth*.45
 local sess=require(S.NarutoAbilityService).Get(p)
 sess.pool.mana=sess.pool.maximum*.35
 local now=workspace:GetServerTimeNow()
 old:SetAttribute("Ready_ExtraQA",now+32)
 -- An actual training exit must never create a PvP reservation.
 assert(workspace:GetAttribute("TrainingSize") and teams.Roster().locked)
 teams.Disconnect(p)
 assert(not teams.Snapshot(p.UserId),"training reserved a seat")
 mark("training excluded")
 -- Keep the real rig, equipment and services. Only this Studio fixture
 -- supplies a synthetic opposing seat for the disconnect/rejoin interval.
 local members=teams.Roster()
 members.locked=false
 assert(roster.join(members,-400001)~=roster.teamOf(members,p.UserId))
 roster.lock(members)
 assert(roster.opposition(members,now,false))
 workspace:SetAttribute("TrainingSize",nil)
 teams.Disconnect(p)
 local ticket=assert(teams.Snapshot(p.UserId),"snapshot missing")
 local directory=require(S.RejoinDirectory)
 assert(directory.accepts(p,1,now+59) and not directory.accepts(p,1,now+61))
 assert(ticket.profile.Level>1 and ticket.profile.Owned.IronBlade and ticket.profile.TotalMinionKills==1)
 mark("captured")
 task.wait(.5)
 assert(replica:GetAttribute("OpponentEnds") and state.phase=="InProgress")
 assert(roster.join(teams.Roster(),p.UserId,workspace:GetServerTimeNow()))
 directory.release(p.UserId)
 assert(recovery.restore(p,ticket,1),"restore")
 assert(not recovery.restore(p,ticket,1),"duplicate")
 teams.RequestHeroSpawn(p)
 untilReady(function()return p.Character~=old and teams.IsSpawnReady(p) and not p.Character:GetAttribute("Restoring") end,20)
 local h=p.Character:FindFirstChildOfClass("Humanoid")
 local data=profiles.Get(p)
 local pool=require(S.NarutoAbilityService).Get(p).pool
 mark(string.format("restored level %d health %.2f mana %.2f",data.Level,h.Health/h.MaxHealth,pool.mana/pool.maximum))
 assert(h.Health/h.MaxHealth<.6 and pool.mana/pool.maximum<.5)
 assert(data.Owned.IronBlade and data.TotalMinionKills==1 and econ.GetGold(p)>=ticket.gold)
 assert(not replica:GetAttribute("OpponentEnds"))
 assert(p.Character:GetAttribute("Ready_ExtraQA")==now+32,"cooldown")
 mark("PASS")
end
task.spawn(function()local ok,err=pcall(run);if not ok then mark("FAIL "..tostring(err)) end end)
