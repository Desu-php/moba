--!nonstrict
-- Observe only the real HeroAbility transport. No synthetic substitute cast
-- packets: the Neji visual timestamp travels back as the correlation key.
local start=os.clock()
assert(game:GetService("RunService"):IsStudio())
local R=game.ReplicatedStorage
local player=game.Players.LocalPlayer
local remote=assert(R:WaitForChild("Load06Peers",90))
local ability=assert(R:WaitForChild("HeroAbility",90))
local measure,_,finish=require(R:WaitForChild("PerfWindow"))(script)
local owner,target,epoch
local seen,replies={},{}
local row={visual=0,dupes=0,order=0,wrongRound=0,starts=0,stops=0,replyDupes=0,badCD=0,hits=0,damage=0}
local newest=0
local listener=ability.OnClientEvent:Connect(function(msg)
	if not owner then return end
	if msg.kind=="Neji" and msg.id=="NejiSpin" then
		if msg.roundId~=epoch then row.wrongRound+=1;return end
		local stamp=msg.at
		if seen[stamp] then row.dupes+=1;return end
		seen[stamp]=true
		if stamp<newest then row.order+=1 end
		newest=math.max(stamp,newest)
		row.visual+=1
		remote:FireServer("ack",stamp)
	elseif player==owner and msg.kind=="Result" and msg.requestId>=80000 and msg.accepted then
		local id=msg.requestId
		if replies[id] then row.replyDupes+=1;return end
		replies[id]=true
		if msg.roundId~=epoch then row.wrongRound+=1 end
		if id%4==0 then row.starts+=1
		elseif id%4==1 then
			row.stops+=1
			if not msg.ready or (msg.ready.NejiSpin or 0)<=0 then row.badCD+=1 end
		end
	elseif player==owner and msg.kind=="DamageFeedback" and msg.source==owner.Character and msg.target==target.Character then
		row.hits+=1
		row.damage+=msg.amount
	end
end)
remote.OnClientEvent:Connect(function(name,a,b,c)
	if name=="track" then
		owner,target,epoch=a,b,c
		remote:FireServer("tracking")
	elseif name=="done" then
		listener:Disconnect()
		finish()
		local windows={}
		for k,v in script:GetAttributes() do
			if type(v)=="string" then windows[k]=game.HttpService:JSONDecode(v) end
		end
		row.windows=windows
		row.slot=if player==owner then "caster" elseif player==target then "target" else "observer"
		remote:FireServer("result",row)
	else
		measure(name)
	end
end)
if not game:IsLoaded() then game.Loaded:Wait() end
row.boot=math.round((os.clock()-start)*1000)
remote:FireServer("ready")
