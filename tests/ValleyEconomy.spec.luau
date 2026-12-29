--!strict
-- A lane budget forecast with deterministic last hits. No live match statistics.
local Catalog = require("../src/shared/Config/ItemConfig")
local Config = require("../src/shared/Config/ProgressionConfig")
local Minions = require("../src/shared/Config/MinionConfig")
local Rewards = require("../src/shared/Game/RewardRules")
local Ledger = require("../src/shared/Game/RewardLedger")
local Shop = require("../src/shared/Game/ShopSuggestions")
local Rules = require("../src/shared/Game/ProgressionRules").configure(Config,Catalog.Items)
local Match = require("../src/shared/Game/MatchState")
local Towers = require("../src/shared/Config/TowerConfig")

local function roster(size:number): {Rewards.PlayerSample}
	local list: {Rewards.PlayerSample} = {}
	for id=1,2*size do
		table.insert(list,{userId=id,teamId=if id<=size then "Blue" else "Red",active=true,alive=true,inRange=true})
	end
	return list
end

local function pay(players:{Rewards.PlayerSample},reward:Rewards.Reward,id:number?): {[number]:Rewards.Grant}
	local ledger=Ledger.new()
	Ledger.record(ledger,{teamId="Blue",userId=id},"Red",1)
	local ok,killer,assists=Ledger.claim(ledger,1,Config.AttributionWindow)
	assert(ok and killer and not Ledger.claim(ledger,1,Config.AttributionWindow))
	local plan=Rewards.plan({kind="Minion",teamId="Red",killer=killer,assists=assists},
		players,reward,Config.HeroReward,Config.AssistReward,true)
	Rewards.shareLane(plan,reward.Gold,Config.SingleLaneShare)
	return plan
end

