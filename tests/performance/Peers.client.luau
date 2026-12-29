--!nonstrict
local start=os.clock()
assert(game:GetService("RunService"):IsStudio())
local R=game.ReplicatedStorage
local remote=assert(R:WaitForChild("PerfPeers",90))
local measure,_,finish=require(R:WaitForChild("PerfWindow"))(script)
remote.OnClientEvent:Connect(function(name)
	if name=="done" then
		finish()
		remote:FireServer("result",script:GetAttributes())
	else
		measure(name)
	end
end)
if not game:IsLoaded() then game.Loaded:Wait() end
script:SetAttribute("boot",math.round((os.clock()-start)*1000))
remote:FireServer("ready")
