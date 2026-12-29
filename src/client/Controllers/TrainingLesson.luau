--!strict
-- One local lesson follows the human through respawns. No action here sends
-- combat commands or awards anything. Record an early success as well, e.g.
-- a cast on a long cooldown or the wave that destroyed the last tower.
local Lesson = {}
export type Action = "Move" | "Attack" | "Cancel" | "Cast" | "Objective"
local steps: {Action} = {"Move","Attack","Cancel","Cast","Objective"}
local done: {[string]: boolean} = {}
local running = false
local objectiveAtStart = 0

function Lesson.start(objectives: number)
	table.clear(done)
	running = true
	objectiveAtStart = objectives
end

function Lesson.stop()
	running = false
	table.clear(done)
end

function Lesson.observe(action: Action)
	if running then done[action] = true end
end

function Lesson.nextStep(objectives: number): (Action?, number, number)
	if not running then return nil, 0, #steps end
	if objectives > objectiveAtStart then done.Objective = true end
	for index,action in steps do
		if not done[action] then return action,index,#steps end
	end
	return nil,#steps,#steps
end

function Lesson.preference(mode: string): string?
	if mode == "SingleLane" then return "TutorialSingleLane" end
	if mode == "Arena" then return "TutorialArena" end
	return nil
end

return table.freeze(Lesson)
