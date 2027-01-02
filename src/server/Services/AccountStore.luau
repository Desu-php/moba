--!strict
-- Server-only persistence. Studio never obtains a live DataStore or MemoryStore.
local Storage=game:GetService("ReplicatedStorage")
local DataStores=game:GetService("DataStoreService")
local Studio=game:GetService("RunService"):IsStudio()
local Profile=require(Storage.Shared.Game.AccountProfile)
local Store={}
local db:DataStore?=nil
local journal:DataStore?=nil
local relay:MemoryStoreHashMap?=nil
local studioData:{[number]:Profile.Data}={}
local relaySeconds=6*60*60
local maxConcurrent=8
local requests=0

local function database():DataStore
	local current=db or DataStores:GetDataStore("ShinobiProfiles")
	db=current
	return current
end

local function checkBudget(write:boolean)
	local types=Enum.DataStoreRequestType
	if DataStores:GetRequestBudgetForRequestType(types.StandardRead)<1
		or (write and DataStores:GetRequestBudgetForRequestType(types.StandardWrite)<1) then
		error("Budget",0)
	end
end

-- A 5v5 finish can briefly occupy all eight local slots despite spare API
-- budget. Yield in the existing worker, outside UpdateAsync. If a request
-- stalls, still hand off to the bounded retry and relay path promptly.
local function access(write:boolean,callback:()->any,kind:Enum.DataStoreRequestType?):any
	if requests>=maxConcurrent then
		-- Foreground tickets can queue behind four operations per winner,
		-- including cleanup. Give that burst two more scheduler slices.
		for _=1,if kind==Enum.DataStoreRequestType.StandardWrite then 7 else 5 do
			task.wait(.05)
			if requests<maxConcurrent then break end
		end
		if requests>=maxConcurrent then error("Budget",0) end
	end
	if kind then
		if DataStores:GetRequestBudgetForRequestType(kind)<1 then error("Budget",0) end
	else
		checkBudget(write)
	end
	requests+=1
	local ok,data=pcall(callback)
	requests-=1
	if not ok then error(data,0) end
	return data
end

-- This is a listable journal of operations, not a second profile. A fresh
-- immutable key binds registration and payload in ONE write. No user index
-- update, destructive pop or profile scan is needed after a process crash.
local function outbox():DataStore
	assert(not Studio)
	local current=journal or DataStores:GetDataStore("ShinobiMatchJournal")
	journal=current
	return current
end

function Store.prepare(id:number,write:Profile.Batch):string
	local token=game:GetService("HttpService"):GenerateGUID(false):gsub("-",""):sub(1,26)
	local key="User_"..id.."_"..token
	local record={version=1,owner=id,created=os.time(),batch=Profile.merge(nil,write,id)}
	access(true,function()
		return outbox():SetAsync(key,record,{id})
	end,Enum.DataStoreRequestType.StandardWrite)
	return key
end

function Store.remove(key:string)
	-- No future operation reuses this key, even after a lost SetAsync ACK.
	access(false,function() return outbox():RemoveAsync(key) end,Enum.DataStoreRequestType.StandardRemove)
end

function Store.ticket(key:string):(number,Profile.Batch)
	local raw=access(false,function()
		local options=Instance.new("DataStoreGetOptions")
		options.UseCache=false
		return outbox():GetAsync(key,options)
	end)
	if raw==nil then return 0,{matches={},changes={}} end
	local id=tonumber(key:match("^User_(%d+)_"))
	assert(id and raw.version==1 and raw.owner==id and raw.batch,"Unknown recovery ticket")
	return id,Profile.merge(raw.batch,nil,id)
end

function Store.listTickets(page:DataStoreKeyPages?):DataStoreKeyPages
	return access(false,function()
		if page then page:AdvanceToNextPageAsync();return page end
		return outbox():ListKeysAsync("User_",4,nil,true)
	end,Enum.DataStoreRequestType.StandardList)
end

function Store.probe(shard:number)
	-- Independent of a particular user's schema or an individual hot key.
	access(true,function() return database():SetAsync("Health_"..shard,os.time()) end)
end

