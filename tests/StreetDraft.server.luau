--!strict
-- Local StudioTestService scenario for a full 3v3 street draft.
local test = game:GetService("StudioTestService")
if not game:GetService("RunService"):IsStudio() or test:GetTestArgs() ~= "Road3v3" then return end
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local cfg = require(RS.Shared.Config.VillageLobby)
local function waitFor(name:string, ready:()->boolean)
	local deadline = os.clock()+85
	repeat
		if ready() then return end
		task.wait(.1)
	until os.clock() > deadline
	error("Timed out at "..name)
end
local function run()
	local state = RS:WaitForChild("SurvivalState")
	local lobby = state:WaitForChild("HostLobby")
	waitFor("all 6 avatars",function()
		local players = Players:GetPlayers()
		if #players ~= 6 then return false end
		for _,p in players do
			if not p.Character or not p:GetAttribute("HeroSpawnReady") or not p:GetAttribute("InVillage") then return false end
		end
		return true
	end)
	local players = Players:GetPlayers()
	local order = {6,2,4,5,3,1}
	for i,padIndex in order do
		local player = players[i]
		local id = "SingleLane6_"..padIndex
		local pad = assert(cfg.Pads[id])
		assert(player.Character):PivotTo(CFrame.new(cfg.Origin + pad.Offset + Vector3.new(0,4,0)))
		if i < 6 then
			waitFor(id,function() return player:GetAttribute("QueueCount")==i end)
			assert(player:GetAttribute("QueueSide")==pad.Side and lobby:GetAttribute(id)==player.UserId)
			assert(not lobby:GetAttribute("Started"))
			print("[Road3v3] waiting", i, id, pad.Side)
		end
	end
	waitFor("draft",function() return state:GetAttribute("Phase")=="SelectingHeroes" end)
	for i,idx in order do
		local p = players[i]
		local expected = if i<=3 then "Red" else "Blue"
		assert(p:GetAttribute("TeamId")==expected and not p:GetAttribute("InVillage"))
		assert(not p:GetAttribute("QueuePad") and not lobby:GetAttribute("SingleLane6_"..idx))
	end
	assert(lobby:GetAttribute("Started") and lobby:GetAttribute("Mode")=="SingleLane")
	return "PASS 3v3: red first, no partial start, all six sides correct, all circles released"
end
local ok,result = pcall(run)
print("[Road3v3]",ok,result)
test:EndTest(if ok then result else "FAIL "..tostring(result))
