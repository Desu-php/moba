--!strict
-- Server Script in a fresh solo Classic match. Run separately from Tiers.
assert(game:GetService("RunService"):IsStudio())
local S = game.ServerScriptService.Server.Services
local Towers = require(S.TowerService)
local Match = require(S.MatchService)
local state = assert(Match.GetState())
assert(state.phase=="InProgress" and #game:GetService("Players"):GetPlayers()==1)
local oldWave = state.nextWaveAt
local models: {Model} = {}
local shots, impacts, peak = 0,0,0
local active: {[Model]: boolean} = {}
local connection = Towers.Event.Event:Connect(function(kind, tower)
	if kind=="Shot" then
		shots+=1
		active[tower]=true
	elseif kind=="Impact" then
		impacts+=1
	end
end)

local ok,err = xpcall(function()
	state.nextWaveAt = workspace:GetServerTimeNow()+60
	for model,tower in Towers.GetAll() do
		local red = tower.structure.teamId=="Red"
		for i=1,6 do
			local actor = Instance.new("Model")
			table.insert(models,actor)
			actor.Name="TowerLoad"
			actor:SetAttribute("EntityKind","Minion")
			actor:SetAttribute("TeamId",if red then "Blue" else "Red")
			actor:SetAttribute("RoundId",state.roundId)
			actor:SetAttribute("MinionType","Melee")
			actor:SetAttribute("Lane",tower.structure.lane)
			local root = Instance.new("Part")
			root.Name="HumanoidRootPart"
			root.CanQuery,root.CanCollide,root.Anchored=false,false,true
			root.Position=tower.structure.root.Position+Vector3.new(if red then -7 else 7,0,(i-3)*1.5)
			root.Parent=actor
			local hp=Instance.new("Humanoid")
			hp.RequiresNeck=false
			hp.MaxHealth,hp.Health=10000,10000
			hp.Parent=actor
			actor.PrimaryPart,actor.Parent=root,workspace
		end
	end
	assert(#models==108,"Requires Classic")
	local start=workspace:GetServerTimeNow()
	repeat
		task.wait(.05)
		local n=0
		for _,tower in Towers.GetAll() do n+=#tower.flights end
		peak=math.max(peak,n)
	until workspace:GetServerTimeNow()-start >= 10
	local count=0
	for _ in active do count+=1 end
	script:SetAttribute("Active",count)
	script:SetAttribute("Peak",peak)
	script:SetAttribute("Shots",shots)
	script:SetAttribute("Impacts",impacts)
	assert(count==18 and impacts>=18 and impacts<=shots and peak<=18*5)
	return nil
end,function(message) return debug.traceback(tostring(message)) end)
connection:Disconnect()
for _,actor in models do actor:Destroy() end
state.nextWaveAt=oldWave
task.wait(.4)
for _,tower in Towers.GetAll() do assert(#tower.flights==0,"flight after cleanup") end
script:SetAttribute("Completed",ok)
if not ok then script:SetAttribute("Error",tostring(err));error(err) end
