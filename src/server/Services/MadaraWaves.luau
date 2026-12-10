--!strict
local Field=require(script.Parent.KakashiField)
local Displace=require(script.Parent.AbilityDisplacementService)
local Run=game:GetService("RunService")
local Waves={}

local function timeline(c:any,delay:number,period:number,count:number,step:(number)->())
	local start=workspace:GetServerTimeNow()+delay
	task.spawn(function()
		for index=1,count do
			while workspace:GetServerTimeNow()<start+index*period do Run.Heartbeat:Wait() end
			if not c.alive() then return end
			step(index)
		end
	end)
end

function Waves.forest(c:any)
	local amount=8+5*math.min(c.rank,4)+math.floor(c.str/15)
	timeline(c,0,.04,25,function(i)
		local point=c.origin+c.dir*(30*i/16)
		if i%3==0 then c.emit("Roots",point-c.dir*3,point,1.1) end
		for _,enemy in Field.near(c.model,point,220/16) do
			Field.hit(c.model,enemy,amount,0)
			c.slow(enemy,.7,6)
		end
	end)
end

function Waves.yasaka(c:any)
	local shots:{{start:Vector3,token:string}}={}
	for i,offset in {{140,90},{100,70},{60,50},{60,-50},{100,-70},{140,-90},{180,80},{180,-80}} do
		if i>6 and c.form<2 then break end
		local start=c.origin+(CFrame.fromAxisAngle(Vector3.yAxis,math.rad(offset[2]))*c.dir)*(offset[1]/16)
		local lateral=(start-c.origin):Cross(c.dir).Magnitude
		local distance=math.sqrt((900/16)^2-lateral^2)-(start-c.origin):Dot(c.dir)
		local token=tostring(c.now).."/yasaka/"..i
		table.insert(shots,{start=start,token=token})
		c.emit("Magatama",start,start+c.dir*distance,distance/(500/16),token)
	end
	timeline(c,0,.04,75,function(i)
		for j=#shots,1,-1 do
			local shot=shots[j]
			local point=shot.start+c.dir*((i-1)*20/16)
			local stop=(point-c.fighter.root.Position).Magnitude>900/16
			if not stop then
				for _,enemy in Field.near(c.model,point,90/16) do
					local hp=enemy:FindFirstChildOfClass("Humanoid")
					if hp and hp.MaxHealth>200 then
						Field.hit(c.model,enemy,100+c.agi,0,false,true)
						stop=true
					end
				end
			end
			if stop then
				c.emit("FireEnd",point,point,0,shot.token)
				table.remove(shots,j)
			end
		end
	end)
end

function Waves.limbo(c:any)
	local seen:{[Model]:boolean}={}
	local start:Vector3=c.origin
	timeline(c,.2,.04,17,function(i)
		if i==1 then
			start=c.fighter.root.Position
			c.emit("Limbo",start,start+c.dir*(17*30/16),.68)
		end
		local point=start+c.dir*(i*30/16)
		for _,enemy in Field.near(c.model,point,900/16) do
			local hp=enemy:FindFirstChildOfClass("Humanoid")
			if not hp or hp.MaxHealth<=200 then continue end
			if not seen[enemy] then
				seen[enemy]=true
				Field.hit(c.model,enemy,200+2*c.int,0)
			end
			if (enemy:GetPivot().Position-point).Magnitude<=800/16 then Field.root(enemy,.12) end
			Displace.Step(c.model,enemy,c.dir,30)
		end
	end)
end

function Waves.swords(c:any)
	local cross=c.id=="SwordWaves"
	local delay=if cross then .4 else .5
	local first=if cross then 150 else 0
	local stride=if cross then 55 else 87.5
	local count=if cross then 28 else 66
	-- The strike trigger enumerates its saved position before reading the moving dummy again.
	local function offset(tick:number):number
		return first+stride*(if cross then tick-1 else math.min(32,math.floor((tick-1)/2)))
	end
	local radius=if cross then 100/16 else 250/16
	local amount=if cross then 300+3*c.agi else 200+.1*c.fighter.humanoid.MaxHealth
	local seen:{[Model]:boolean}={}
	local origin:Vector3=c.origin
	local directions:{Vector3}={}
	timeline(c,delay,.025,count,function(i)
		if i==1 then
			if cross then origin=c.fighter.root.Position end
			for n=1,if cross then 4 else 1 do
				local dir=if cross then CFrame.fromAxisAngle(Vector3.yAxis,math.rad(45+(n-1)*90))*c.fighter.root.CFrame.LookVector else c.dir
				table.insert(directions,dir)
				local start=origin+dir*(first/16)
				c.emit("Wave",start,origin+dir*(offset(count)/16),(count-1)*.025)
			end
		end
		for _,dir in directions do
			local point=origin+dir*(offset(i)/16)
			for _,enemy in Field.near(c.model,point,radius) do
				if not seen[enemy] then
					seen[enemy]=true
					Field.hit(c.model,enemy,amount,0)
					if cross then
						Displace.Begin(c.model,enemy,workspace:GetServerTimeNow(),.675,.675,15,15,.025,c.alive,nil,nil,dir)
					else c.slow(enemy,.7,3) end
				end
				if not cross then Displace.Step(c.model,enemy,dir,30) end
			end
		end
	end)
end
return Waves
