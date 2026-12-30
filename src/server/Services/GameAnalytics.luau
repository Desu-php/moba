--!strict
-- One server gateway. Gameplay never depends on delivery to Creator Dashboard.
local Players = game:GetService("Players")
local Run = game:GetService("RunService")
local Http = game:GetService("HttpService")
local Replicated = game:GetService("ReplicatedStorage")
local Core = require(script.Parent.AnalyticsCore)
local Combat = require(script.Parent.CombatMetrics)
local Heroes = require(Replicated.Shared.Config.HeroConfig).Heroes
local studio = Run:IsStudio()
local api = if not studio and game.PlaceId~=0 then game:GetService("AnalyticsService") else nil
local history:{any} = {}
local sessions:{[Player]:any} = {}
local reserved:{[number]:any} = {}
-- Only one combat epoch can run on a server. Use one present participant
-- for server-wide counters, even if the original participant has left.
local activeRound:number?=nil
local roundStarted=false
local started=false
local online=0
local limiter=Core.limiter()
local function now():number return workspace:GetServerTimeNow() end
local function sink(p:Player,e:any)
	if not api then
		if #history==512 then table.remove(history,1) end
		table.insert(history,e)
		return
	end
	local keys=Enum.AnalyticsCustomFieldKeys
	local fields={
		[keys.CustomField01.Name]=e.fields[1], [keys.CustomField02.Name]=e.fields[2],
		[keys.CustomField03.Name]=e.fields[3],
	}
	if e.kind=="Custom" then
		api:LogCustomEvent(p,e.name,e.value,fields)
	elseif e.kind=="Economy" then
		local flow=Enum.AnalyticsEconomyFlowType
		local tx=Enum.AnalyticsEconomyTransactionType
		api:LogEconomyEvent(p,if e.spent then flow.Sink else flow.Source,e.name,e.value,e.balance,
			if e.spent then tx.Shop.Name else tx.Gameplay.Name,if e.spent then "Seal" else "Round",fields)
	elseif e.name=="Onboarding" then
		api:LogOnboardingFunnelStepEvent(p,e.step,e.label,fields)
	else
		api:LogFunnelStepEvent(p,e.name,e.id,e.step,e.label,fields)
	end
end
local log=Core.new(game.PlaceVersion,sink,function(priority)
	return limiter(os.clock(),online,priority)
end,Combat.names)
local Analytics={}
local function guarded(fn:any,...:any):any
	local ok,result=pcall(fn,...)
	if not ok then
		log.errors+=1
		if log.errors==1 then warn("[Analytics] Instrumentation failed") end
		return nil
	end
	return result
end
local function hero(p:Player):string
	local id=p:GetAttribute("HeroId")
	return if type(id)=="string" and Heroes[id] then id else "Other"
end
local function step(p:Player,s:any,index:number)
	Core.advance(s,index,function(i) log.funnel(p,s,"Onboarding",i,nil,nil) end)
end
-- Funnel segments are fixed by the first event. When the profile arrives
-- before the client, hold first-visit steps until the device is known.
local function identify(p:Player,s:any)
	if s.pendingIdentity then
		s.pendingIdentity=nil
		Core.identify(s,true,function(i) log.funnel(p,s,"Onboarding",i,nil,nil) end)
	end
end
local function attach(p:Player)
	if sessions[p] then return end
	local join=p:GetJoinData()
	local data:any=join.TeleportData
	local internal=join.SourceGameId==game.GameId and join.SourcePlaceId==game.PlaceId and type(data)=="table"
	local raw=if internal and type(data.traces)=="table" then data.traces[tostring(p.UserId)] else nil
	local s=Core.open(Http:GenerateGUID(false),now(),raw)
	sessions[p]=s
	online+=1
	if s.route then
		log.funnel(p,s,"Transfer",2,data.ticket,s.route)
		if s.route=="Return" then s.format="Village" end
	elseif not internal then
		step(p,s,1)
		step(p,s,2)
	end
end

local function departure(p:Player)
	local s=sessions[p]
	if not s then return end
	identify(p,s)
	sessions[p]=nil
	online=math.max(0,online-1)
	if s.sending then return end
	if s.battles==0 and s.firstVillage then
		log.custom(p,s,"NoBattle",1,if s.search then "Waiting" elseif s.draft then "Draft" else "Village",true)
	end
	if s.search then
		log.custom(p,s,"SearchEnd",1,"Left",true)
		log.custom(p,s,"QueueSeconds",now()-s.search,"Left")
	end
	if s.live or s.draft then
		log.custom(p,s,"Departure",1,if s.live then "Battle" else "Draft",true)
		if s.lesson and s.lesson<6 then log.custom(p,s,"Lesson",1,"Exit"..s.lesson) end
		if s.live and Combat.died(p.UserId) then log.custom(p,s,"AfterDeath",1,s.hero,true) end
		-- No Player, Character or callback references live on this record.
		reserved[p.UserId]=s
	end
