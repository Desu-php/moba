--!strict
local Rules = require("../src/server/Services/RoundContribution")
local count = 0
local function check(name: string, ok: boolean)
	assert(ok,name)
	count += 1
	print("PASS Round contribution: "..name)
end
local seats: {[number]: Rules.Seat} = {
	[1]={teamId="Blue", connected=true},
	[2]={teamId="Red", connected=true},
}
local function score(log: Rules.Ledger, mode: string, reason: string, duration: number, training: boolean?)
	return Rules.evaluate(log,seats,mode,reason,0,duration,60,training == true)
end
local function strike(log: Rules.Ledger, at: number, id: number, target: number?, direct: boolean?)
	Rules.hit(log,id,at,direct ~= false,at % 61,0,target,100,nil,false)
end

local duel = Rules.new()
for t = 15, 595, 20 do
	strike(duel,t,1,2)
	strike(duel,t+1,2,1)
	Rules.death(duel,2,1,t+2)
end
local complete = score(duel,"Arena","Time",600)
check("contested 1v1 remains eligible after repeated kills",complete[1].eligible and complete[2].eligible)
check("a repeated target is one opponent",complete[2].distinct == 1 and complete[2].damage == 3000)
check("no progression for training",not score(duel,"Arena","Time",600,true)[1].eligible)
check("Classic remains excluded",not score(duel,"Classic","Throne",600)[1].eligible)
for _, reason in {"Cancelled","Empty","Throne","Unknown"} do
	check("reject Arena "..reason,not score(duel,"Arena",reason,600)[1].eligible)
end
check("server evaluation does not mutate the counters",score(duel,"Arena","Time",600)[1].damage == complete[1].damage)

local support = Rules.new()
for _,t in {14,110,210,320,420,480} do
	strike(support,t,1,nil)
	strike(support,t,2,nil)
end
check("uncontested camp farming",not score(support,"SingleLane","Throne",600)[1].eligible)
for _, t in {481,482,493} do Rules.hit(support,1,t,true,8,0,nil,15,"Tower:1",true) end
Rules.hit(support,1,495,true,8,0,nil,15,"Boss:Snake",false)
local defended = score(support,"SingleLane","Throne",600)[1]
check("support can progress without a hero kill or hero damage",defended.eligible and defended.damage == 0)
check("two objectives and two defense windows",defended.objectives == 2 and defended.defense == 2)
check("defense interval is exact",not Rules.canDefend(support,1,504.99) and Rules.canDefend(support,1,505))
seats[1].connected = false
check("departed participant cannot collect",not score(support,"SingleLane","Throne",600)[1].eligible)
check("genuine opposition before a forfeit counts",score(support,"SingleLane","Forfeit",600)[2].eligible)
seats[1].connected = true
local returned = score(support,"SingleLane","Throne",600)[1]
check("successful return preserves counters and allows a connection gap",returned.eligible and returned.objectives == defended.objectives)

local empty = Rules.new()
check("empty board",not score(empty,"Arena","Time",600)[1].eligible)
for t = 1, 40, 13 do
	strike(empty,t,1,2)
	strike(empty,t,2,1)
end
check("short fight",not score(empty,"SingleLane","Throne",40)[1].eligible)
check("reconnect waiting cannot make a short fight long enough",not score(empty,"SingleLane","Forfeit",100)[1].eligible)
check("early activity then AFK",not score(empty,"Arena","Time",600)[1].eligible)
for t = 90, 590, 50 do
	strike(empty,t,1,2,false)
	strike(empty,t,2,1)
end
check("autonomous summons cannot revive participation",not score(empty,"Arena","Time",600)[1].eligible)
check("no score for farming an inactive opponent",not score(empty,"Arena","Time",600)[2].eligible)
local stationary = Rules.new()
for t = 1, 600, 50 do Rules.hit(stationary,1,t,true,0,0,2,100,nil,false) end
check("a stationary attack loop is inactive",score(stationary,"Arena","Time",600)[1].blocked == "Inactive")

local feed, trade = Rules.new(), Rules.new()
for n = 1, 6 do
	local t = n*95
	strike(feed,t,1,2)
	Rules.death(feed,1,2,t+1)
	local id = if n%2 == 0 then 1 else 2
	strike(trade,t,id,3-id)
	Rules.death(trade,id,3-id,t+1)
end
check("repeated feed",score(feed,"Arena","Time",600)[1].blocked == "Collusion")
check("traded unopposed kills",score(trade,"Arena","Time",600)[2].blocked == "Collusion")

local quick = Rules.new()
for n = 1, 6 do
	local id = if n%2 == 0 then 1 else 2
	strike(quick,n*8,id,3-id)
	Rules.death(quick,id,3-id,n*8+1)
end
check("retaliation must belong to the same life",score(quick,"Arena","Time",600)[1].blocked == "Collusion")

local group = Rules.new()
seats[3], seats[4] = {teamId="Red",connected=true}, {teamId="Blue",connected=true}
for t = 20, 580, 40 do
	strike(group,t,1,2)
	strike(group,t,2,1)
	strike(group,t,1,3)
	strike(group,t,3,4)
end
local scores = score(group,"Arena","Time",600)
check("opponents are real victims, not hits",scores[1].eligible and scores[1].distinct == 2)
check("another duel cannot mask farming a fourth idle player",not scores[3].eligible and not scores[4].eligible)

local stress = Rules.new()
for id = 1, 10 do seats[id] = {teamId=if id <= 5 then "Blue" else "Red", connected=true} end
for i = 1, 10000 do
	for id = 1, 10 do
		strike(stress,i*.06,id,if id <= 5 then id+5 else id-5)
	end
end
local result = score(stress,"SingleLane","Throne",600)
for id = 1, 10 do assert(result[id].eligible and result[id].damage == 1000000 and result[id].distinct == 1) end
check("5v5 synthetic 100000 contacts",#result == 10)
table.clear(stress)
check("a rematch starts with an empty ledger",not score(stress,"SingleLane","Throne",600)[1].eligible)
print("PASS Round contribution checks",count)
