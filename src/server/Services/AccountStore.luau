--!strict
-- Server-only persistence. Studio never obtains a live DataStore or MemoryStore.
local Storage=game:GetService("ReplicatedStorage")
local DataStores=game:GetService("DataStoreService")
local Studio=game:GetService("RunService"):IsStudio()
local Profile=require(Storage.Shared.Game.AccountProfile)
local Store={}
local db:DataStore?=nil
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
local function access(write:boolean,callback:()->any):any
	if requests>=maxConcurrent then
		for _=1,5 do
			task.wait(.05)
			if requests<maxConcurrent then break end
		end
		if requests>=maxConcurrent then error("Budget",0) end
	end
	checkBudget(write)
	requests+=1
	local ok,data=pcall(callback)
	requests-=1
	if not ok then error(data,0) end
	return data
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

-- Emergency secondary copy only. A relay ACK never completes a save, clears
-- a local delta or grants a reward. No snapshots or client data are trusted.
function Store.backup(id:number,write:Profile.Batch):number
	if Studio then return 0 end
	mailbox():UpdateAsync("User_"..id,function(old:any)
		return Profile.merge(old,write,id)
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
	local ids:{[string]:boolean}={}
	for _,r in delivered.matches do ids[r.id]=true end
	mailbox():UpdateAsync("User_"..id,function(old:any):any
		if not old then return nil end
		for _,r in old.matches do if not ids[r.id] then return nil end end
		for slot,c in old.changes do
			if not delivered.changes[slot] or delivered.changes[slot].at<c.at then return nil end
		end
		return {matches={},changes={}}
	end,1)
end

return table.freeze(Store)