end

local function transport(group:{Player}, data:any)
	local traces:{[string]:any}={}
	local route=if data.match then "Rejoin" elseif data.mode then "Match" elseif data.partyVillage then "Party" else "Return"
	for _,p in group do
		local s=sessions[p]
		if not s then continue end
		identify(p,s)
		s.sending=route
		log.funnel(p,s,"Transfer",1,data.ticket,route)
		traces[tostring(p.UserId)]=Core.pack(s,route)
	end
	return traces
end

function Analytics.pack(group:{Player},data:any):any
	return guarded(transport,group,data)
end

local function profile(p:Player,s:any,key:string,a:any)
	if key=="Loaded" then
		if a.new and s.new==nil and not s.deviceSet and not s.ready then
			s.pendingIdentity=true
		else
			Core.identify(s,a.new,function(i) log.funnel(p,s,"Onboarding",i,nil,nil) end)
		end
		if a.games>0 then s.pvp=true end
		if a.trained then s.pastTraining=true end
	elseif key=="Failure" then
		if a.attempt==1 or a.attempt==3 or a.attempt==10 or a.attempt%25==0 then
			log.custom(p,s,"Storage",1,a.stage,true)
		end
	elseif key=="Cosmetic" then
		if a.spent>0 then log.coins(p,s,a.spent,a.balance,true) end
	elseif key=="Saved" or key=="Duplicate" or key=="Queued" then
		if not Core.once(s,key..a.id) then return end
		log.custom(p,s,"Save",1,key,true)
		if key~="Saved" or not Core.once(s,"credit"..a.id) then return end
		local b,c=a.before,a.after
		local label=if Heroes[a.hero] then a.hero else "Other"
		log.custom(p,s,"Reward",1,label,true)
		if c.coins>b.coins then log.coins(p,s,c.coins-b.coins,c.coins,false) end
		for k,v in {XP=c.xp-b.xp,Level=c.level-b.level,Rank=c.rank-b.rank,Daily=a.daily,
			Achievement=a.achievements,Cosmetic=a.cosmetics,["Mastery-"..label]=c.mastery-b.mastery} do
			if v>0 then log.custom(p,s,"Progress",v,k) end
		end
	end
end

local function endRound(p:Player,s:any,reason:string)
	if activeRound and activeRound==s.round and roundStarted then
		activeRound=nil
		log.custom(p,s,"RoundEnd",1,reason,true)
	end
