--!strict
local R=require("../src/shared/Abilities/KuramaBombRules")
assert(R.Mana==300 and R.Cooldown==100 and R.Charge==2.02)
local f=R.new()
for _=1,62 do assert(not R.step(f,false)) end
assert(f.steps==62 and R.step(f,false))
local c=R.new();assert(not R.step(c,true) and c.remaining==419 and c.stop==0)
for _=1,11 do assert(not R.step(c,true)) end
assert(c.steps==12 and R.step(c,true)) -- no repeated contact fuse reset
assert(R.damage(3500)==550 and R.damage(1000)==300)
local M=require("../src/shared/Abilities/NarutoMenu")
local context={rasengan=0,clones=0,gama=0,sageRank=0,kcmRank=0,level=22,sage=false,kcm=false,kurama=true,held=false,variant="",adult=false,meditation=0,phase="",enlarged=false,headReady=false,cloakCount=0,threeHead=false}
local entry=M.resolve(5,"Q",context);assert(entry and entry.id=="KuramaBomb")
context.kurama=false;assert(M.resolve(5,"Q",context)==nil)
context.kcm=true;local kcm=M.resolve(5,"Q",context);assert(kcm and kcm.id=="KcmCancel")
print("PASS KuramaBomb: source timing, flight, fuse, damage and form-only menu")
