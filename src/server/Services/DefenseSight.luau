--!strict
-- Team detection is server-owned. Keep each spell's timer and hide reasons
-- intact, and replicate only transitions into or out of a defended area.
local Shared = game:GetService("ReplicatedStorage").Shared
local Visibility = require(Shared.Combat.EnemyVisibility)
local Config = require(Shared.Config.TowerConfig)
local Grid = require(script.Parent.UnitGrid)
local Targets = require(script.Parent.AbilityTargetService)
local Teams = require(script.Parent.TeamService)
local Defense = {}
type Detector = {model: Model, root: BasePart, hp: Humanoid, radius: number, team: string}
local detectors: {Detector} = {}
local previous: {[Model]: string} = {}
local current: {[Model]: string} = {}
local nextScan = 0

function Defense.Stop()
	for target in previous do
		if target.Parent then target:SetAttribute("RevealedTo",nil) end
	end
	table.clear(previous)
	table.clear(current)
	table.clear(detectors)
end

function Defense.Start(map: Folder)
	Defense.Stop()
	nextScan = 0
	-- Both groups are populated once, immediately before combat starts.
	local function register(group: Instance?, guards: boolean)
		if not group then return end
		for _,m in group:GetChildren() do
			if not m:IsA("Model") then continue end
			local reach = if guards then Config.GuardDetectionRange else m:GetAttribute("AttackRange")
			local root,hp = m.PrimaryPart,m:FindFirstChildOfClass("Humanoid")
			local team = m:GetAttribute("TeamId")
			if root and hp and typeof(team)=="string" and typeof(reach)=="number" and reach>0 then
				table.insert(detectors,{model=m,root=root,hp=hp,radius=reach,team=team})
			end
		end
	end
	register(map:FindFirstChild("Towers"),false)
	register(workspace:FindFirstChild("BaseGuards"),true)
end

local function scan(d: Detector)
	local source = d.model
	if not source.Parent or d.hp.Health<=0 or d.root.Parent~=source or source:GetAttribute("IsDestroyed")
		or source:GetAttribute("ObitoRealm") or source:GetAttribute("KakashiDimension")
		or source:GetAttribute("ItachiSealed") or source:GetAttribute("CombatDisabled") then return end
	local position = d.root.Position
	local round = source:GetAttribute("RoundId")
	Grid.near(position,d.radius,function(target,root)
		if current[target] or target:GetAttribute("TeamId")==d.team or target:GetAttribute("RoundId")~=round
			or not Visibility.revealable(target) then return end
		local kind=target:GetAttribute("EntityKind")
		if kind~="Hero" and kind~="Summon" and kind~="Minion" then return end
		if (root.Position-position).Magnitude<=d.radius and not Teams.IsNeutral(target)
			and Teams.IsEnemy(source,target) and Targets.Visible(source,target,position,root.Position) then
			current[target]=d.team
		end
	end)
end

function Defense.Update(now: number)
	if now<nextScan then return end
	nextScan=now+Config.UpdateInterval
	Grid.refresh(now)
	for _,source in detectors do scan(source) end
	-- Resolve overlapping defenders before clearing anything. Passing from
	-- one guard to another should not blink the model or cancel a lock.
	for target,team in current do
		if previous[target]~=team then target:SetAttribute("RevealedTo",team) end
	end
	for target in previous do
		if not current[target] and target.Parent then target:SetAttribute("RevealedTo",nil) end
	end
	previous,current=current,previous
	table.clear(current)
end
return Defense
