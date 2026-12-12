-- Run in Studio with the client modules from the current map. Sample actual
-- vertices, since a wrist can be above ground while the fingertips clip.
local controllers=game.StarterPlayer.StarterPlayerScripts.Client.Controllers
local view=require(controllers.NagatoCreatureView)
local sculpt=require(controllers.NagatoSculpt)
local contact=require(game.ReplicatedStorage.Shared.Abilities.NagatoDefinitions).StatueContact
local scale=1.68
local surfaces,joints,parents={},{},{}
require(controllers.NagatoCreatureArt).draw("RinneStatue",function(name,parent,at)
	local joint=Instance.new("Motor6D")
	joint.Name=name
	joint.C0=CFrame.new(at*scale)
	table.insert(joints,joint)
	parents[name]=parent
	surfaces[name]=sculpt.surface()
	return surfaces[name]
end)
local frames={Root=CFrame.new(0,7,0)}
local count=0
local function sample(age,cast,range)
	view.pose("RinneStatue",joints,age*3.3,0,age,cast,0,range)
	for _,joint in joints do
		frames[joint.Name]=frames[parents[joint.Name]]*joint.C0*joint.Transform
	end
	for _,side in {-1,1} do
		local key="GedoHand"..side
		local lowest=math.huge
		for _,point in surfaces[key].points do
			local p=frames[key]*(point*scale)
			assert(p.X*side>0,"Hands cross")
			lowest=math.min(lowest,p.Y)
		end
		assert(lowest>=-.005,"Hand penetrates the ground")
		if age>=contact and age<=contact+.18 then assert(lowest<.015,"Hand lifts during contact") end
		if age==contact*.56 then assert(lowest>4,"Wind-up too low") end
	end
	count+=1
end
for _,range in {4,8,12.5} do
	for _,dragon in {true,false} do
		for frame=0,120 do
			local age=frame/60
			sample(age,if dragon then age else 100,range)
		end
		sample(contact,if dragon then contact else 100,range)
		sample(contact*.56,if dragon then contact*.56 else 100,range)
	end
end
for _,joint in joints do joint:Destroy() end
return count
