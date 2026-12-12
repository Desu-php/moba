-- Sample the moving rig in Studio, including its transition into a strike.
local controllers=game.StarterPlayer.StarterPlayerScripts.Client.Controllers
local view=require(controllers.NagatoCreatureView)
local sculpt=require(controllers.NagatoSculpt)
local contact=require(game.ReplicatedStorage.Shared.Abilities.NagatoDefinitions).StatueContact
local scale=1.68
local joints,parents,surfaces={},{},{}
require(controllers.NagatoCreatureArt).draw("WalkingStatue",function(name,parent,at)
	local j=Instance.new("Motor6D")
	j.Name=name
	j.C0=CFrame.new(at*scale)
	table.insert(joints,j)
	parents[name]=parent
	surfaces[name]=sculpt.surface()
	return surfaces[name]
end)
local frames={Root=CFrame.new(0,7,0)}
local function lowest(key)
	local y=math.huge
	for _,point in surfaces[key].points do
		y=math.min(y,(frames[key]*(point*scale)).Y)
	end
	return y
end
local peaks={[-1]=0,[1]=0}
local count=0
local function sample(phase,speed,age)
	view.pose("WalkingStatue",joints,phase,speed,age,age,0,12.5,phase)
	for _,j in joints do
		frames[j.Name]=frames[parents[j.Name]]*j.C0*j.Transform
	end
	local planted=false
	for _,d in {-1,1} do
		local sole=lowest("StatueFoot"..d)
		assert(sole>=-.005,"foot below ground")
		if sole<.01 then planted=true end
		peaks[d]=math.max(peaks[d],sole)
		local hand=lowest("GedoHand"..d)
		assert(hand>=-.005,"hand below ground")
		if age==contact then assert(hand<.015 and sole<.01,"contact") end
	end
	assert(planted,"no support foot")
	count+=1
end
for i=0,120 do
	local phase=i*math.pi/60
	sample(phase,1,100)
	sample(phase,.5,100)
	sample(phase,0,100)
	sample(phase,1,contact)
	sample(phase,1,i/60)
end
assert(peaks[-1]>1 and peaks[1]>1,"both feet must lift")
for _,j in joints do j:Destroy() end
return count
