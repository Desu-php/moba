--!strict
local Players = game:GetService("Players")
local Http = game:GetService("HttpService")
local Arena = require(script.Parent.ArenaService)
local Teams = require(script.Parent.TeamService)
local Bots = require(script.Parent.TrainingBots)
local Progression = require(script.Parent.HeroProgressionService)
local Economy = require(script.Parent.EconomyService)
local Contribution = require(script.Parent.RoundContributionService)
local ArenaRules = require(game.ReplicatedStorage.Shared.Game.ArenaRules)
local Results = {}
local damage: {[number]: number} = {}
local fought = false

function Results.record(attacker: Model, target: Model, dealt: number, epoch: number?, damageKind: string?)
	local state = Teams.GetState()
	if not state or state.phase ~= "InProgress" or epoch ~= state.roundId or dealt <= 0 then return end
	local player = Players:GetPlayerFromCharacter(attacker)
	local id = if player then player.UserId else attacker:GetAttribute("TrainingBotId") or attacker:GetAttribute("SummonOwner")
	if typeof(id) ~= "number" then return end
	local kind = target:GetAttribute("EntityKind")
	if kind == "Hero" then damage[id] = (damage[id] or 0) + dealt end
	if kind == "Hero" or kind == "Tower" or kind == "Base" then fought = true end
	Contribution.record(attacker,target,dealt,id,player ~= nil and damageKind ~= "Reflected")
end

function Results.fought(): boolean return fought end

function Results.clear(folder: Folder)
	local rows = folder:FindFirstChild("Results")
	if rows then rows:Destroy() end
	table.clear(damage)
	Contribution.clear()
	fought = false
end

-- Freeze the account result from the same server-owned board the participants
-- see. Friendly hazards are excluded by the contribution ledger.
local function settle(folder: Folder, rows: Folder, mode: string, reason: string, draw: boolean)
	local AccountService = require(script.Parent.AccountService)
	local scores = Contribution.evaluate(mode,reason)
	local entries: {AccountService.Entry} = {}
	for _, item in rows:GetChildren() do
		local id = item:GetAttribute("UserId") :: number
		local score = scores[id]
		if not score or item:GetAttribute("Bot") then continue end
		table.insert(entries,{
			userId=id, hero=item:GetAttribute("HeroId") :: string, won=item:GetAttribute("Won") == true,
			draw=draw, kills=item:GetAttribute("Kills") :: number, deaths=item:GetAttribute("Deaths") :: number,
			assists=item:GetAttribute("Assists") :: number, damage=score.damage, distinct=score.distinct,
			objectives=score.objectives, defense=score.defense, eligible=score.eligible,
		})
	end
	AccountService.finish(folder,mode,reason,entries)
end

function Results.publish(folder: Folder, winner: string?, reason: string, report: ((Folder)->())?)
	local rows = Instance.new("Folder")
	rows.Name = "Results"
	local members = Teams.Roster().members
	local function row(id: number, name: string, hero: string, team: string, data: any, gold: number, rank: number?, dealt: number?, departed: boolean?)
		local item = Instance.new("Folder")
		item.Name = tostring(id)
		item:SetAttribute("UserId",id)
		item:SetAttribute("Name",name)
		item:SetAttribute("HeroId",hero)
		item:SetAttribute("TeamId",team)
		item:SetAttribute("Kills",data.TotalKills)
		item:SetAttribute("Deaths",data.TotalDeaths)
		item:SetAttribute("Assists",data.Assists)
		item:SetAttribute("MinionKills",data.TotalMinionKills or 0)
		item:SetAttribute("Damage",math.floor(dealt or damage[id] or 0))
		item:SetAttribute("Gold",gold)
		item:SetAttribute("Level",data.Level)
		item:SetAttribute("Rank",rank)
		item:SetAttribute("Won",team == winner)
		item:SetAttribute("Bot",members[id] == nil)
		item:SetAttribute("Departed",departed == true)
		item.Parent = rows
	end
	if reason ~= "Cancelled" then
		if Teams.MatchMode() == "Arena" then
			local standings = Arena.standings()
			folder:SetAttribute("Standings",standings)
			for rank, r in Http:JSONDecode(standings) do
				row(r.id,r.name,r.hero,ArenaRules.team(r.id),
					{TotalKills=r.k,TotalDeaths=r.d,Assists=r.a,Level=30},0,rank,r.damage,r.departed)
			end
		else
			for id, member in members do
				local p = Players:GetPlayerByUserId(id)
				local saved = Teams.Snapshot(id)
				if p and member.connected then
					local profile = Progression.Get(p)
					if profile then row(id,p.DisplayName,tostring(p:GetAttribute("HeroId")),member.teamId,profile,Economy.GetGold(p),nil,nil) end
				elseif saved then
					row(id,saved.name or tostring(id),saved.heroId,member.teamId,saved.profile,saved.gold,nil,nil)
				end
			end
			for _, b in Bots.results() do row(b.id,b.name,b.hero,b.teamId,b.profile,b.gold,nil,nil) end
		end
	end
	-- Replication can deliver Phase before the rest of the result.
	rows:SetAttribute("RoundId",folder:GetAttribute("RoundId"))
	rows:SetAttribute("Winner",winner or "")
	rows:SetAttribute("Count",#rows:GetChildren())
	rows.Parent = folder
	if report then pcall(report,rows) end
	local mode = Teams.MatchMode()
	if workspace:GetAttribute("TrainingSize") == nil and Contribution.completed(mode,reason) then
		local ok, failure = pcall(settle,folder,rows,mode,reason,winner == nil)
		if not ok then warn("[Rounds] Account settlement failed: " .. tostring(failure)) end
	end
end

return Results
