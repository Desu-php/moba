--!strict
local Run=game:GetService("RunService")
local Warp=require(script.Parent.KakashiKamuiVisual)
local Effects={}
local function part(parent:Folder,size:Vector3,color:Color3,material:Enum.Material):Part
	local item=Instance.new("Part")
	item.Size=size;item.Color=color;item.Material=material
	item.Anchored=true;item.CastShadow=false;item.CanQuery=false;item.CanTouch=false;item.CanCollide=false
	item.Parent=parent
	return item
end
-- A branch shoots from the striking hand and sprouts through the victim on impact.
local function woodProc(msg:any)
	local victim:Model=msg.victim
	local source:Model=msg.character
	local hand=source:FindFirstChild("RightHand") or source:FindFirstChild("HumanoidRootPart")
	if not hand or not hand:IsA("BasePart") or not victim.Parent then return end
	local folder=Instance.new("Folder")
	folder.Name="ObitoWoodProc";folder.Parent=workspace
	local bark=Color3.fromRGB(117,83,56)
	local limb=part(folder,Vector3.one,bark,Enum.Material.Wood)
	local shoots:{Part}={}
	for _=1,5 do table.insert(shoots,part(folder,Vector3.one,bark,Enum.Material.Wood)) end
	local function segment(piece:Part,a:Vector3,b:Vector3,width:number)
		local length=(b-a).Magnitude
		if length<.015 then piece.Transparency=1;return end
		piece.Transparency=0;piece.Size=Vector3.new(width,width,length)
		piece.CFrame=CFrame.lookAt((a+b)/2,b)
	end
	local elapsed=0
	local connection:RBXScriptConnection
	connection=Run.PreRender:Connect(function(dt)
		elapsed+=dt
		if elapsed>=.65 or not victim.Parent or not hand.Parent then connection:Disconnect();folder:Destroy();return end
		local chest=victim:GetPivot().Position+Vector3.yAxis*.55
		local tip=hand.Position:Lerp(chest,math.min(1,elapsed/.2))
		segment(limb,hand.Position,tip,.24)
		local growth=math.clamp((elapsed-.2)/.12,0,1)
		local fade=math.clamp((elapsed-.48)/.17,0,1)
		limb.Transparency=fade
		for i,shoot in shoots do
			local angle=i*math.pi*2/#shoots
			local direction=Vector3.new(math.cos(angle),.6+ .15*i,math.sin(angle)).Unit
			segment(shoot,chest,chest+direction*(1.4+.13*i)*growth,.11)
			shoot.Transparency=if growth==0 then 1 else fade
		end
	end)
end
function Effects.play(msg:any)
	local id=msg.id
	if id=="ObitoWoodProc" then woodProc(msg);return end
	if id=="ObitoWoodSpikes" then
		local bed=Instance.new("Folder");bed.Name=id;bed.Parent=workspace
		local axis=CFrame.lookAt(msg.origin,msg.position)
		for i=1,15 do
			local row=math.ceil(i/3)
			local offset=(i-1)%3-1
			local spike=part(bed,Vector3.new(.28,.28,.1),Color3.fromRGB(111,78,50),Enum.Material.Wood)
			local base=(axis*CFrame.new(offset*(1+row*.60),-2.6,-row*3.7)).Position
			local direction=(axis.LookVector*.57+Vector3.yAxis+axis.RightVector*(offset*.27)).Unit
			local length=2.3+row*.36
			spike.CFrame=CFrame.lookAt(base,base+direction)
			game:GetService("TweenService"):Create(spike,TweenInfo.new(.16),{
				Size=Vector3.new(.28,.28,length),CFrame=CFrame.lookAt(base+direction*length/2,base+direction*(length+1))}):Play()
		end
		game:GetService("Debris"):AddItem(bed,msg.duration)
		return
	end
	if id=="ObitoDimension" or id=="ObitoTravel" or id=="ObitoVortex" then
		Warp.play({id=if id=="ObitoTravel" then "KamuiArrive" else "ObitoVortex",character=msg.character,
			origin=msg.origin,position=msg.position,victim=msg.victim,duration=msg.duration,at=workspace:GetServerTimeNow()})
		return
	end
	local folder=Instance.new("Folder");folder.Name=id;folder.Parent=workspace
	local pieces:{Part}={}
	local orbit=id=="ObitoBarrier" or id=="ObitoCapture"
	local count=if orbit then 9 elseif id=="ObitoShuriken" then 4 elseif id=="ObitoChains" then 6 elseif id=="ObitoRanbu" then 8 else 1
	for i=1,count do
		local item:Part
		if id=="ObitoShuriken" then
			item=part(folder,Vector3.new(.65,.12,1.45),Color3.fromRGB(56,55,70),Enum.Material.Metal)
		elseif id=="ObitoChains" then
			item=part(folder,Vector3.new(.38,.24,1.4),Color3.fromRGB(66,48,69),Enum.Material.Metal)
		elseif id=="ObitoRanbu" or id=="ObitoBarrier" then
			item=part(folder,Vector3.one*(if orbit then 2.1 else 2.8),Color3.fromRGB(255,91+8*i,37),Enum.Material.Neon)
			item.Shape=Enum.PartType.Ball;item.Transparency=.42
			local flame=Instance.new("Fire");flame.Size=if orbit then 7 else 5;flame.Heat=4;flame.Parent=item
		else
			item=part(folder,Vector3.new(.42,.42,if orbit then 3.3 else 4.8),Color3.fromRGB(112,74,49),Enum.Material.Wood)
		end
		table.insert(pieces,item)
	end
	local from:Vector3=msg.origin
	local to:Vector3=msg.position
	local delta=to-from
	local direction=if delta.Magnitude>.01 then delta.Unit else Vector3.zAxis
	local age=0
	local conn:RBXScriptConnection
	local function update(dt:number)
		age+=dt
		if age>=msg.duration or not msg.character.Parent or (orbit and (not msg.victim or not msg.victim.Parent)) then folder:Destroy();return end
		local progress=age/math.max(.01,msg.duration)
		local point=if orbit then msg.victim:GetPivot().Position else from:Lerp(to,progress)
		local facing=CFrame.lookAt(point,point+direction)
		for i,item in pieces do
			local angle=2*math.pi*i/count
			if orbit then
				local radius=if id=="ObitoBarrier" then 3.7 else 1.55
				item.CFrame=CFrame.new(point)*CFrame.Angles(0,angle+age*.5,0)*CFrame.new(0,-.45,-radius)*CFrame.Angles(-1.1,0,.3)
			elseif id=="ObitoShuriken" then
				item.CFrame=facing*CFrame.Angles(0,age*24+angle,0)*CFrame.new(.13,0,-.63)
			elseif id=="ObitoRanbu" then
				item.CFrame=facing*CFrame.Angles(0,0,angle+age*12)*CFrame.new(1+3*progress,0,-i*.3)
			elseif id=="ObitoChains" then item.CFrame=facing*CFrame.new(0,0,i*.95)*CFrame.Angles(0,0,angle)
			else item.CFrame=facing end
		end
	end
	conn=Run.PreRender:Connect(update)
	folder.Destroying:Once(function() conn:Disconnect() end)
	update(0)
end
return Effects