end
local function observe(p:Player,key:string,a:any)
	local s=sessions[p]
	if not s then return end
	if key=="Queue" or key=="Draft" then identify(p,s) end
	if key=="Queue" then
		local format=Core.format(a.mode,a.size,a.bots)
		if format=="Village" then return end
		if s.search and s.format==format then return end
		s.format,s.search=format,now()
		if s.battles==0 and not s.firstVillage then s.firstVillage=now() end
		if a.source then log.custom(p,s,"SearchSource",1,a.source) end
		if p.PartyId~="" then log.custom(p,s,"PartySearch",1,"Start") end
		step(p,s,4)
		step(p,s,5)
		local side=if a.side=="Blue" then "Blue" elseif a.side=="Red" then "Red" else "Free"
		log.custom(p,s,"Search",1,(if p.PartyId=="" then "Solo-" else "Party-")..side,true)
	elseif key=="Matched" or key=="Cancel" or key=="Switch" then
		if not s.search then return end
		if key=="Matched" then step(p,s,6) end
		local outcome=if key=="Switch" then a else key
		log.custom(p,s,"SearchEnd",1,outcome,true)
		if p.PartyId~="" then log.custom(p,s,"PartySearch",1,outcome) end
		if key=="Matched" and a and Core.format(a.mode,a.size,a.bots)~="Village" then
			s.format=Core.format(a.mode,a.size,a.bots)
		end
		log.custom(p,s,"QueueSeconds",now()-s.search,outcome)
		s.search=nil
	elseif key=="Memory" then
		if (s.memoryAt or 0)<=now() then
			s.memoryAt=now()+15
			log.custom(p,s,"Storage",1,a,true)
		end
	elseif key=="TransferFailed" then
		if s.sending then log.custom(p,s,"TransferError",1,s.sending,true) end
		s.sending=nil
	elseif key=="ReturnAttempt" then
		log.custom(p,s,"ReturnAttempt",1,nil,true)
	elseif key=="ReturnOutcome" then
		if a=="Restored" and reserved[p.UserId] then
			local old=reserved[p.UserId]
			reserved[p.UserId]=nil
			old.device=s.device
			sessions[p]=old
			s=old
		end
		log.custom(p,s,"ReturnOutcome",1,a,true)
	elseif key=="Draft" then
		if s.round==a.round then return end
		s.round,s.draft,s.finished,s.chosen,s.lesson,s.viewed,s.voted=a.round,true,false,nil,nil,nil,nil
		s.live,s.bots,s.format=false,a.bots,Core.format(a.mode,a.size,a.bots)
		s.hero,s.heroReady=nil,nil
		step(p,s,7)
		if a.bots then
			log.custom(p,s,"Training",1,"Start")
			if not s.trained and not s.pvp then
				s.trained=true
				log.funnel(p,s,"TrainingToPvP",1,s.id,nil)
			end
		end
	elseif key=="Chosen" and s.draft and not s.chosen then
		s.chosen,s.hero=now(),hero(p)
		step(p,s,8)
		log.custom(p,s,"Pick",1,s.hero)
	elseif key=="Spawn" and s.chosen and not s.heroReady then
		s.heroReady=true
		log.custom(p,s,"HeroSeconds",now()-s.chosen,s.hero)
	elseif key=="Battle" and not s.live then
		s.live,s.draft,s.hero=true,false,hero(p)
		step(p,s,9)
		if s.battles==0 and s.firstVillage then
			log.custom(p,s,"FirstBattleSeconds",now()-s.firstVillage,nil,true)
		elseif s.battles==1 and s.previousEnd then
			log.custom(p,s,"NextBattleSeconds",now()-s.previousEnd,nil,true)
		end
		if s.battles<3 then
			s.battles+=1
			log.funnel(p,s,"Battles",s.battles,s.id,nil)
		end
		if not s.bots and not s.pvp then
			s.pvp=true
			log.custom(p,s,"FirstPvP",1,if s.trained or s.pastTraining then "Trained" else "Direct")
			if s.trained then log.funnel(p,s,"TrainingToPvP",2,s.id,nil) end
		end
		if activeRound and activeRound==s.round and not roundStarted then
			roundStarted=true
			log.custom(p,s,"RoundStart",1,"World",true)
		end
		log.custom(p,s,"MatchStart",1,s.hero,true)
	elseif key=="Finish" then
		if s.finished or (not s.draft and not s.live) then return end
		endRound(p,s,a.reason)
		s.finished,s.draft,s.live=true,false,false
		local completed=a.reason=="Time" or a.reason=="Throne" or a.reason=="Forfeit"
		s.completed=completed
		log.custom(p,s,"MatchEnd",1,a.reason,true)
		if s.bots then
			log.custom(p,s,"Training",1,if completed then "Completed" else "Exit",true)
			if s.lesson and s.lesson<6 then log.custom(p,s,"Lesson",1,"Exit"..s.lesson) end
		end
		if not completed then return end
		if s.battles==1 then s.previousEnd=now() end
		step(p,s,10)
		log.custom(p,s,"MatchSeconds",a.seconds,a.reason)
		local row=a.row
		if not row then return end
		local win=if row:GetAttribute("Won") then 1 else 0
		log.custom(p,s,"Win",win,s.hero,true)
		local side=row:GetAttribute("TeamId")
		if side=="Blue" or side=="Red" then log.custom(p,s,"SideWin",win,side) end
		for _,stat in {"Kills","Deaths","Assists","Damage"} do
			log.custom(p,s,stat,row:GetAttribute(stat) :: number,s.hero)
		end
	elseif key=="Voted" and s.finished and not s.voted then
		s.voted=true
		log.custom(p,s,"Replay",1,nil,true)
	elseif key=="Aborted" then
		endRound(p,s,a)
		log.custom(p,s,"MatchEnd",1,a,true)
		s.draft,s.live,s.finished=false,false,true
	else
		profile(p,s,key,a)
	end
end

function Analytics.event(p:Player,key:string,a:any?)
	guarded(observe,p,key,a)
