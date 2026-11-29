--!strict
local Collision=require(script.Parent.SummonCollision)
local Rig={}
function Rig.build(kind:string,small:boolean):Model
	local model=Instance.new("Model")
	local root=Instance.new("Part");root.Name="HumanoidRootPart";root.Anchored=true;root.CanCollide=false;root.CanTouch=false;root.Transparency=1
	local scale=if small then .62 else 1
	root.Size=(if kind=="RinneStatue" then Vector3.new(7,14,5) elseif kind=="RinneBird" then Vector3.new(4,3,6) else Vector3.new(4,4,7))*scale
	root.Parent=model;model.PrimaryPart=root
	local hp=Instance.new("Humanoid");hp.RequiresNeck=false;hp.BreakJointsOnDeath=false;hp.DisplayDistanceType=Enum.HumanoidDisplayDistanceType.None;hp.Parent=model
	local size=root.Size
	local offset=CFrame.identity
	if kind=="RinneCentipede" then
		size=Vector3.new(2.6,2,10.5)
		offset=CFrame.new(0,0,1.6)
	elseif kind=="RinnePanda" then
		size=Vector3.new(4,6,3.6)
	elseif kind=="RinneCrab" then
		size=Vector3.new(4.2,2.6,4.3)
	end
	Collision.Hull(model,root,size,offset)
	return model
end
return Rig
