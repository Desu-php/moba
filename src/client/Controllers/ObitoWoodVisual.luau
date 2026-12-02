--!strict
local Run = game:GetService("RunService")
local Surface = require(script.Parent.ObitoWoodSurface)
local Shared=game.ReplicatedStorage.Shared
local Definitions=require(Shared.Abilities.ObitoDefinitions)
local Units=require(Shared.Abilities.WorldUnits)
local Wood = {preload=Surface.preload}
local shots: {[Model]: Folder} = {}
local captures: {[Model]: Folder} = {}
local up = Vector3.yAxis
local spearLength = 3.8

local function palm(source: Model): BasePart?
	local rig=source:FindFirstChild("HeroAppearance")
	local hand=if rig then rig:FindFirstChild("RightHand",true) else nil
	hand=hand or source:FindFirstChild("RightHand") or source:FindFirstChild("HumanoidRootPart")
	return if hand and hand:IsA("BasePart") then hand else nil
end

local function ground(point: Vector3,source: Model,victim: Model?): Vector3
	local params=RaycastParams.new()
	params.FilterDescendantsInstances=if victim then {source,victim} else {source}
	params.RespectCanCollide=true
	local hit=workspace:Raycast(point+up*2,-up*18,params)
	return if hit then hit.Position else point-up*3
end

local function facing(point: Vector3,direction: Vector3): CFrame
	return CFrame.lookAt(point,point+direction,if math.abs(direction.Unit.Y)>.97 then Vector3.xAxis else up)
end

local function animate(folder: Folder,msg: any,update: (number)->())
	local start=msg.at or workspace:GetServerTimeNow()
	local function advance()
		local age=math.max(0,workspace:GetServerTimeNow()-start)
		if age>=msg.duration or not msg.character.Parent or (msg.victim and not msg.victim.Parent) then
			folder:Destroy()
		else
			update(age)
		end
	end
	local connection=Run.PreRender:Connect(advance)
	folder.Destroying:Once(function() connection:Disconnect() end)
	advance()
end

-- Map the source's eight opening frames to the wind-up, hold the mature silhouette,
-- then draw the roots back through the same poses at the end of the effect.
local function growth(age:number,opening:number,remaining:number):number
	return 8*math.clamp(math.min(age/opening,remaining/.22),0,1)
end

function Wood.play(msg:any)
	local source:Model=msg.character
	local id=msg.id
	if id=="ObitoCaptureEnd" then
		if captures[source] then captures[source]:Destroy() end
		return
	end
	if not source or not source.Parent then return end
	local folder=Instance.new("Folder")
	folder.Name=id
	folder.Parent=workspace
	local from:Vector3=msg.origin
	local to:Vector3=msg.position
	local delta=to-from
	local dir=if delta.Magnitude>.001 then delta.Unit else -Vector3.zAxis
	local victim:Model?=msg.victim

	if id=="ObitoWood" then
		local draw=Surface.piece(folder,"Spear")
		local hand=palm(source)
		local release=if hand then hand.Position else from
		shots[source]=folder
		folder.Destroying:Once(function() if shots[source]==folder then shots[source]=nil end end)
		animate(folder,msg,function(age)
			local t=math.clamp(age/msg.duration,0,1)
			local track=from:Lerp(to,t)
			-- Catch up to the authoritative trajectory just after leaving the palm.
			local emergence=math.clamp(age/.07,0,1)
			local tip=release:Lerp(track,emergence)
			draw(facing(tip-dir*spearLength*emergence,dir),emergence,0)
		end)
	elseif id=="ObitoWoodSpikes" then
		local flat=Vector3.new(dir.X,0,dir.Z)
		local forward=if flat.Magnitude>.01 then flat.Unit else -Vector3.zAxis
		local right=forward:Cross(up)
		local roots={}
		local radius=Units.toStuds(Definitions.Spells.ObitoWood.radius)
		for i,offset in {{0,0},{-.55,.28},{.47,-.46},{.05,.78},{-.28,-.77},{.8,.23}} do
			local floor=ground(to+(forward*offset[1]+right*offset[2])*radius,source,victim)
			local axis=(up+forward*(.35+.09*(i%3))+right*math.sign(offset[2])*.24).Unit
			table.insert(roots,{draw=Surface.piece(folder,"Root"),frame=facing(floor,axis)*CFrame.Angles(0,0,i*2.4),
				scale=1.15+.22*(i%3),delay=(i-1)*.024})
		end
		animate(folder,msg,function(age)
			for _,r in roots do
				local elapsed=age-r.delay
				if elapsed>=0 then
					r.draw(r.frame,r.scale,growth(elapsed,.19,msg.duration-age))
				end
			end
		end)
	elseif id=="ObitoCapture" and victim then
		local caught:Model=victim
		if captures[source] then captures[source]:Destroy() end
		captures[source]=folder
		folder.Destroying:Once(function() if captures[source]==folder then captures[source]=nil end end)
		local roots={Surface.piece(folder,"Root"),Surface.piece(folder,"Root"),Surface.piece(folder,"Root")}
		local pivot=caught:GetPivot().Position
		local footOffset=ground(pivot,source,caught).Y-pivot.Y
		animate(folder,msg,function(age)
			local chest=caught:GetPivot().Position
			for i,draw in roots do
				local angle=(i-1)*2*math.pi/3
				local radial=Vector3.new(math.cos(angle),0,math.sin(angle))
				local foot=chest+up*(footOffset-.1)+radial*2
				local goal=chest+up*(.7+.28*i)+radial*.6
				local elapsed=age-(i-1)*.045
				if elapsed>=0 then
					draw(facing(foot,(goal-foot).Unit)*CFrame.Angles(0,0,angle), (goal-foot).Magnitude/4.35,
						growth(elapsed,.25,msg.duration-age))
				end
			end
		end)
	elseif victim then
		local caught:Model=victim
		local passive=id=="ObitoWoodProc"
		local hand=if passive then palm(source) else nil
		local shaft=if hand then Surface.piece(folder,"Spear") else nil
		if not passive and shots[source] then shots[source]:Destroy() end
		local fork=Surface.piece(folder,"Root")
		animate(folder,msg,function(age)
			local chest=caught:GetPivot().Position+up*.45
			local reach=if hand then chest-hand.Position else dir
			local axis=if reach.Magnitude>.01 then reach.Unit else dir
			if shaft and hand then
				local extension=math.clamp(age/.2,0,1)*math.clamp((.34-age)/.14,0,1)
				shaft(facing(hand.Position,axis),extension*reach.Magnitude/spearLength,0)
			end
			local elapsed=age-(if passive then .2 else 0)
			if elapsed>=0 then
				fork(facing(chest-axis*.65,axis),.95,growth(elapsed,.14,msg.duration-age))
			end
		end)
	else
		folder:Destroy()
	end
end
return Wood
