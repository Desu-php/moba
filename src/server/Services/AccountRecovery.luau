--!strict
-- One bounded sweep per lease, independent of PlayerAdded. The lease limits
-- traffic only. All writes remain safe if two owners overlap or an ACK is lost.
local Shared=game:GetService("ReplicatedStorage").Shared
local Profile=require(Shared.Game.AccountProfile)
local Store=require(script.Parent.AccountStore)
local Recovery={}
local interval=15
local running=false
local timer:thread?=nil
local blocked=false
local strikes,successes=0,0
local probeIssued,probeFinished,probeActive=0,0,0
local shard=(tonumber(game.JobId:sub(1,8),16) or 0)%256
local relayPage:MemoryStoreHashMapPages?=nil
local ticketPage:DataStoreKeyPages?=nil
local sweeping=false
local counters={probes=0,probeFailures=0,opened=0,restored=0,sweeps=0,errors=0,cleanupErrors=0,
	recovered=0,replayed=0,review=0,renewals=0,observed=0,oldestObserved=0}
local function fault()
	counters.errors+=1
	if counters.errors==1 or counters.errors%25==0 then warn("[Account] Recovery worker failed") end
end

function Recovery.metrics()
	return table.clone(counters)
end

function Recovery.available():boolean
	return not blocked
end

-- Time out an observation, never start unbounded calls. A late success from
-- before an outage cannot reopen starts. No player key is used for probes.
local function observe(serial:number,ok:boolean)
	if serial<=probeFinished or not running then return end
	probeFinished=serial
	if ok then
		strikes=0
		successes+=1
		if blocked and successes>=2 then
			blocked=false
			counters.restored+=1
			warn("[Account] Rewarded starts resumed")
		end
	else
		counters.probeFailures+=1
		successes=0
		strikes+=1
		if not blocked and strikes>=3 then
			blocked=true
			counters.opened+=1
			warn("[Account] Rewarded starts paused")
		end
	end
end

local function probe()
	if probeIssued>probeFinished then observe(probeIssued,false) end
	probeIssued+=1
	local serial=probeIssued
	if probeActive>=2 then
		observe(serial,false)
		return
	end
	probeActive+=1
	counters.probes+=1
	task.defer(function()
		local success=pcall(Store.probe,(shard+serial)%256)
		probeActive-=1
		observe(serial,success)
	end)
end

-- An expired receipt window cannot prove a credit. Leave evidence for review.
function Recovery.confirmed(data:Profile.Data,write:Profile.Batch):boolean
	for _,m in write.matches do
		if not data.receipts[m.id] and not data.retired[m.id] then
			counters.review+=1
			return false
		end
	end
	for slot,change in write.changes do
		if (data.stamps[slot] or 0)<change.at then return false end
	end
	return true
end

local function deliver(id:number,write:Profile.Batch,key:string?)
	for _,m in write.matches do
		counters.observed+=1
		counters.oldestObserved=math.max(counters.oldestObserved,os.time()-m.at)
	end
	-- Incorporate relay operations into the durable profile ledger and apply
	-- them atomically. There is no unindexed stage/commit gap on this path.
	local data,notices=Store.commit(id,write)
	for _,notice in notices do
		if notice.event=="Saved" then counters.recovered+=1 end
		if notice.event=="Duplicate" then counters.replayed+=1 end
	end
	if not Recovery.confirmed(data,write) then return end
	local cleared=if key then pcall(Store.remove,key) else pcall(Store.clear,id,write)
	if not cleared then counters.cleanupErrors+=1 end
end

type Active=(number)->boolean
local function relay(active:Active)
	local page=Store.listRelay(relayPage)
	relayPage=if page.IsFinished then nil else page
	for _,row in page:GetCurrentPage() do
		if not running then return end
		local ok=pcall(function()
			local id=assert(tonumber(row.key:match("^User_(%d+)$")))
			local raw=row.value
			local write=Profile.merge(nil,raw,id)
			if #write.matches==0 and not next(write.changes) then return end
			if not raw.renewed or raw.renewed+10800<=os.time() then
				if pcall(Store.renew,id) then counters.renewals+=1 else fault() end
			end
			if not active(id) then deliver(id,write,nil) end
		end)
		if not ok then fault() end
	end
end

local function tickets(active:Active)
	local page=Store.listTickets(ticketPage)
	ticketPage=if page.IsFinished then nil else page
	for _,row in page:GetCurrentPage() do
		if not running then return end
		local ok=pcall(function()
			local id,write=Store.ticket(row.KeyName)
			if id>0 and not active(id) then deliver(id,write,row.KeyName) end
		end)
		if not ok then fault() end
	end
end

local function sweep(active:Active)
	local ok,owner=pcall(Store.acquire)
	if ok and not owner then return end
	if ok then
		counters.sweeps+=1
		if not pcall(relay,active) then relayPage=nil;fault() end
	else
		-- Losing MemoryStore cannot hide permanent tickets. Limit each server's
		-- independent DataStore pass to one page per minute while leases fail.
		fault()
		if math.floor(os.clock()/interval)%4~=shard%4 then return end
	end
	if running and not pcall(tickets,active) then ticketPage=nil;fault() end
end

function Recovery.start(active:Active)
	if running or game:GetService("RunService"):IsStudio() then return end
	running=true
	local function tick()
		if not running then return end
		timer=task.delay(interval,tick)
		probe()
		if not sweeping then
			sweeping=true
			task.defer(function()
				sweep(active)
				sweeping=false
			end)
		end
	end
	timer=task.delay(interval,tick)
	probe()
end

function Recovery.stop()
	running=false
	if timer then task.cancel(timer);timer=nil end
	relayPage,ticketPage=nil,nil
end
return table.freeze(Recovery)
