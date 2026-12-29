--!strict
-- Isolated fixture in build/VillageTraining.rbxlx. A single Play run checks both bot modes.
if not game:GetService("RunService"):IsStudio() then return end
local RS = game:GetService("ReplicatedStorage")
local S = game:GetService("ServerScriptService").Server.Services
local Config = require(RS.Shared.Config.VillageLobby)
local function waitFor(description: string, check: ()->any, timeout: number?)
	local limit=os.clock()+(timeout or 30)
	repeat
		if check() then print("[VillageTraining] PASS "..description) return end
		task.wait(.1)
	until os.clock()>limit
	error("Timeout: "..description)
end
local function test()
	local state=RS:WaitForChild("SurvivalState",40)
	assert(state)
	local heroes=require(S.HeroService)
	local teams=require(S.TeamService)
	local p=game.Players:GetPlayers()[1] or game.Players.PlayerAdded:Wait()
	local function visitor()
		return p.Character and p.Character:GetAttribute("VillageVisitor") and p:GetAttribute("InVillage") and teams.IsSpawnReady(p)
	end
	local function enter(pad: string)
		local position=Config.Origin+Config.Pads[pad].Offset+Vector3.new(0,4,0)
		assert(p.Character):PivotTo(CFrame.new(position))
	end
	local function fight(mode:string, n:number)
		enter(mode.."Training")
		waitFor("draft "..mode,function() return state:GetAttribute("Phase")=="SelectingHeroes" end)
		assert(teams.MatchMode()==mode and workspace:GetAttribute("TrainingSize")==n+1)
		assert(heroes.TrySelect(p,"Neji"))
		waitFor("bots spawn "..mode,function()
			local bots=workspace:FindFirstChild("TrainingBots")
			return state:GetAttribute("Phase")=="InProgress" and bots and #bots:GetChildren()==n
		end)
		local bots=workspace.TrainingBots
		local targets=bots:GetChildren()
		for _, m in targets do
			assert(m:GetAttribute("TrainingBotId") and m:FindFirstChildOfClass("Humanoid"))
			assert(teams.IsEnemy(assert(p.Character),m :: Model))
		end
		local target=targets[1] :: Model
		local first=target:GetPivot().Position
		waitFor("bot moves "..mode,function() return (target:GetPivot().Position-first).Magnitude>3 end,12)
		if mode=="Arena" then
			local board=game:GetService("HttpService"):JSONDecode(state:GetAttribute("Standings"))
			assert(#board==4)
			task.wait(2.3)
			local hit=require(S.DamageService).Apply(assert(p.Character),target.Humanoid,100000,"Pure")
			assert(hit>0,"bot invulnerable")
			waitFor("bot respawns",function() return not target.Parent and #bots:GetChildren()==3 end,18)
		end
	end
	waitFor("visitor",visitor,50)
	task.wait(4)
	enter("SingleLane10_10")
	waitFor("search and lock",function()
		return p:GetAttribute("QueueStatus")=="Searching" and p:GetAttribute("QueueSize")==10
			and p:GetAttribute("QueuePad")=="SingleLane10_10" and p:GetAttribute("QueueSide")=="Red"
			and p.Character.HumanoidRootPart.Anchored
	end)
	waitFor("leave and unlock",function()
		return not p:GetAttribute("QueueStatus") and not p:GetAttribute("QueueSide") and not p:GetAttribute("QueuePad")
			and not p.Character.HumanoidRootPart.Anchored
	end)
	fight("Arena",3)
	waitFor("end of arena",function() return state:GetAttribute("Phase")=="Finished" end,40)
	waitFor("return to village",visitor,45)
	assert(not workspace:FindFirstChild("TrainingBots"))
	fight("SingleLane",1)
	task.wait(5)
	return "all checks complete"
end
local ok, result = xpcall(test,debug.traceback)
local summary = (if ok then "PASS " else "FAIL ")..tostring(result)
print("[VillageTraining] "..summary)
workspace:SetAttribute("TrainingQA", summary)
local t=game:GetService("StudioTestService")
if t:GetTestArgs()=="TrainingQA" then t:EndTest(summary) end