-- Verify the final payout after shareLane, including an allied NPC last hit.
for _,size in {1,5} do
	local players=roster(size)
	for _,stage in {{0,85,55,325},{360,105,68,400},{720,130,86,500},{1080,150,98,575},{1440,170,111,650}} do
		for _,npc in {false,true} do
			local gold, xp, kills = table.create(2*size,0), table.create(2*size,0), table.create(2*size,0)
			for _,kind in Minions.waveAt(stage[1]) do
				local plan=pay(players,Config.laneRewards(stage[1])[kind],if npc then nil else 1)
				for id,grant in plan do
					gold[id]+=grant.Gold
					xp[id]+=grant.XP
					kills[id]+=grant.MinionKills
				end
			end
			for id=1,2*size do
				local finisher=id==1 and not npc
				assert(gold[id]==(if id>size then 0 elseif finisher then stage[2] else stage[3]),"wave gold "..stage[1])
				assert(xp[id]==(if id>size then 0 else stage[4]))
				assert(kills[id]==(if finisher then #Minions.WaveComposition else 0))
			end
		end
	end
end
local samples=roster(5)
samples[2].alive=false
samples[3].inRange=false
samples[4].active=false
local plan=pay(samples,Config.MinionRewards.Ranged,1)
assert(not plan[2] and not plan[3] and not plan[4] and plan[5].Gold==16 and plan[5].XP==100)

-- One old leaf in a legendary recipe is usable once across three branches.
-- Upgrade an inventory of six, then sell and check that receipts cannot renew.
local profile=Rules.new()
for _,id in {"ChakraPaper","Jade","FocusInk","IronBlade","Fang","GuardianArmor"} do
	Rules.recordPurchase(profile,id,1)
end
local cost=Catalog.Items.SixPaths.Cost-Catalog.Items.ChakraPaper.Cost-Catalog.Items.Jade.Cost-Catalog.Items.FocusInk.Cost
assert(Rules.purchaseCost(profile.Owned,"SixPaths")==cost)
assert(Rules.purchaseReason(profile,cost-1,"SixPaths",100,100)=="NotEnoughGold")
assert(Rules.purchaseReason(profile,cost,"SixPaths",100,100)==nil)
Rules.recordPurchase(profile,"SixPaths",20)
for _,id in {"ChakraPaper","Jade","FocusInk"} do
	assert(not profile.Owned[id] and not profile.RefundUntil[id])
end
assert(profile.Owned.IronBlade and profile.Owned.Fang and profile.Owned.GuardianArmor)
assert(Rules.saleValue("SixPaths",profile.RefundUntil.SixPaths,20)==2500)

-- Start each build with unrelated gear and partly completed recipes. The value
-- added to the inventory must equal precisely what the server would debit.
local function inventory(owned:{[string]:boolean}): (number,number)
	local value,slots=0,0
	for id in owned do
		value+=Catalog.Items[id].Cost
		slots+=1
	end
	return value,slots
end
math.randomseed(20261229)
local checked=0
for _,builds in Catalog.Builds do
	for _,build in builds do
		for _=1,1000 do
			local data=Rules.new()
			for _=1,math.random(1,8) do
				local id=Catalog.Order[math.random(1,#Catalog.Order)]
				if Catalog.Items[id].Permanent and not Rules.purchaseReason(data,Config.MaxGold,id,100,100) then
					Rules.recordPurchase(data,id,0)
				end
			end
			local path=Shop.path(data.Owned,build)
			local step=Shop.progress(data.Owned,path,Shop.upgrades(data.Owned))
			local offer=Shop.offers(data.Owned,Config.MaxGold,path,nil)[1]
			assert(not offer or offer.id==step.nextBuy,build.Id)
			for _,id in path do
				if Rules.purchaseReason(data,Config.MaxGold,id,100,100) then continue end
				local before=inventory(data.Owned)
				local due=Rules.purchaseCost(data.Owned,id)
				Rules.recordPurchase(data,id,1)
				local after,slots=inventory(data.Owned)
				assert(after-before==due and due>0 and slots<=Catalog.Slots,id)
				checked+=1
			end
		end
	end
end
print("PASS mixed-inventory purchases",checked)

-- Equal exposure, one last hit per player in turn. Incoming gold is integer,
-- so a five-person rotation can differ from using a fractional average.
local function forecast(size:number,travel:number)
	local players=roster(size)
	local state=Match.new({"Blue","Red"})
	Match.advance(state,0,2*size,2*size,0,Minions.FirstWaveDelay)
	Match.advance(state,0,2*size,2*size,0,Minions.FirstWaveDelay)
	local milestone: {[number]: number}={}
	local gold, hits=Config.StartingGold,0
	local seen=0
	for second=0,3600 do
		if second>0 and second%Config.PassiveInterval==0 then gold+=Config.SingleLanePassive end
		local spawn=second-travel
		if Match.waveDue(state,spawn,Minions.WaveInterval) then
			for _,kind in Minions.waveAt(spawn) do
				local grants=pay(players,Config.laneRewards(spawn)[kind],hits%size+1)
				gold+=grants[1].Gold
				hits+=1
			end
		end
		for value=seen+1,gold do milestone[value]=second end
		seen=gold
		if seen>=10000 then break end
	end
	return milestone
end

local function clock(sec:number)
	return string.format("%02d:%02d",math.floor(sec/60),sec%60)
end
for _,size in {1,5} do
	local budget=forecast(size,35)
	local first,last={},{}
	for _,builds in Catalog.Builds do
		for _,build in builds do
			local total=Shop.progress({},build.Items,{}).remaining
			local initial=Rules.purchaseCost({},build.Items[1])
			assert(budget[initial] and budget[total] and budget[initial]<budget[total])
			table.insert(first,budget[initial])
			table.insert(last,budget[total])
		end
	end
	local sustain=assert(Shop.build("Madara","sustain"))
	local initial=Rules.purchaseCost({},sustain.Items[1])
	local total=Shop.progress({},sustain.Items,{}).remaining
	assert(initial==950 and total==7600 and budget[80]==0)
	print(string.format("FORECAST %dv%d, 35s travel, Madara sustain: %s / %s, %d builds: %s-%s / %s-%s",size,size,
		clock(budget[initial]),clock(budget[total]),#first,clock(math.min(table.unpack(first))),
		clock(math.max(table.unpack(first))),clock(math.min(table.unpack(last))),clock(math.max(table.unpack(last)))))
end
local health=Towers.Health*Towers.Tiers[1].HealthMultiplier
assert(math.ceil(health/100)==6 and math.ceil(health/(100*Towers.UnsupportedDamage))==24)
print("PASS Valley: lane payout, duplicate death, team eligibility, full bag, inherited receipts and forecasts")
