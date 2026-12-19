--!strict
-- Cast points and damage footprints differ. Only skills which consume a
-- heading (never a destination or a unit) may project an outlying click.
local Fire = require("./SasukeFireRules")
local Units = require("./WorldUnits")
local Bomb = require("./KuramaBombRules")
local Shapes = {}
type Lane = {start: number, finish: number, radius: number}
type Fan = {length: number, halfAngle: number}
local function lane(first: number, last: number, radius: number): Lane
	return {start=Units.toStuds(first), finish=Units.toStuds(last), radius=Units.toStuds(radius)}
end
local function fan(length: number, degrees: number): Fan
	return {length=Units.toStuds(length), halfAngle=math.rad(degrees)}
end
local bomb = lane(Bomb.Spawn, Bomb.Spawn + math.ceil((Bomb.Range-Bomb.new().stop)/Bomb.Step)*Bomb.Step, Bomb.Contact)
local lanes: {[string]: Lane} = {
	ZabuzaWave=lane(100,1025,400), ForestAdvance=lane(30,750,220),
	LimboPush=lane(30,510,900), SwordCleave=lane(0,2800,250),
	ReceiverThrow=lane(20,800,150), ShuraCannon=lane(75,2000,80),
	ObitoWoodSpear=lane(0,1000,100), ObitoRanbu=lane(69,1679,350),
	YasakaVolley=lane(0,900,140+90), YasakaWide=lane(0,900,180*math.sin(math.rad(80))+90),
	KuramaBomb=bomb, KuramaHead=bomb, Enton=lane(150,1150,150),
}
local phoenix = fan(1000, Fire.PhoenixSpread)
local fans: {[string]: Fan} = {
	PhoenixFlowers=phoenix, ItachiPhoenix=phoenix, ItachiJump=fan(1000,35),
	EntonMagatama=fan(1600,50), ObitoShuriken=fan(1500,15), DragonFlames=fan(1470,25),
}
local breath: {[string]: boolean} = {
	ObitoFire=true, ItachiFire=true, ItachiBlackFire=true, SasukeFireball=true,
	GreatFireLine=true, GreatFireFront=true,
}
local expansion: {[string]: number} = {
	RikudoHY=636+4*58, RikudoHZ=636+4*116, CloneShuriken=750, RasenshurikenThrow=500,
}
function Shapes.outerRadius(id: string): number
	return Units.toStuds(expansion[id] or 0)
end
function Shapes.lane(id: string): Lane? return lanes[id] end
function Shapes.fan(id: string): Fan? return fans[id] end
function Shapes.breath(id: string): boolean return breath[id] == true end
function Shapes.directional(id: string): boolean
	return (lanes[id] ~= nil and id ~= "Enton") or fans[id] ~= nil or Shapes.breath(id)
		or id=="KakashiRaiden" or id=="NejiPalm"
end
function Shapes.caption(id: string, target: string, radius: number): string
	if id=="ObitoTravel" then return "Выход из Камуи" end
	if id=="BanshoTenin" then return "Враг или союзник" end
	if target=="Self" then return "Сразу" end
	if id=="GuyJump" or id=="GuySenpu" or id=="ChoOdama" or id=="KcmDash" then return "Рывок" end
	if id=="KakashiEarthWall" or id=="KakashiWaterWall" then return "Стена" end
	if id=="ObitoChains" or id=="Amenotejikara" then return "Цель или точка" end
	if id=="GuyTiger" then return "Волна и взрыв" end
	if id=="ShuraCannon" or id=="ReceiverThrow" or id=="ObitoWoodSpear" then return "До первой цели" end
	if id=="KuramaHead" or id=="KuramaBomb" or id=="KuramaCloneCombo" then return "Полёт и взрыв" end
	if lanes[id] or id=="KakashiRaiden" then return "По линии" end
	if fans[id] then return "Веер" end
	if Shapes.breath(id) or id=="NejiPalm" then return "По направлению" end
	if target=="Ally" then return "Союзник" end
	if target=="Enemy" then return "Противник" end
	if target=="Unit" then return "Боец" end
	if target=="Point" then return if radius > 0 then "Область" else "Точка" end
	return "Цель"
end
return table.freeze(Shapes)
