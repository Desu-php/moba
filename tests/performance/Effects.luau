--!nocheck
-- Luau CLI. The mock records every input to the renderer including rejected
-- decorations. It doesn't charge GPU or engine property-write costs.
local function identity(x) return x end
local require=identity
local time,step=0,nil
local game={ReplicatedStorage={Shared={Combat={CombatCameraRules={}}}}}
function game:GetService()
	return {RenderStepped={Connect=function(_,fn) step=fn end}}
end
local workspace={GetServerTimeNow=function() return time end}
local created,freed=0,0
local Instance={}
function Instance.new(kind)
	local p={kind=kind}
	if kind~="Folder" then created+=1 end
	function p:Destroy() assert(not self.gone); self.gone=true; freed+=1 end
	function p:Clone() return Instance.new(self.kind) end
	return p
end
local Enum={PartType={Block=0,Ball=1,Cylinder=2},Material={Neon=1,SmoothPlastic=2}}
local Core=(function()
-- CORE_SOURCE
end)()
local owner={Parent=true}
local template=Instance.new("MeshPart")
for cycle=1,4 do
	local count=0
	Core.play(owner,time,1,function(_,scope)
		for i=1,720 do
			local part=assert(scope:part(tostring(i),false,if i%3==0 then template else nil))
			assert(not part.gone and part.Parent and part.kind==(if i%3==0 then "MeshPart" else "Part"))
			count+=1
		end
		assert(not scope:part("dust",true))
	end)
	step()
	assert(count==720 and Core.count()==720)
	time+=1.1
	if cycle%2==0 then Core.cancel(owner) end
	step()
	assert(Core.count()==0 and created-freed-1<=Core.MaxParts)
end
print("PASS 4 mixed FX pool lifecycles | 720 mandatory, retained",created-freed-1)

local Vector3={new=vector.create,zero=vector.zero,one=vector.one,yAxis=vector.create(0,1,0)}
local Color3={fromRGB=vector.create}
local mul={__mul=function(frame,axis) frame.axis=axis;return frame end}
local CFrame={new=function(p) return {p=p} end,Angles=vector.create,
	lookAt=function(p,q) return setmetatable({p=p,q=q},mul) end}
local pending
local script={Parent={Core={visible=function() return true end,
	play=function(_,_,_,fn) pending=fn end},KirinMesh={}}}
local old=(function()
-- BASE_SOURCE
end)()
local new=(function()
-- NEXT_SOURCE
end)()
local function burst(module,power)
	module.burst(owner,vector.create(7,5,2),power,0)
	local scope={parts={},calls=0}
	function scope:part(key,decorative)
		self.calls+=1
		if not self.parts[key] and self.refuse and decorative then return end
		self.parts[key]=self.parts[key] or {}
		return self.parts[key]
	end
	return pending,scope
end
local totalA,totalB=0,0
for _,power in {.5,1,2} do
	for _,fps in {30,60,120} do
		for _,refuse in {false,true} do
			local a,sa=burst(old,power)
			local b,sb=burst(new,power)
			for stepId=0,math.ceil((.5+.1*power)*fps)-1 do
				local age=stepId/fps
				sa.refuse=refuse and age<.21
				sb.refuse=sa.refuse
				a(age,sa)
				b(age,sb)
				for key,prior in sa.parts do
					local part=assert(sb.parts[key],key)
					for _,field in {"Color","Material","Shape","Size","Transparency"} do
						assert(prior[field]==part[field],key.." "..field)
					end
					if prior.CFrame then
						for _,field in {"p","q","axis"} do assert(prior.CFrame[field]==part.CFrame[field],key) end
					else assert(not part.CFrame) end
				end
				for key in sb.parts do assert(sa.parts[key]) end
			end
			totalA+=sa.calls
			totalB+=sb.calls
		end
	end
end
assert(totalA>totalB)
print("PASS 18 burst traces | 30/60/120 Hz, partial budgets, matching geometry | part requests",totalA,totalB)
