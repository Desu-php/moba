--!strict
-- Client preview never counts as a confirmed pick.
local Rules = {}

-- The server stamps a confirmed pick with its round on SurvivalState. The
-- stamp survives an owner's disconnect and expires on a replay, even if the
-- same two sides play again. Arena's lobby sides are not teams.
function Rules.pickKey(mode: string, teamId: string?, heroId: string): string?
	if mode ~= "SingleLane" or not teamId then return nil end
	return "DraftPick_" .. teamId .. "_" .. heroId
end

function Rules.rejection(phase: string, participant: boolean, knownHero: boolean, alreadyChosen: boolean): string?
	if not participant then return "Вы наблюдаете за матчем" end
	if phase == "WaitingForPlayers" then return "Хост ещё не начал матч" end
	if phase ~= "SelectingHeroes" then return "Выбор героев уже завершён" end
	if alreadyChosen then return "Герой уже подтверждён на этот матч" end
	if not knownHero then return "Этот герой недоступен" end
	return nil
end
return Rules
