--!strict
local Game = require("../src/shared/Game/TreeRun")
for _,fps in {15,30,60,120} do
	local s=Game.new()
	for i=1,60 do Game.step(s,1/fps) end
	assert(s.distance==0 and not s.failed,"wait safely until first input")
	Game.jump(s)
	for i=1,2*fps do Game.step(s,1/fps) end
	assert(s.failed and s.score==1,"unattended runner should hit first shuriken")
	Game.jump(s)
	assert(not s.failed and s.score==0 and s.started)
	for i=1,45*fps do
		local x=s.distance+Game.x
		local idx=math.floor((x+12)/Game.stride)
		local left,len,_,trap=Game.platform(idx)
		if s.ground and ((trap and x >= trap-39 and x < trap) or x >= left+len-22) then
			Game.jump(s)
		end
		Game.step(s,1/fps)
		assert(not s.failed,"unreachable obstacle at "..x.." for "..fps.."fps")
	end
	assert(s.score >= 25)
end
print("PASS TreeRun: retry and 25+ crowns at 15–120 fps")