end

local function client(p:Player,kind:any,value:any,epoch:any)
	local s=sessions[p]
	if not s or not Core.accept(s,now()) then return end
	if kind=="Device" and not s.deviceSet then
		s.device,s.deviceSet=Core.device(value),true
		identify(p,s)
	elseif kind=="Village" and p:GetAttribute("InVillage") and not s.ready then
		s.ready=true
		if s.battles==0 and not s.firstVillage then s.firstVillage=now() end
		identify(p,s)
		step(p,s,3)
		log.custom(p,s,"LoadSeconds",now()-s.arrival,nil)
	elseif kind=="Results" and s.finished and s.completed and not s.viewed and epoch==s.round then
		s.viewed=true
		step(p,s,11)
		log.custom(p,s,"ResultsViewed",1,s.hero,true)
	elseif kind=="Lesson" and s.live and s.bots and epoch==s.round then
		if value=="Skipped" and s.lesson and s.lesson<6 then
			s.lesson=6
			log.custom(p,s,"Lesson",1,"Skipped")
		elseif type(value)=="number" and value%1==0 and value>=0 and value<=5 and value>(s.lesson or -1) then
			for i=(s.lesson or -1)+1,value do log.custom(p,s,"Lesson",1,if i==0 then "Start" else "Done"..i) end
			s.lesson=if value==5 then 6 else value
		end
	elseif kind=="Health" and (s.nextHealth or 0)<=now() and type(value)=="table" then
		s.nextHealth=now()+55
		if type(value[1])=="number" and value[1]>0 and value[1]<=100 then log.custom(p,s,"SlowFrames",value[1],nil) end
		if type(value[2])=="number" and value[2]>0 and value[2]%1==0 and value[2]<=1000 then log.custom(p,s,"AssetErrors",value[2],nil) end
		log.custom(p,s,"NetworkMs",p:GetNetworkPing()*1000,nil)
	end
end

local function summary(user:number,name:string,value:number,dimension:string?)
	local p=Players:GetPlayerByUserId(user)
	local s=if p then sessions[p] else nil
	if not p or not s or not Combat.valid(name,dimension) then return end
	if name=="FirstAction" and not s.action then
		s.action=true
		log.custom(p,s,"FightDelay",now()-s.origin,s.hero,true)
	end
	local detail=dimension or s.hero
	if name=="GuardsDown" or name=="TowersDown" or name=="FirstTower" or name=="ThroneTime" then
		detail="World"
	elseif dimension and (name=="ItemBuy" or name=="FirstBuy" or name=="Loot" or name=="CastRejected"
		or name=="LootSwap" or name=="Casts" or name=="CastFailed") then
		detail=(s.hero or "Other").."_"..dimension
	end
	log.custom(p,s,name,value,detail,name=="FirstDeath" or name=="FirstAction")
end
function Analytics.begin(epoch:number,mode:string,startedAt:number)
	if mode=="Arena" or mode=="SingleLane" then
		activeRound,roundStarted=epoch,false
		guarded(Combat.begin,epoch,mode,startedAt,function(...:any) guarded(summary,...) end)
	end
end
function Analytics.finish(epoch:number,participant:number?)
	guarded(Combat.finish,epoch,participant)
end
function Analytics.reset()
	activeRound,roundStarted=nil,false
	table.clear(reserved)
	guarded(Combat.clear)
end
function Analytics.inspect():any
	if not studio then return nil end
	return {events=table.clone(history),sent=log.sent,dropped=log.dropped,errors=log.errors,online=online}
end
function Analytics.start()
	if started then return end
	started=true
	Players.PlayerAdded:Connect(function(p) guarded(attach,p) end)
	Players.PlayerRemoving:Connect(function(p) guarded(departure,p) end)
	for _,p in Players:GetPlayers() do guarded(attach,p) end
	local remote=Instance.new("RemoteEvent")
	remote.Name="ClientDiagnostics"
	remote.OnServerEvent:Connect(function(...:any) guarded(client,...) end)
	remote.Parent=Replicated
	game:BindToClose(function()
		for p,s in sessions do
			if s.live or s.draft then Analytics.event(p,"Aborted","Shutdown") end
		end
	end)
	task.spawn(function()
		while started do
			task.wait(90)
			guarded(Combat.flush)
			script:SetAttribute("Failed",log.errors)
			script:SetAttribute("Dropped",log.dropped)
		end
	end)
end
return Analytics
