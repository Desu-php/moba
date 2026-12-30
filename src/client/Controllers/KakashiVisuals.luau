--!strict
local Views=require(script.Parent.NpcViews)
local Run=game:GetService("RunService")
local Debris=game:GetService("Debris")
local Tween=game:GetService("TweenService")
local Rig=require(game.ReplicatedStorage.Shared.Combat.RigJoints)
local Raiden=require(game.ReplicatedStorage.Shared.Abilities.KakashiRaiden)
local Earth=require(script.Parent.Fx.Earth)
local Water=require(script.Parent.Fx.Water)
local Lightning=require(script.Parent.Fx.Lightning)
local activeRaiden: {[Model]: {at:number,folder:Folder,decoy:Model,update:(number)->()}} = {}
local function stop(source:Model)
	local active=activeRaiden[source]
	if not active then return end
	activeRaiden[source]=nil
	Views.giveBack(active.decoy)
	active.folder:Destroy()
end
Run.RenderStepped:Connect(function()
	local now=workspace:GetServerTimeNow()
	for source,e in activeRaiden do
		local t=now-e.at
		if not e.folder.Parent or not source.Parent or t>Raiden.duration+.05 then stop(source)
		else e.update(t) end
	end
end)
local Effects={}
function Effects.cast(msg:any)
	local id=msg.id
	if id=="RaidenEnded" then
		local active=activeRaiden[msg.character]
		if active and active.at==msg.at then stop(msg.character) end
		return
	end
	if id=="KakashiKamui" or id=="KakashiShelter" or id=="KakashiRescue" or id=="KamuiCancel" or id=="KamuiDepart" or id=="KamuiArrive" then
		require(script.Parent.KakashiKamuiVisual).play(msg);return
	end
	if require(script.Parent.KakashiJutsuEffects).play(msg) then return end
	if id=="KakashiStrike" then
		local hit=Instance.new("Folder");hit.Name="RaikiriImpact";hit.Parent=workspace;Debris:AddItem(hit,1.5)
		Lightning.burst(hit,msg.position,1.6,msg.at or workspace:GetServerTimeNow())
		return
	end
	if id=="KakashiRaikiri" then
		local caster=msg.character :: Model
		local charge=Instance.new("Folder");charge.Name="RaikiriCharge";charge.Parent=workspace;Debris:AddItem(charge,20)
		local from=msg.at or workspace:GetServerTimeNow()
		Lightning.hand(charge,function():Vector3?
			local now=workspace:GetServerTimeNow()
			local held=((caster:GetAttribute("RaikiriReadyAt") or 0) :: number)>now or ((caster:GetAttribute("RaikiriUntil") or 0) :: number)>now
			local hand=caster:FindFirstChild("RightHand")
			if not held then
				-- The charge attributes may replicate just after the message.
				if now>from+.5 then charge.Parent=nil end
				return nil
			end
			return if hand and hand:IsA("BasePart") then hand.Position else nil
		end,from,20)
		return
	end
	if id=="KakashiWolf" then
		local caster=msg.character :: Model
		local release=(msg.at or workspace:GetServerTimeNow())+.28
		local wolf=Instance.new("Folder");wolf.Name="WolfRelease";wolf.Parent=workspace;Debris:AddItem(wolf,2)
		task.delay(math.max(0,release-workspace:GetServerTimeNow()),function()
			local hand=caster:FindFirstChild("RightHand")
			if not hand or not hand:IsA("BasePart") or not wolf.Parent then return end
			Lightning.burst(wolf,hand.Position,.8,release)
			Lightning.streak(wolf,hand.Position,msg.position,release,.22)
		end)
		return
	end
	local folder=Instance.new("Folder");folder.Name=msg.id.."Effect";folder.Parent=workspace
	local duration=msg.duration
	Debris:AddItem(folder,math.max(duration+.1,2))
	local origin:Vector3=msg.origin
	local point:Vector3=msg.position
	if msg.id=="KakashiRaiden" then
		local delta=(point-origin)*Vector3.new(1,0,1)
		if delta.Magnitude<.01 then return end
		local frame=CFrame.lookAt(origin,origin+delta.Unit)
		local source=msg.character :: Model
		stop(source)
		local decoy=Views.helper(source,"Raiden",workspace)
		if not decoy then folder:Destroy();return end
		-- Debris owns the lightning folder, never the leased costume.
		local original:{[string]:Rig.Joint}={}
		for _,entry in Rig.Collect(msg.character) do original[entry.key]=entry.joint end
		local pairsToMirror:{{from:Rig.Joint,to:Rig.Joint}}={}
		for _,entry in Views.joints(decoy) do
			local k=entry.key
			local other=if k:sub(1,4)=="Left" then "Right"..k:sub(5) elseif k:sub(1,5)=="Right" then "Left"..k:sub(6) else k
			if original[other] then table.insert(pairsToMirror,{from=original[other],to=entry.joint}) end
		end
		local right=msg.character:FindFirstChild("RightHand")
		local left=decoy:FindFirstChild("LeftHand")
		Lightning.link(folder,function():(Vector3?,Vector3?)
			if left and left:IsA("BasePart") and right and right:IsA("BasePart") then return right.Position,left.Position end
			return nil,nil
		end,msg.at or workspace:GetServerTimeNow(),duration)
		activeRaiden[source]={at=msg.at,folder=folder,decoy=decoy,update=function(t:number)
			for _,pair in pairsToMirror do
				local cf=pair.from.Transform
				local x,y,z=cf:ToEulerAnglesXYZ();local pos=cf.Position
				pair.to.Transform=CFrame.new(-pos.X,pos.Y,pos.Z)*CFrame.Angles(x,-y,-z)
			end
			local hero=msg.character:GetPivot().Position
			local steps=Raiden.travel(t)
			local centre=frame:PointToWorldSpace(Vector3.new((Raiden.separation(0)+Raiden.separation(steps))*.5,0,-Raiden.forward(steps)))
			decoy:PivotTo(CFrame.new(centre.X,hero.Y,centre.Z)*frame.Rotation)
		end}
	elseif msg.id=="KakashiEarthWall" or msg.id=="KakashiWaterWall" then
		-- The physical wall is replicated by the server. Animate the rising crest locally.
		local heading=(point-origin)*Vector3.new(1,0,1)
		local base=CFrame.lookAt(point,point+(if heading.Magnitude>.01 then heading else Vector3.zAxis))
		if msg.id=="KakashiEarthWall" then
			Earth.wall(folder,base,24,7,msg.at or workspace:GetServerTimeNow(),duration)
			return
		end
		if msg.id=="KakashiWaterWall" then
			-- The server's flat glass block would show through the wave. Hide it for this viewer only.
			task.spawn(function()
				for _=1,20 do
					for _,child in workspace:GetChildren() do
						if child.Name=="KakashiWaterWall" and child:IsA("BasePart") and ((child.Position-base.Position)*Vector3.new(1,0,1)).Magnitude<1 then
							local rising=child:WaitForChild("RisingWall",1)
							if rising and rising:IsA("BasePart") then rising.LocalTransparencyModifier=1;return end
						end
					end
					task.wait(.05)
				end
			end)
		end
		-- The water wall leaves the caster's mouth.
		local caster=msg.character :: Model
		Water.wall(folder,base,24,7,msg.at or workspace:GetServerTimeNow(),duration,function():Vector3?
			local head=caster and caster:FindFirstChild("Head")
			local root=caster and caster:FindFirstChild("HumanoidRootPart")
			if not head or not head:IsA("BasePart") or not root or not root:IsA("BasePart") then return nil end
			return head.Position+root.CFrame.LookVector*.75-Vector3.new(0,.25,0)
		end)
	end
end
return Effects
