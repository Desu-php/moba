--!strict
local Shapes = require("../src/shared/Abilities/AimShapes")
local Fire = require("../src/shared/Abilities/SasukeFireRules")
local Bomb = require("../src/shared/Abilities/KuramaBombRules")
local Units = require("../src/shared/Abilities/WorldUnits")
local n = 0
local function check(ok: boolean, id: string)
	assert(ok,id)
	n += 1
end

for _,id in {"SasukeFireball","ItachiFire","ItachiBlackFire","ObitoFire","GreatFireFront","GreatFireLine"} do
	check(Shapes.directional(id) and Shapes.breath(id),id)
end
for _,id in {"GuySenpu","GuyJump","KcmDash","Enton","KakashiEarthWall","ItachiTsukuyomi","RasenshurikenThrow","ObitoTravel","ObitoChains","GuyTiger"} do
	check(not Shapes.directional(id),"Never project an out-of-range destination or unit: "..id)
end
for _,id in {"PhoenixFlowers","ItachiPhoenix"} do
	local fan = assert(Shapes.fan(id))
	check(fan.length==Units.toStuds(1000) and fan.halfAngle==math.rad(Fire.PhoenixSpread),id)
end
local flight = Bomb.new()
while not Bomb.step(flight,false) do end
for _,id in {"KuramaHead","KuramaBomb"} do
	local lane = assert(Shapes.lane(id))
	check(lane.finish==Units.toStuds(Bomb.Spawn+flight.steps*Bomb.Step),id)
	check(lane.radius==Units.toStuds(Bomb.Contact),id)
end
for _,id in {"ZabuzaWave","ShuraCannon","ObitoWoodSpear","YasakaVolley","LimboPush","ReceiverThrow"} do
	local lane = assert(Shapes.lane(id))
	check(Shapes.directional(id) and lane.radius>0 and lane.finish>lane.start,id)
end
check(Shapes.outerRadius("RikudoHY")<Shapes.outerRadius("RikudoHZ"),"expansion")
check(Shapes.caption("GuySenpu","Point",1)=="Рывок","dash")
check(Shapes.caption("KakashiWaterWall","Point",1)=="Стена","wall")
check(Shapes.caption("ItachiPhoenix","Point",1)=="Веер","cone")
check(Shapes.caption("RikudoHZ","Point",1)=="Область","area")
check(Shapes.caption("BanshoTenin","Enemy",0)=="Враг или союзник","pull targets either team")
print("AimShapes PASS",n)
