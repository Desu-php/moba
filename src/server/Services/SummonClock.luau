--!strict
-- A coroutine yields exactly once per update. Resume at most once per frame,
-- even after a stall. Gameplay deadlines remain on GetServerTimeNow().
local Run=game:GetService("RunService")
local Metrics=require(script.Parent.SimulationMetrics)
local Clock={}
type Ticket={at:number, since:number, thread:thread}
local waiting: {Ticket}={}
local ready: {Ticket}={}
function Clock.wait(period: number): number
 local now=workspace:GetServerTimeNow()
 table.insert(waiting,{thread=coroutine.running(),at=now+period,since=now})
 return coroutine.yield()
end
Run.Heartbeat:Connect(function()
 if #waiting==0 then return end
 local now=workspace:GetServerTimeNow()
 local last=0
 for _,ticket in waiting do
  if ticket.at<=now then table.insert(ready,ticket)
  else last+=1 waiting[last]=ticket end
 end
 for i=#waiting,last+1,-1 do waiting[i]=nil end
 if #ready==0 then return end
 debug.profilebegin("NPC.Scheduled")
 local start=os.clock()
 for _,ticket in ready do
  if coroutine.status(ticket.thread)=="suspended" then task.spawn(ticket.thread,now-ticket.since) end
 end
 table.clear(ready)
 Metrics.summons=math.max(Metrics.summons,(os.clock()-start)*1000)
 debug.profileend()
end)
return Clock
