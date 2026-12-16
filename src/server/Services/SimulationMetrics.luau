--!strict
local Stats=game:GetService("Stats")
local Metrics={calls=0, bytes=0, largest=0, ai=0, combat=0, summons=0, created=0}
local samples: {number} = {}
local jobs: {number} = {}
local index, started=0,os.clock()
local peak=0
function Metrics.frame(dt: number)
 index=index%300+1
 samples[index]=dt*1000
 jobs[index]=Stats.HeartbeatTime*1000
 peak=math.max(peak,dt)
end
function Metrics.packet(n: number)
 Metrics.calls+=1
 Metrics.bytes+=n
 Metrics.largest=math.max(Metrics.largest,n)
end
local function quantiles(values: {number}): (number, number)
 local copy=table.clone(values)
 table.sort(copy)
 return copy[math.ceil(#copy*.95)],copy[math.ceil(#copy*.99)]
end
function Metrics.publish(state: Folder, count: number, clones: number)
 local now=os.clock()
 local seconds=now-started
 if seconds<1 or index==0 then return end
 local p95,p99=quantiles(samples)
 local h95,h99=quantiles(jobs)
 state:SetAttribute("ServerFrame",Vector3.new(samples[index],p95,p99))
 state:SetAttribute("ServerJobs",Vector3.new(jobs[index],h95,h99))
 state:SetAttribute("ServerCosts",Vector3.new(Metrics.ai,Metrics.combat,Metrics.summons))
 state:SetAttribute("ServerTraffic",Vector3.new(Metrics.calls/seconds,Metrics.bytes/seconds,Metrics.largest))
 state:SetAttribute("ServerUnits",Vector3.new(count,clones,Metrics.created/seconds))
 state:SetAttribute("ServerMemory",Vector3.new(Stats:GetTotalMemoryUsageMb(),Stats.InstanceCount,peak*1000))
 Metrics.calls,Metrics.bytes,Metrics.largest,Metrics.created=0,0,0,0
 Metrics.ai,Metrics.combat,Metrics.summons=0,0,0
 started,peak=now,0
end
return Metrics
