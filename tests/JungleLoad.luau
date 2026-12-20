--!strict
-- Pure simulation only. Run luau.exe both normally and with --codegen.
-- No claims about engine physics, sight queries or live network latency.
local Rules=require("../src/shared/Game/JungleRules")
local samples:{number}={}
local baseline:number?=nil
local campCount,ticks,threats=14,4000,10
for pass=1,6 do
	local camps:{Rules.Camp}={}
	for _=1,campCount do table.insert(camps,Rules.new()) end
	local start=os.clock()
	local hash,resets=0,0
	for i=1,ticks do
		local now=i*.15
		for j,c in camps do
			local phase=(i+j*3)%64
			if phase==1 then assert(Rules.provoke(c,now)) end
			if c.mode=="Chasing" then
				local group,score=math.huge,math.huge
				for who=1,threats do
					local gap=(who*7+j*11+i)%34
					local g,s=Rules.priority(gap<=27,who%4~=0,who==1,gap)
					if g<group or (g==group and s<score) then group,score=g,s end
				end
				hash+=group*100+score
			end
			local before=c.mode
			local state=Rules.step(c,now,true,if phase>=58 or phase==0 then 1 else 13,phase<=32,
				if phase>=16 and phase<=20 then 30 else 12,27,2.4)
			assert(c.patience>=0 and c.patience<=1)
			if before=="Chasing" and state=="Returning" then
				resets+=1
				assert(c.patience==0 and phase==48)
			end
			hash+=math.round(c.patience*100)
		end
	end
	local ms=(os.clock()-start)*1000
	assert(resets>=campCount*60)
	if baseline then assert(hash==baseline) end
	baseline=hash
	if pass>1 then table.insert(samples,ms) end
end
table.sort(samples)
print("PASS Jungle load",campCount*ticks,"ticks, median (ms)",samples[3],"checksum",baseline)
