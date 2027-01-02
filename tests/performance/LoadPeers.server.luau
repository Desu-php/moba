--!nonstrict
-- Local StudioTestService fixture. HeroAbility and its normal replication are
-- unchanged. The harness issues server intents, not taps or inbound casts.
local test=game:GetService("StudioTestService")
assert(game:GetService("RunService"):IsStudio())
local mode,digits=tostring(test:GetTestArgs()):match("^Perf(%a+)(%d+)$")
if not mode then return end
local n=tonumber(digits)
local R=game.ReplicatedStorage
local players=game.Players
local H=game.HttpService
local S=game.ServerScriptService.Server.Services
local remote=Instance.new("RemoteEvent")
local ready,tracking,results,acks={},{},{},{}
remote.Name="Load06Peers"
remote.OnServerEvent:Connect(function(p,event,data)
	if event=="ready" then ready[p]=true;acks[p]={}
	elseif event=="tracking" then tracking[p]=true
	elseif event=="ack" then
		local first=acks[p][data]
		if first then first.duplicates+=1 else acks[p][data]={at=os.clock(),duplicates=0} end
	elseif event=="result" then results[p]=data end
end)
remote.Parent=R
local function waitFor(label,fn)
	local stop=os.clock()+(if label=="village" then 180 else 75)
	repeat task.wait(.1) assert(os.clock()<stop,"timeout "..label.." players="..#players:GetPlayers()) until fn()
end
local function rounded(value) return math.round(value*100)/100 end
local function run()
	local state=assert(R:WaitForChild("SurvivalState",65))
	assert(table.find(require(R.Shared.Config.MatchSizes).Options[mode],n))
	local teams=require(S.TeamService)
	local dev=require(S.DeveloperCommandService)
	local heroes=require(S.HeroService)
	local ability=require(S.AbilityService)
	local summons=require(S.NarutoSummonService)
	local toads=require(S.GamakichiService)
	local neji=require(S.NejiAbilityService)
	local damage=require(S.DamageService)
	local resource=require(S.NarutoAbilityService)
	local stats=require(S.HeroProgressionService)
	local defs=require(R.Shared.Abilities.NejiDefinitions)
	local price=require(R.Shared.Game.EquipmentRules).price
	local cooldown=require(R.Shared.Config.JungleConfig).cooldown
	local village=require(R.Shared.Config.VillageLobby)
	local window,peak,finish=require(R.PerfWindow)(script)
	local function mark(name)
		window(name)
		remote:FireAllClients(name)
	end
	waitFor("village",function()
		local group=players:GetPlayers()
		if #group~=n then return false end
		for _,p in group do
			if not (ready[p] and p:GetAttribute("InVillage") and teams.IsSpawnReady(p)) then return false end
		end
		return true
	end)
	local roster=players:GetPlayers()
	mark("village")
	task.wait(6)
	mark("load")
	for i,p in roster do
		local pad=assert(village.Pads[mode..n.."_"..i])
		p.Character:PivotTo(CFrame.new(village.Origin+pad.Offset+Vector3.new(0,4,0)))
	end
	waitFor("draft",function() return state:GetAttribute("Phase")=="SelectingHeroes" and state:GetAttribute("DraftEnds") end)
	assert(teams.MatchMode()==mode and teams.ExpectedPlayers()==n)
	-- Preserve the Neji vs. clone caster probe and mirror the pool in larger teams.
	local ownerTeam=roster[1]:GetAttribute("TeamId")
	local allies={"Neji","OrangeNinja","Madara","Kakashi","Sasuke"}
	local enemies={"OrangeNinja","Neji","Madara","Kakashi","Sasuke"}
	local seats,casters={},{}
	for i,p in roster do
		local pick=if i==1 then "Neji" else "OrangeNinja"
		if mode=="SingleLane" then
			local team=assert(p:GetAttribute("TeamId"))
			local lineup=if team==ownerTeam then allies else enemies
			seats[team]=(seats[team] or 0)+1
			if seats[team]>1 then
				local ok,reason=heroes.TrySelect(p,lineup[1])
				assert(not ok and reason=="Героя уже выбрал союзник")
			end
			pick=lineup[seats[team]]
		end
		assert(heroes.TrySelect(p,pick))
		if pick=="OrangeNinja" then table.insert(casters,p) end
	end
	waitFor("fight",function() return state:GetAttribute("Phase")=="InProgress" end)
	mark("spawn")
	local owner,target=roster[1],nil
	for i,p in roster do
		if mode=="SingleLane" then assert(dev.Execute(p,"level 30")) end
		if not target and p~=owner and teams.IsEnemy(owner.Character,p.Character) then target=p end
		local a=math.pi*2*i/n
		p.Character:PivotTo(CFrame.new(math.cos(a)*17,37,math.sin(a)*17))
	end
	assert(target,"no enemy")
	local epoch=teams.GetState().roundId
	remote:FireAllClients("track",owner,target,epoch)
	waitFor("tracking",function()
		for _,p in roster do if not tracking[p] then return false end end
		return true
	end)
	task.wait(1)
	local a={attempts=0,starts=0,stops=0,early=0,lateHits=0,hitCasts=0,missCasts=0,hits=0,damage=0,
		replay=0,cdReject=0,stale=0,badMana=0,badCD=0,badReject=0,serverDupes=0,visual=0,denied={}}
	local top,toadsActive,cloneCasts,requested=0,0,0,0
	for _,p in casters do
		if ability.TryCast(p,50001,p.Character,"Gamakichi") then requested+=1 end
	end
	task.wait(2)
	for _,p in roster do if toads.Get(p) then toadsActive+=1 end end
	local function clones(id)
		for _,p in casters do
			if teams.IsSpawnReady(p) then
				dev.Execute(p,"refresh")
				if ability.TryCast(p,id,p.Character,"ShadowClones") then cloneCasts+=1 end
			end
		end
	end
	local stamps={}
	local visual=neji.Visual.Event:Connect(function(msg)
		if msg.kind=="Neji" and msg.id=="NejiSpin" then
			if stamps[msg.at] then a.serverDupes+=1 end
			stamps[msg.at]=os.clock()
			a.visual+=1
		end
	end)
	local hits=damage.Applied.Event:Connect(function(source,victim,amount,_,kind)
		if source==owner.Character and victim==target.Character and kind=="Pure" then
			a.hits+=1
			a.damage+=amount
		end
	end)
	local sampler=game:GetService("RunService").Heartbeat:Connect(function()
		top=math.max(top,summons.GetCount())
		peak(top)
	end)
	local rank=assert(stats.Get(owner).Learned.NejiSpin)
	local started=os.clock()
	mark("fight")
	local nextWave,waves,tail=0,0,false
	while a.starts<104 and os.clock()-started<108 and state:GetAttribute("Phase")=="InProgress" do
		local now=os.clock()
		if not tail and now-started>=60 then mark("tail");tail=true end
		if now-started>=nextWave then
			waves+=1
			clones(50001+waves)
			nextWave+=25
		end
		if not teams.IsSpawnReady(owner) or not teams.IsSpawnReady(target) then task.wait(.25);continue end
		-- The next measured action starts on a restored fixture. The debit,
		-- cancellation and resulting cooldown are checked BEFORE the reset.
		assert(dev.Execute(owner,"refresh"))
		local m,other=owner.Character,target.Character
		local hp=other:FindFirstChildOfClass("Humanoid")
		hp.Health=hp.MaxHealth
		m:PivotTo(CFrame.new(-3,37,0))
		other:PivotTo(CFrame.new(3,37,0))
		a.attempts+=1
		local id=80000+4*a.attempts
		local pool=resource.Get(owner).pool
		local mana=pool.mana
		local cost=price(m,"NejiSpin",defs.cost("NejiSpin",rank,false))
		local function cast(r,round)
			return ability.HandleRequest(owner,r,m,"NejiSpin",round or epoch)
		end
		local before=a.hits
		local ok,why=cast(id)
		if ok then
			a.starts+=1
			if math.abs(mana-pool.mana-cost)>.001 then a.badMana+=1 end
			local instant=a.starts%4==0
			if instant then a.early+=1 else task.wait(.12) end
			local beforeStop=pool.mana
			local stopped=cast(id+1)
			if stopped and not m:GetAttribute("NejiCast") then a.stops+=1 end
			if math.abs(beforeStop-pool.mana)>.001 then a.badMana+=1 end
			local cd=(m:GetAttribute("Ready_NejiSpin") or 0)-(m:GetAttribute("CooldownStart_NejiSpin") or 0)
			local expected=cooldown(m,workspace:GetServerTimeNow(),defs.cooldown("NejiSpin",rank))
			if math.abs(cd-expected)>.05 then a.badCD+=1 end
			local _,stale=cast(id+3,epoch-1)
			if stale=="StaleRound" then a.stale+=1 else a.badReject+=1 end
			if a.starts%10==1 then
				local _,reason=cast(id)
				if reason=="Replay" then a.replay+=1 else a.badReject+=1 end
			elseif a.starts%10==6 then
				local _,reason=cast(id+2)
				if reason=="Cooldown" then a.cdReject+=1 else a.badReject+=1 end
			end
			task.wait(math.max(.1,.78-(os.clock()-now)))
			if instant then a.lateHits+=a.hits-before
			elseif a.hits>before then a.hitCasts+=1 else a.missCasts+=1 end
		else
			a.denied[why]=(a.denied[why] or 0)+1
			task.wait(.78)
		end
	end
	sampler:Disconnect()
	visual:Disconnect()
	hits:Disconnect()
	mark("drain")
	task.wait(3)
	if mode=="SingleLane" and state:GetAttribute("Phase")=="InProgress" then
		require(S.BaseService).Get("Red").humanoid.Health=0
	end
	waitFor("results",function() return state:GetAttribute("Phase")=="Finished" and state:FindFirstChild("Results") end)
	finish()
	remote:FireAllClients("done")
	waitFor("measurements",function()
		for _,p in roster do if not results[p] then return false end end
		return true
	end)
	local summary={mode=mode,n=n,clones=top,casts=cloneCasts,toads=toadsActive,requested=requested,
		actions=a,rows={},results=#state.Results:GetChildren(),reason=state:GetAttribute("FinishReason"),server={}}
	for k,v in script:GetAttributes() do if type(v)=="string" then summary.server[k]=H:JSONDecode(v) end end
	summary.ok=a.starts>=100 and a.starts==a.stops and a.starts==a.visual and a.stale==a.starts
		and a.serverDupes+a.badMana+a.badCD+a.badReject+a.lateHits+a.missCasts==0 and a.hits>0
	for i,p in roster do
		local row=results[p]
		local rtt={}
		row.index,row.missing,row.unknown,row.ackDupes,row.over500=i,0,0,0,0
		for stamp,t in stamps do
			local ack=acks[p][stamp]
			if not ack then row.missing+=1;continue end
			local ms=(ack.at-t)*1000
			if ms>500 then row.over500+=1 end
			row.ackDupes+=ack.duplicates
			table.insert(rtt,ms)
		end
		for stamp in acks[p] do if not stamps[stamp] then row.unknown+=1 end end
		table.sort(rtt)
		row.acks=#rtt
		if #rtt>0 then
			row.rtt50=rounded(rtt[math.ceil(#rtt*.5)])
			row.rtt95=rounded(rtt[math.ceil(#rtt*.95)])
			row.rtt99=rounded(rtt[math.ceil(#rtt*.99)])
			row.rttMax=rounded(rtt[#rtt])
		end
		row.ok=row.visual==a.starts and row.acks==a.starts and
			row.missing+row.unknown+row.dupes+row.order+row.ackDupes+row.wrongRound+row.replyDupes+row.badCD==0
		if p==owner then
			row.ok=row.ok and row.starts==a.starts and row.stops==a.stops and row.hits==a.hits and math.abs(row.damage-a.damage)<.05
		end
		summary.ok=summary.ok and row.ok
		table.insert(summary.rows,row)
		print("[Load06 client]",i,H:JSONEncode(row))
	end
	print("[Load06 actions]",H:JSONEncode(a))
	return H:JSONEncode(summary)
end
local ok,msg=xpcall(run,debug.traceback)
test:EndTest(if ok then msg else "FAIL "..msg)
