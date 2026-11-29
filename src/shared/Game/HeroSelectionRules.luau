--!strict
-- Server-side admission policy. Client preview never counts as a confirmed pick.
local Rules = {}
function Rules.rejection(phase: string, participant: boolean, knownHero: boolean, alreadyChosen: boolean): string?
	if not participant then return "Вы наблюдатель: оба места уже заняты" end
	if phase ~= "WaitingForPlayers" and phase ~= "SelectingHeroes" then return "Выбор героев уже завершён" end
	if alreadyChosen then return "Герой уже подтверждён на этот матч" end
	if not knownHero then return "Этот герой недоступен" end
	return nil
end
return Rules
