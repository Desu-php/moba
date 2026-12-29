--!strict
-- Called after the old simulation has stopped and Arena has restored
-- its parked base geometry, before any character for the next round loads.
local Builder = require(script.Parent.MapBuilder)
local Bots = require(script.Parent.TrainingBots)
local Bases = require(script.Parent.BaseService)
local Fountains = require(script.Parent.FountainService)
local Guards = require(script.Parent.GuardService)
local Sight = require(script.Parent.DefenseSight)
local Towers = require(script.Parent.TowerService)
local Spawner = require(script.Parent.MinionSpawnerService)
local Jungle = require(script.Parent.JungleService)
local Navigation = require(script.Parent.CloneNavigation)
local Strike = require(script.Parent.NpcStrike)
local Stream = require(script.Parent.NpcStream)
local Life = require(script.Parent.CombatLifeService)

local World = {}
function World.reset(map: Folder, nextRoundId: number)
	Life.Reset()
	Strike.reset()
	Bots.stop()
	Sight.Stop()
	Guards.Stop()
	Jungle.Reset()
	Spawner.Reset()
	Towers.Suspend()
	Navigation.Reset()
	Stream.reset()
	Builder.Suspend(map)
	Bases.Reset(nextRoundId)
	Fountains.Reset()
end
return table.freeze(World)
