--!nonstrict
-- Per-window aggregates. Attribute exports survive rounds, never a Play session.
local Run = game:GetService("RunService")
local Stats = game:GetService("Stats")
local Http = game:GetService("HttpService")
local isClient = Run:IsClient()
local frames = if isClient then Run.PreRender else Run.Heartbeat
local function round(x) return math.round(x*100)/100 end
local function q(a,p) return round(a[math.ceil(#a*p)]) end

return function(host)
	local current, start, elapsed, dt, jobs, count, rx, tx, ping, peak, slow
	local cpu = isClient and pcall(function() return Stats.RenderCPUFrameTime end)
	local function switch(name)
		if current and #dt>0 then
			table.sort(dt)
			table.sort(jobs)
			local data = {
				n=#dt, sec=round(os.clock()-start), hz=round(#dt/elapsed),
				p50=q(dt,.5),p95=q(dt,.95),p99=q(dt,.99),max=q(dt,1),slow=slow,
				work95=if #jobs>0 then q(jobs,.95) else nil,
				mb=round(Stats:GetTotalMemoryUsageMb()), lua=round(gcinfo()/1024),
				instances=Stats.InstanceCount, peak=peak,
			}
			if count>0 then
				data.rx, data.tx, data.ping=round(rx/count), round(tx/count), round(ping/count)
			end
			host:SetAttribute(current,Http:JSONEncode(data))
			print("[Perf07]",current,host:GetAttribute(current))
		end
		current,start,elapsed,dt,jobs,count,rx,tx,ping,peak,slow=name,os.clock(),0,{},{},0,0,0,0,0,0
	end
	local connection = frames:Connect(function(d)
		if not current then return end
		elapsed+=d
		if d>.0333 then slow+=1 end
		table.insert(dt,d*1000)
		if not isClient then table.insert(jobs,Stats.HeartbeatTime*1000)
		elseif cpu then table.insert(jobs,Stats.RenderCPUFrameTime*1000) end
		if isClient and #dt%15==1 then
			count+=1
			rx+=Stats.DataReceiveKbps
			tx+=Stats.DataSendKbps
			ping+=game.Players.LocalPlayer:GetNetworkPing()*1000
		end
	end)
	return switch,function(n) if current then peak=math.max(peak,n) end end,function()
		switch(nil)
		connection:Disconnect()
	end
end
