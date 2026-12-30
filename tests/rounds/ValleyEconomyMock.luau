--!nocheck
-- tests/run-valley-economy.ps1 supplies production modules. Only player signals,
-- positions, the clock and confirmed kill events are simulated here.
local loadModule=require
-- PLAYER_ENGINE
Shared.Config.BalanceConfig=loadModule("../src/shared/Config/BalanceConfig")
Shared.Config.MinionConfig=loadModule("../src/shared/Config/MinionConfig")
Shared.Game.RewardRules=loadModule("../src/shared/Game/RewardRules")
Shared.Game.JungleRules=loadModule("../src/shared/Game/JungleRules")
Shared.Game.TrainingRules=loadModule("../src/shared/Game/TrainingRules")
local build=loadModule("../src/shared/Game/ShopSuggestions").build("Madara","sustain")
local config=Shared.Config.ProgressionConfig
local rules=Shared.Game.ProgressionRules.configure(config,Shared.Config.ItemConfig.Items)
local minions=Shared.Config.MinionConfig
local combat=services.CombatMetrics
combat.configure({},Shared.Config.ItemConfig)
local life={Died=Instance.new("BindableEvent"), SummonKilled=Instance.new("BindableEvent"),ResetHistory=function() end}
services.CombatLifeService=life
services.TeamService.IsNeutral=function(m) return m:GetAttribute("CampTier")~=nil end
workspace.GetAttribute=function() return nil end
local reward=(function()
-- MODULE RewardService
end)()
local notices=0
reward.Start(Instance.new("RemoteEvent"),{FireClient=function() notices+=1 end})
local players={}
Players.GetPlayers=function() return players end
local function point(x)
	return setmetatable({x=x},{__sub=function(a,b) return {Magnitude=math.abs(a.x-b.x)} end})
end
local function add(id,side)
	local p=join(id)
	p:SetAttribute("HeroId","Madara")
	p:SetAttribute("TeamId",side)
	roster.members[id].teamId=side
	local m=spawn(p,1000,500)
	m.root={IsA=function(_,key) return key=="BasePart" end,Position=point(70)}
	function m:FindFirstChild() return self.root end
	table.insert(players,p)
end
local function death(kind,id,spawned,tier)
	local event={model=object({WaveElapsed=spawned,CampTier=tier}),lifeId=1,roundId=active.roundId,
		kind="Minion",minionType=kind,teamId=if tier then "Neutral" else "Red",at=now,
		position=point(0),killer={teamId="Blue",userId=id},assists={}}
	life.Died:Fire(event)
	life.Died:Fire(event)
end

for _,size in {1,5} do
	table.clear(players)
	for i=1,2*size do add(i,if i<=size then "Blue" else "Red") end
	local hero=players[1]
	local data=Progression.Get(hero)
	local start=now
	active.phase="InProgress"
	active.startedAt=start
	local totals={}
	combat.begin(active.roundId,"SingleLane",start,function(id,key,value,code)
		if id~=1 then return end
		local name=key..(code or "")
		totals[name]=(totals[name] or 0)+value
	end)
	notices=0
	local request=1
	assert(Shop.HandleRequest(hero,request,"ChakraPaper",active.roundId))
	assert(not Shop.HandleRequest(hero,request,"IronBlade",active.roundId))
	assert(Economy.GetGold(hero)==20)
	local purchases={}
	local hit,spent=0,80
	for second=1,2000 do
		now=start+second
		reward.Update(now)
		reward.Update(now)
		local created=second-35
		if created>=minions.FirstWaveDelay and (created-minions.FirstWaveDelay)%minions.WaveInterval==0 then
			for _,kind in minions.waveAt(created) do
				death(kind,hit%size+1,created)
				hit+=1
			end
			if second==40 then
				assert(notices==4 and data.Level==3 and data.CurrentXP==75)
				assert(Economy.GetGold(hero)==20+4*32+(if size==1 then 85 else 62))
				if size==5 then
					assert(Economy.GetGold(players[5])==100+4*32+55)
					assert(Progression.Get(players[5]).CurrentXP==75)
				end
			end
		end
		local id=build.Items[1+#purchases]
		local price=rules.purchaseCost(data.Owned,id)
		local before=Economy.GetGold(hero)
		if before>=price then
			request+=1
			assert(Shop.HandleRequest(hero,request,id,active.roundId))
			assert(data.Owned[id] and not data.Owned.ChakraPaper and Economy.GetGold(hero)==before-price)
			spent+=price
			table.insert(purchases,second)
			if #purchases==6 then break end
		end
	end
	assert(spent==7600 and hit==notices)
	assert(purchases[1]==(if size==1 then 140 else 160) and purchases[6]==(if size==1 then 920 else 1080))
	local enemy=players[size+1]
	assert(Economy.GetGold(enemy)==100+math.floor((now-start)/10)*32 and Progression.Get(enemy).CurrentXP==0)
	print(string.format("PASS scripted %dv%d service time: %s seconds, %d last hits paid once",size,size,table.concat(purchases,", "),hit))
	if size==5 then
		local ally=players[5]
		local before=Economy.GetGold(ally)
		local own=Economy.GetGold(hero)
		death("Jungle",1,nil,4)
		assert(Economy.GetGold(hero)==own+150 and Economy.GetGold(ally)==before)
		ally.Character.root.Position=point(70.1)
		death("Melee",nil,0)
		assert(Economy.GetGold(ally)==before and Economy.GetGold(hero)==own+150+13)
	end
	active.phase="Finished"
	local balance=Economy.GetGold(hero)
	death("Melee",1,0)
	reward.Update(now+20)
	assert(Economy.GetGold(hero)==balance and not Shop.HandleRequest(hero,request+1,"IronBlade",active.roundId))
	local old=active.roundId
	combat.finish(old,1)
	assert(totals.FirstBuyChakraPaper==0 and totals.ItemBuyChakraPaper==1)
	assert(totals.GoldSpent==spent and totals.GoldEarned==balance+spent-100)
	assert(totals.BuildMatchMadara_sustain==1 and totals.LastHits==math.ceil(hit/size))
	assert((totals.BossKills or 0)==(if size==5 then 1 else 0))
	active.roundId+=1
	reward.Reset()
	Progression.ResetMatch()
	Shop.ResetSessions()
	active.phase="InProgress"
	active.startedAt=now
	local fresh=Progression.Get(hero)
	assert(fresh.Level==1 and fresh.CurrentXP==0 and fresh.TotalMinionKills==0 and not next(fresh.Owned))
	assert(not Shop.HandleRequest(hero,request+2,"ChakraPaper",old) and Economy.GetGold(hero)==100)
	assert(not Shop.HandleRequest(hero,1,"ChakraPaper",active.roundId),"old rig")
	spawn(hero,1000,500)
	assert(Shop.HandleRequest(hero,2,"ChakraPaper",active.roundId) and Economy.GetGold(hero)==20)
end
print("PASS full XP at 70, no share beyond 70 or for jungle, finished payouts frozen, rematch resets, stale purchase refused")