local function update(id:number,transform:(any)->Profile.Data):Profile.Data
	if Studio then
		local data=transform(studioData[id])
		studioData[id]=data
		return data
	end
	local result=access(true,function()
		local updated=database():UpdateAsync("User_"..id,function(current:any,info:DataStoreKeyInfo?)
			return transform(current),{id},if info then info:GetMetadata() else {}
		end)
		return updated
	end)
	assert(result~=nil,"Profile transaction cancelled")
	return result
end

function Store.load(id:number):(Profile.Data,boolean)
	local raw:any=nil
	if Studio then
		raw=studioData[id]
	else
		raw=access(false,function()
			local options=Instance.new("DataStoreGetOptions")
			options.UseCache=false
			return database():GetAsync("User_"..id,options)
		end)
	end
	if raw~=nil then return Profile.migrate(raw),false end
	-- Only a successful uncached nil read is allowed to take this path. Bind
	-- the first visit atomically, including accounts with no completed matches.
	local fresh=false
	local data=update(id,function(current:any)
		fresh=current==nil
		return Profile.migrate(current)
	end)
	return data,fresh
end

function Store.stage(id:number,write:Profile.Batch)
	update(id,function(current:any)
		return Profile.stage(current,write,id)
	end)
end

function Store.commit(id:number,write:Profile.Batch):(Profile.Data,{Profile.Notice})
	local notices:{Profile.Notice}={}
	local data=update(id,function(current:any)
		-- UpdateAsync can invoke this callback repeatedly after a conflict.
		-- Only return notices belonging to its final confirmed transform.
		table.clear(notices)
		return Profile.commit(current,write,id,notices)
	end)
	return data,notices
end

local function mailbox():MemoryStoreHashMap
	assert(not Studio)
	local current=relay or game:GetService("MemoryStoreService"):GetHashMap("ShinobiProfileRelay/v1")
	relay=current
	return current
end

function Store.acquire():boolean
	local lease=game:GetService("MemoryStoreService"):GetHashMap("ShinobiProfileSweep/v1")
	local owner=lease:UpdateAsync("owner",function(old:any)
		if old and old~=game.JobId then return nil end
		return game.JobId
	end,40)
	return owner==game.JobId
end

function Store.listRelay(page:MemoryStoreHashMapPages?):MemoryStoreHashMapPages
	if page then page:AdvanceToNextPageAsync();return page end
	return mailbox():ListItemsAsync(4)
end

function Store.renew(id:number)
	-- Renew only the current value. A stale page must not resurrect mail
	-- deleted by a successful writer, or roll back a more recent edit.
	mailbox():UpdateAsync("User_"..id,function(old:any):any
		if not old or (#old.matches==0 and not next(old.changes)) then return nil end
		if old.renewed and old.renewed+relaySeconds/2>os.time() then return nil end
		local nextValue:any=Profile.merge(old,nil,id)
		nextValue.renewed=os.time()
		return nextValue
	end,relaySeconds)
end

-- Emergency secondary copy only. A relay ACK never completes a save, clears
-- a local delta or grants a reward. No snapshots or client data are trusted.
function Store.backup(id:number,write:Profile.Batch):number
	if Studio then return 0 end
	mailbox():UpdateAsync("User_"..id,function(old:any)
		local value:any=Profile.merge(old,write,id)
		value.renewed=os.time()
		return value
	end,relaySeconds)
	return relaySeconds/2
end

function Store.recover(id:number):Profile.Batch?
	if Studio then return nil end
	local raw=mailbox():GetAsync("User_"..id)
	if raw and (#raw.matches>0 or next(raw.changes)) then
		return Profile.merge(raw,nil,id)
	end
	return nil
end

function Store.clear(id:number,delivered:Profile.Batch)
	if Studio then return end
	-- Compare-and-clear. Never shorten another server's TTL or erase later
	-- changes. Leftover receipts are safe to replay.
	local ids:{[string]:number}={}
	for _,r in delivered.matches do ids[r.id]=r.at end
	mailbox():UpdateAsync("User_"..id,function(old:any):any
		if not old then return nil end
		for _,r in old.matches do if ids[r.id]~=r.at then return nil end end
		for slot,c in old.changes do
			if not delivered.changes[slot] or delivered.changes[slot].at<c.at then return nil end
		end
		return {matches={},changes={}}
	end,1)
end

return table.freeze(Store)
