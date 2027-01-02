--!strict
local Profile=require("../src/shared/Game/AccountProfile")
local now=1798761599
local function result(id:string, at:number,mode:string):Profile.Batch
	local e:Profile.Entry={
		userId=17,hero="Neji",won=true,draw=false,kills=0,deaths=1,assists=4,
		eligible=true,damage=800,objectives=1,defense=2,distinct=3,
	}
	return {matches={{id=id,at=at,mode=mode,entry=e}},changes={}}
end

local old={version=1,accountXP=590,coins=110,mastery={Neji=400},modes={Arena={games=5,wins=1}},
	preferences={favoriteHero="Neji",settings={MeleeButtonSize="Large"}},receipts={old=now-100}}
local p=Profile.migrate(old)
assert(p.version==2 and p.progress.xp==590 and p.progress.mastery.Neji==400 and p.progress.coins==110)
assert(p.preferences.favoriteHero=="Neji" and p.preferences.settings.MeleeButtonSize=="Large")
assert(p.modes.Arena.games==5 and p.modes.SingleLane.games==0 and old.version==1)
assert(not pcall(Profile.migrate,{version=3}) and not pcall(Profile.migrate,{version=2}))
assert(not pcall(Profile.migrate,{version=1,coins=-1}) and not pcall(Profile.migrate,"broken"))
assert(Profile.apply(p,result("old",now-100,"Arena")).modes.Arena.games==5)
print("PASS v1 migration preserves settings, mastery and receipts, incompatible data rejected")

local valley=result("server-a/1",now,"SingleLane")
local arena=result("server-b/1",now+1,"Arena")
local a=Profile.apply(p,valley)
local b=Profile.apply(p,arena)
assert(p.progress.coins==110 and p.modes.SingleLane.games==0)
-- Both callbacks ran against the same stale read. Whichever loses retries on
-- the winner's actual value. Repeat after an ambiguous connection loss.
local ab=Profile.apply(a,arena)
local ba=Profile.apply(b,valley)
local redelivered=Profile.apply(Profile.apply(ab,valley),arena)
for _,saved in {ab,ba,redelivered} do
	assert(saved.modes.SingleLane.games==1 and saved.modes.SingleLane.assists==4 and saved.modes.Arena.games==6)
	assert(saved.progress.xp==910 and saved.progress.coins==260 and saved.progress.mastery.Neji==560)
	assert(#saved.history==2 and saved.history[1].id=="server-b/1")
	local view=Profile.snapshot(saved,now+1,"server-a/1",1)
	assert(view.result.accountXP==160 and view.result.heroXP==80 and #view.result.unlocks==3)
	assert(view.history[1].id==nil and view.receipts==nil and view.daily[2].value==160)
	assert(Profile.snapshot(saved,now+1,"unrelated/1",1).result==nil)
end
print("PASS two servers, lost ACK, same numeric round on different servers, midnight and duplicate delivery")

local function equip(id:string,t:number):Profile.Batch
	return {matches={},changes={Equip={key="Equip",hero="",value=id,at=t}}}
end
local cosmetic=Profile.apply(ab,equip("Flame",now))
assert(cosmetic.progress.coins==20 and cosmetic.progress.equipped=="Flame")
assert(Profile.apply(cosmetic,equip("Wind",now+1)).progress.coins==20)
local plain=Profile.apply(cosmetic,equip("Plain",now+2))
assert(Profile.apply(plain,equip("Flame",now)).progress.equipped=="Plain")
assert(Profile.apply(plain,equip("Flame",now+3)).progress.coins==20)
assert(Profile.apply(plain,equip("Obito/30",now+4)).progress.equipped=="Plain")
print("PASS stale cosmetic edits, concurrent spending, repeat equip, no double charge")

local current=ab
for i=1,140 do current=Profile.apply(current,result("m"..i,now+100*i,"SingleLane")) end
local replay=Profile.apply(current,valley)
assert(#replay.history==12 and not replay.receipts["server-a/1"] and replay.through>=now)
assert(replay.modes.SingleLane.games==141 and replay.progress.coins==current.progress.coins)
local refused=result("inactive",now+20000,"Arena")
refused.matches[1].entry.eligible=false
assert(Profile.apply(current,refused).modes.Arena.games==6)
assert(Profile.apply(current,result("other",now+20000,"Classic")).progress.xp==current.progress.xp)
print("PASS bounded history, very old replay rejected, no AFK/Classic entry")

local delayed=result("unseen/1",now+25,"Arena")
local journal=Profile.stage(current,delayed,17)
local serial=Profile.commit(journal,delayed,17,{})
assert(serial.modes.Arena.games==7 and current.modes.Arena.games==6 and not serial.pending)
assert(Profile.apply(serial,delayed).modes.Arena.games==7)
assert(Profile.apply(serial,result("server-a/1",now+25000,"SingleLane")).modes.SingleLane.games==141)
local legacy:any=table.clone(current)
legacy.retired,legacy.sealed=nil,nil
assert(Profile.apply(legacy,valley).modes.SingleLane.games==141)
assert(not pcall(Profile.stage,legacy,valley,18))
assert(not pcall(Profile.migrate,{version=1}))
assert(not pcall(Profile.migrate,{version=2,progress=false}))
local corrupt:any=table.clone(current)
corrupt.pending={matches="broken",changes={}}
assert(not pcall(Profile.migrate,corrupt))
print("PASS delayed unseen award after 140 games, legacy watermark, duplicate ID, corrupt journal and wrong owner")

local rejected=Profile.apply(cosmetic,equip("Ice",now+50))
rejected.progress.coins=200
local retry=Profile.apply(rejected,equip("Ice",now+50))
assert(not retry.progress.purchased.Ice and retry.progress.coins==200)
print("PASS rejected purchase cannot spend a later balance after ambiguous ACK")

for i=141,665 do current=Profile.apply(current,result("m"..i,now+100*i,"SingleLane")) end
local function size(entries:{[string]:number}):number
	local n=0
	for _ in entries do n+=1 end
	return n
end
assert(size(current.receipts)==128 and size(current.retired)==512 and current.sealed>now)
assert(Profile.apply(current,valley).progress.xp==current.progress.xp)
local rolling=table.clone(current)
rolling.through+=100
local upgraded=Profile.migrate(rolling)
assert(upgraded.sealed==rolling.through and next(upgraded.retired)==nil)
print("PASS bounded 640 identifiers, old replay with original time, mixed v2 watermark")

local uncertain=Profile.stage(current,valley,17)
local checked=Profile.commit(uncertain,{matches={},changes={}},17,{})
assert(not checked.pending and checked.review and #checked.review==1)
assert(checked.review[1].id=="server-a/1" and checked.review[1].at==now)
local repeated=Profile.commit(checked,valley,17,{})
assert(repeated.review and #repeated.review==1 and repeated.progress.xp==current.progress.xp)
assert(repeated.progress.coins==current.progress.coins)
local public:any=Profile.snapshot(repeated,now,nil,nil)
assert(public.review==nil)
for i=2,16 do repeated=Profile.commit(repeated,result("sealed"..i,now,"Arena"),17,{}) end
assert(not pcall(Profile.commit,repeated,result("overflow",now,"Arena"),17,{}))
assert(repeated.review and #repeated.review==16)
local kept=false
for _,r in repeated.review do if r.id=="server-a/1" and r.at==now then kept=true end end
assert(kept)
print("PASS old pending evidence survives sealed window, idempotent review, no credit, overflow keeps prior rows")
