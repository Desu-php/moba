--!strict
-- The first card is the server's choice for a new lobby.
local cards = table.freeze({
	table.freeze({ Id = "SingleLane", Name = "Долина Завершения", Details = "1 линия  ·  4 лагеря", Lanes = 1 }),
	table.freeze({ Id = "Classic", Name = "Великая война шиноби", Details = "3 линии  ·  лес  ·  боссы", Lanes = 3 }),
	table.freeze({ Id = "Arena", Name = "Арена шиноби", Details = "Каждый за себя  ·  10 мин", Lanes = 0 }),
})

return table.freeze({ Cards = cards, DefaultMode = cards[1].Id })
