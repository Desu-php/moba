--!strict
-- One permitted track. Regions have silent margins to survive audio transcoding.
local regions:{[string]:{number}}={
 ItachiBind={0.115,1.5312},
 ItachiBlackFire={1.6912,4.4652},
 ItachiCrow={4.6252,6.3596},
 ItachiDark={6.5196,9.6338},
 ItachiEye={9.7938,11.6624},
 ItachiFire={11.8224,14.0437},
 ItachiFlame={14.2037,16.9985},
 ItachiJump={17.1585,19.3065},
 ItachiLoop={19.4665,22.0884},
 ItachiMirror={22.2484,25.439},
 ItachiPaper={25.599,29.1066},
 ItachiPhoenix={29.2666,31.3948},
 ItachiSeal={31.5548,33.9855},
 ItachiSusanoo={34.1455,37.0253},
 ItachiTsuki={37.1853,46.7101},
 ItachiUtakata={46.8701,49.5166},
 ItachiYasaka={49.6766,50.8835},
 ItachiYata={51.0435,53.0847},
 }
regions.ItachiRibs=regions.ItachiSusanoo
regions.ItachiExtinguish=regions.ItachiEye
return table.freeze({uri="rbxassetid://84591934473492",regions=table.freeze(regions)})
