--!strict
-- The village and MatchRoster share this list of available modes.
-- Only isolated QA builds opt back into the three-lane map.
local classicInLobby = false
local cards = {
	table.freeze({ Id = "SingleLane", Name = "Долина Завершения", Details = "1 линия  ·  4 лагеря", Lanes = 1 }),
	table.freeze({ Id = "Arena", Name = "Арена шиноби", Details = "Каждый за себя  ·  10 мин", Lanes = 0 }),
}
if classicInLobby then
	table.insert(cards, 2, table.freeze({ Id = "Classic", Name = "Великая война шиноби", Details = "3 линии  ·  лес  ·  боссы", Lanes = 3 }))
end

return table.freeze({ Cards = table.freeze(cards), DefaultMode = cards[1].Id })
