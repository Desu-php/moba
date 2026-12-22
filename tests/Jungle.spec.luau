--!strict
local R = require("../src/shared/Game/JungleRules")
local count = 0
local function check(name: string, value: boolean) assert(value, name); count += 1 end
local c = R.new()
check("idle initially", c.mode == "Idle")
local function step(now:number,home:number,eligible:boolean,range:number,active:boolean?):string
	return R.step(c,now,active~=false,home,eligible,range,30,2.4)
end
check("no activity before match",step(0,0,true,4,false)=="Stopped" and c.mode=="Idle")
check("passing through without damage is safe",step(1,0,true,4)=="Idle")
check("damage wakes the entire camp",R.provoke(c,1) and step(1,0,true,4)=="Chasing")
check("leash inclusive",step(2,30,true,30)=="Chasing" and c.patience==1)
check("brief boundary exit is recoverable",step(2.6,12,true,31)=="Chasing" and c.patience<.75)
local before=c.patience
check("additional hits cannot reset patience",R.provoke(c,2.6) and c.patience==before)
check("return to bounds restores patience",step(3.3,15,true,20)=="Chasing" and c.patience==1)
check("short loss of sight",step(3.9,20,false,0)=="Chasing" and math.abs(c.patience-.75)<1e-6)
check("losing target expires chase",step(5.7,20,false,0)=="Returning" and c.patience==0)
check("no mid-reset aggro",not R.provoke(c,6) and step(6,11,true,4)=="Returning")
check("progressive capped healing",R.heal(40,100,.5,.35)==57.5 and R.heal(90,100,1,.35)==100)
check("home restores idle",step(7,3,true,4)=="Idle" and c.patience==1)
check("new damage only",step(7.5,1,true,3)=="Idle" and R.provoke(c,7.5))
check("monster far outside leash resets earlier",step(8.7,61,true,29)=="Returning")
check("cleans up return",step(9,2,false,0)=="Idle")
local first,a=R.priority(true,true,true,5)
local second,b=R.priority(true,true,false,4.8)
check("minor jitter keeps current target",first==second and a<b)
check("nearest recent attacker wins",select(2,R.priority(true,true,false,3))<a)
check("prefer in-bounds aggressor",R.priority(false,true,true,1)>first)
check("old attacker loses priority to recent one",R.priority(true,false,true,1)>first)
R.die(c, 10, 45)
check("death cooldown", c.mode == "Dead" and c.respawnAt == 55)
R.die(c, 40, 45)
check("duplicate death no extension", c.respawnAt == 55)
check("not due early", step(54.999,0,false,0) == "Dead")
check("due exactly", step(55,0,false,0) == "Spawn")
check("terminal blocks due respawn", step(1000,0,false,0,false) == "Stopped")
check("no wake after death",not R.provoke(c,50))
check("independent camp", R.new().mode == "Idle" and c.mode == "Dead")
check("neutral vs active", R.hostile(true, false, false, true))
check("active vs neutral", R.hostile(false, true, true, false))
check("neutral vs neutral denied", not R.hostile(true, true, false, false))
check("neutral vs inactive denied", not R.hostile(true, false, false, false))
check("inactive vs neutral denied", not R.hostile(false, true, false, false))
check("ordinary hostility untouched", not R.hostile(false, false, true, true))
local function stats(tier:number,hp:number,damage:number,slot:number,elapsed:number,wantHP:number,wantDamage:number)
	local h,d=R.memberStats(tier,hp,damage,slot,elapsed)
	check("member "..tier.."/"..slot.." at "..elapsed,h==wantHP and d==wantDamage)
end
stats(1,82,8,1,0,148,20)
stats(1,80,8,2,0,46,9)
stats(2,110,10,1,0,165,20)
stats(2,114,10,2,179.99,55,9)
stats(2,114,10,2,180,72,10)
stats(3,245,19,1,180,485,42)
stats(3,265,21,1,9999,1415,91)
stats(4,3200,64,1,300,3200,64)
stats(5,6400,105,1,720,6400,105)
check("poison",R.attackPower(1,2)==5 and R.attackPower(4,11)==11)
for _,size in {1,3,4} do
	local hp,mp=R.recovery(1,size,false)
	local spiritHP,spiritMP=R.recovery(3,size,true)
	check("full pack "..size,math.abs(hp*size-.03)<1e-8 and math.abs(mp*size-.04)<1e-8)
	check("spirit "..size,spiritHP==hp and math.abs(spiritMP*size-.12)<1e-8)
end
local bossHP,bossMP=R.recovery(4,1,false)
check("boss recovery",bossHP==.055 and bossMP==.065)
for blue=0,5 do
	for red=0,5 do
		check("valley objective "..blue.."v"..red,R.valleyBoss(blue,red)==(math.min(blue,red)>=2))
	end
end
for _,wave in {{85,325},{105,400},{130,500},{150,575},{170,650}} do
	local gold,xp=wave[1],wave[2]
	for _,pack in {{1,3,.3},{3,1,.4},{4,1,1}} do
		local paidGold,paidXP=0,0
		for slot=1,pack[2] do
			local grant=R.reward(pack[1],gold,xp,slot,pack[2],true)
			check("positive per animal",grant.Gold>0 and grant.XP>0)
			paidGold+=grant.Gold
			paidXP+=grant.XP
		end
		check("one valley budget per camp",paidGold==math.round(gold*pack[3]) and paidXP==math.round(xp*pack[3]))
	end
	check("classic boss unchanged",R.reward(4,gold,xp,1,1,false).Gold==2*gold)
end
print("PASS Jungle: " .. count .. " assertions")
