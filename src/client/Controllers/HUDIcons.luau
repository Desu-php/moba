--!strict
local Naruto=require(game.ReplicatedStorage.Shared.Abilities.NarutoMenu)
local narutoArt: {draw:(GuiObject,string)->()}?=nil
local Icons = {}
local palettes: {[string]: Color3} = {
	Rasengan=Color3.fromRGB(32,133,190), Odama=Color3.fromRGB(23,92,178), Rasenshuriken=Color3.fromRGB(36,115,126), ShadowClones=Color3.fromRGB(183,104,39),
	Gamakichi=Color3.fromRGB(148,66,50), SageMode=Color3.fromRGB(186,96,42),
	KCM=Color3.fromRGB(198,151,34), CloneCommand=Color3.fromRGB(86,129,148),
	GamakichiOil=Color3.fromRGB(87,127,52), GamakichiChop=Color3.fromRGB(126,83,62),
	IronBlade=Color3.fromRGB(82,119,137), GuardianArmor=Color3.fromRGB(107,101,137),
	SwiftBoots=Color3.fromRGB(117,85,51), HealingPotion=Color3.fromRGB(91,144,82),
}
local obitoIcons:{[string]:string}={
 DragonFlames="PhoenixFlowers",GreatFireLine="SasukeFireball",GreatFireFront="SasukeFireball",AshConceal="ShadowClones",UchihaReturn="KakashiWaterWall",GunbaiGuard="GuardianArmor",
 ForestAdvance="KakashiEarthWall",FlowerForest="RinneChameleon",WoodClones="ShadowClones",WoodDragon="Aoda",CellRecovery="HealingPotion",
 MadaraEye="Sharingan",MadaraIllusion="SasukeGenjutsu",SusanooBones="SusanooRibs",YasakaVolley="EntonMagatama",MadaraSusanoo="Susanoo",
 PerfectSusanoo="CompleteSusanoo",SwordWaves="ChidoriEiso",SwordCleave="IronBlade",LimboPush="ShinraTensei",LimboBind="BanshoTenin",TengaiShinsei="NagatoChibaku",
 ObitoEye="Sharingan",ObitoIllusion="SasukeGenjutsu",ObitoFire="SasukeFireball",ObitoBarrier="GuardianArmor",
 ObitoGuardSelf="GuardianArmor",ObitoWood="KakashiEarthWall",ObitoWoodSpear="ReceiverThrow",ObitoCapture="RinneChameleon",ObitoVortex="KakashiKamui",
 ObitoMangekyo="KakashiMangekyo",ObitoDimension="KakashiShelter",ObitoPhase="KakashiRescue",ObitoTravel="KcmDash",ObitoShuriken="CloneShuriken",ObitoChains="BanshoTenin",
}
function Icons.draw(parent: GuiObject, id: string): Frame
 local original=id
 id=obitoIcons[id] or id
	local canvas=Instance.new("Frame"); canvas.Name="Icon"; canvas.Size=UDim2.fromScale(1,1)
	canvas.BackgroundColor3=palettes[id] or Color3.fromRGB(65,87,105); canvas.BorderSizePixel=0; canvas.Parent=parent
	if parent:GetAttribute("RoundArt") then
		canvas:SetAttribute("RoundArt",true)
		Instance.new("UICorner",canvas).CornerRadius=UDim.new(1,0)
	end
 if Naruto.allowed(original) or original=="GamakichiOil" or original=="GamakichiChop" then
  local tiles=require(script.Parent.NarutoIconData)
  if (tiles :: any)[original]~=nil then
   local renderer=narutoArt or require(script.Parent.AbilityIconAtlas).new(tiles)
   narutoArt=renderer;renderer.draw(canvas,original);return canvas
  end
 end
	if id:sub(1,6)=="Itachi" then require(script.Parent.ItachiIcons).draw(canvas,id);return canvas end
	if id:sub(1,4)=="Neji" then require(script.Parent.NejiIcons).draw(canvas,id);return canvas end
	if id:sub(1,6)=="Zabuza" then require(script.Parent.ZabuzaIcons).draw(canvas,id);return canvas end
	if id:sub(1,3)=="Guy" then require(script.Parent.GuyIcons).draw(canvas,id);return canvas end
	local gradient=Instance.new("UIGradient"); gradient.Rotation=65
	gradient.Color=ColorSequence.new(Color3.new(1,1,1),Color3.fromRGB(55,60,78)); gradient.Parent=canvas
	local function shape(name: string,x: number,y: number,w: number,h: number,round: boolean,rotation: number?): Frame
		local f=Instance.new("Frame"); f.Name=name; f.AnchorPoint=Vector2.new(.5,.5); f.Position=UDim2.fromScale(x,y); f.Size=UDim2.fromScale(w,h)
		f.BackgroundColor3=Color3.fromRGB(224,237,226); f.BorderSizePixel=0; f.Rotation=rotation or 0; f.Parent=canvas
		if round then local c=Instance.new("UICorner"); c.CornerRadius=UDim.new(1,0); c.Parent=f end
		return f
	end
	if id:sub(1,7)=="Kakashi" then
		if id=="KakashiKamui" or id=="KakashiSharingan" or id=="KakashiMangekyo" or id=="KakashiGenjutsu" or id=="KakashiShelter" or id=="KakashiRescue" then
			canvas.BackgroundColor3=Color3.fromRGB(65,40,47)
			shape("Eye",.5,.5,.82,.46,true)
			shape("Iris",.5,.5,.42,.42,true).BackgroundColor3=Color3.fromRGB(189,54,61)
			for i=1,3 do
				local a=i*math.pi*2/3
				local blade=id=="KakashiMangekyo"
				shape(if blade then "Blade" else "Tomoe",.5+math.cos(a)*.09,.5+math.sin(a)*.09,if blade then .085 else .10,if blade then .31 else .14,true,i*120+(if blade then 54 else 18)).BackgroundColor3=Color3.fromRGB(42,35,44)
			end
		elseif id=="KakashiRaikiri" or id=="KakashiClone" or id=="KakashiRaiden" or id=="KakashiKunai" then
			canvas.BackgroundColor3=Color3.fromRGB(49,108,148)
			shape("Spark",.54,.36,.17,.55,false,40);shape("Fork",.50,.5,.35,.10,false,-8);shape("Arc",.44,.66,.13,.46,false,30)
		elseif id=="KakashiNinken" or id=="KakashiPakkun" or id=="KakashiWolf" then
			canvas.BackgroundColor3=Color3.fromRGB(111,91,71)
			for i=1,4 do shape("Claw",.12+i*.15,.35+math.abs(i-2.5)*.058,.12,.17,true,(i-2.5)*13) end
			shape("Pad",.5,.65,.47,.32,true)
		elseif id=="KakashiEarthWall" or id=="KakashiDive" or id=="KakashiEmerge" then
			canvas.BackgroundColor3=Color3.fromRGB(117,84,62)
			for i=0,2 do shape("Stone",.23+i*.27,.58,.23,.46+(i%2)*.14,false) end
		else
			canvas.BackgroundColor3=Color3.fromRGB(46,125,154)
			for i=1,3 do shape("Wave",.25+i*.12,.24+i*.15,.44,.075,true,-24) end
		end
		return canvas
	end
	local nagato=require(game.ReplicatedStorage.Shared.Abilities.NagatoDefinitions).Spells[id]
	if nagato or id=="RinneganEye" then
		local dark=Color3.fromRGB(44,25,63)
		local iris=Color3.fromRGB(200,161,228)
		canvas.BackgroundColor3=dark
		if id=="RainTiger" then
			for j=1,5 do shape("Rain",.16+j*.105,.35+(j%2)*.14,.035,.29,false,-16).BackgroundColor3=iris end
			shape("Water",.5,.78,.53,.048,true).BackgroundColor3=iris
		elseif id=="RinneBird" or id=="BirdBombs" then
			for _,side in {-1,1} do shape("Wing",.5+side*.18,.43,.39,.12,true,side*29).BackgroundColor3=iris end
			shape("Body",.5,.53,.16,.40,true)
			if id=="BirdBombs" then shape("Bomb",.5,.80,.19,.19,true) end
		elseif id=="RinneHound" or id=="HoundSplit" then
			for i=1,3 do shape("Toe",.20+i*.15,.32,.13,.2,true) end
			shape("Paw",.5,.62,.48,.33,true).BackgroundColor3=iris
		elseif id=="RinneOx" or id=="RinneRhino" then
			shape("Head",.50,.59,.39,.48,true)
			if id=="RinneOx" then
				for _,d in {-1,1} do shape("Horn",.5+d*.24,.35,.14,.40,true,d*52).BackgroundColor3=iris end
			else shape("Horn",.50,.31,.14,.45,true,14).BackgroundColor3=iris end
		elseif id=="RinnePanda" then
			shape("Head",.5,.54,.64,.58,true)
			for _,d in {-1,1} do
				shape("Ear",.5+d*.24,.28,.20,.22,true).BackgroundColor3=iris
				shape("Eye",.5+d*.14,.5,.13,.12,true).BackgroundColor3=dark
			end
		elseif id=="RinneCrab" then
			shape("Shell",.5,.63,.49,.29,true)
			for _,d in {-1,1} do shape("Claw",.5+d*.27,.42,.20,.31,true,d*30).BackgroundColor3=iris end
		elseif id=="RinneCentipede" then
			for j=0,4 do
				local x=.20+j*.15;local y=.5+math.sin(j)*.09
				shape("Legs",x,y,.07,.46,false,12).BackgroundColor3=iris
				shape("Carapace",x,y,.18,.25,true)
			end
		elseif id=="RinneChameleon" or string.match(id,"^Chameleon") then
			shape("Reptile",.49,.54,.62,.28,true).BackgroundColor3=iris
			shape("Eye",.68,.4,.18,.18,true)
			shape("Tail",.24,.58,.31,.11,true,-41)
		elseif id=="RinneStatue" or id=="PhantomDragon" then
			for i=0,8 do shape("Eye",.29+(i%3)*.21,.25+math.floor(i/3)*.21,.14,.11,true).BackgroundColor3=iris end
		elseif id=="ReceiverStance" or id=="ReceiverThrow" then
			for i=1,3 do shape("Rod",.21+i*.14,.52,.07,.64,false,24) end
		elseif id=="ShuraCannon" then
			shape("Muzzle",.42,.56,.28,.51,false,48);shape("Beam",.68,.33,.1,.43,false,48).BackgroundColor3=iris
		elseif id=="KingOfHell" or id=="RinneRebirth" then
			shape("Crown",.5,.34,.56,.23,false)
			shape("Mask",.5,.56,.46,.45,true).BackgroundColor3=iris
			shape("Mouth",.5,.6,.29,.12,true).BackgroundColor3=dark
		elseif id=="SoulExtraction" then
			shape("Soul",.59,.33,.31,.38,true).BackgroundColor3=iris
			shape("Tether",.46,.59,.09,.48,false,27)
		else
			for i=1,5 do
				local w=(6-i)*.14
				shape("Rinnegan",.5,.5,w,w,true).BackgroundColor3=if i%2==1 then iris else dark
			end
			if id=="BanshoTenin" or id=="ShinraTensei" then
				for _,side in {-1,1} do
					local angle=side*(if id=="BanshoTenin" then 40 else -40)
					shape("Arrow",.5+side*.33,.45,.08,.23,false,angle)
					shape("Arrow",.5+side*.33,.55,.08,.23,false,-angle)
				end
			elseif id=="NagatoChibaku" then
				shape("GravityCore",.5,.5,.45,.45,true).BackgroundColor3=dark
			end
		end
		return canvas
	end
	local sasuke=require(game.ReplicatedStorage.Shared.Abilities.SasukeDefinitions).Spells[if id=="EternalMangekyo" then "Mangekyo" else id]
 if sasuke then
  canvas.BackgroundColor3=if sasuke.line=="SasukeFire" then Color3.fromRGB(177,66,31) elseif sasuke.line=="SasukeLightning" then Color3.fromRGB(51,105,169) else Color3.fromRGB(105,46,148)
  if id=="Enton" then
   for i=1,3 do shape("Flame",.25+i*.13,.52-i*.05,.08,.42,false,30).BackgroundColor3=Color3.fromRGB(26,12,35) end
   shape("ArrowShaft",.5,.55,.7,.07,false,-35)
   shape("ArrowTipA",.75,.35,.28,.07,false,10)
   shape("ArrowTipB",.76,.42,.28,.07,false,-80)
  elseif id=="EntonMagatama" then
   for i=1,3 do
    local a=i*math.pi*2/3;local x,y=.5+math.cos(a)*.25,.5+math.sin(a)*.25
    shape("Magatama",x,y,.25,.25,true).BackgroundColor3=Color3.fromRGB(25,12,34)
    shape("Tail",x+.08,y+.09,.12,.24,false,-30).BackgroundColor3=Color3.fromRGB(25,12,34)
    shape("Core",x-.025,y-.025,.08,.08,true)
   end
  elseif sasuke.line=="SasukeLightning" then
   shape("Bolt",.48,.35,.16,.5,false,32);shape("Bolt",.58,.65,.14,.43,false,32);shape("Cross",.5,.5,.45,.13,false)
  elseif sasuke.line=="SasukeFire" then
   shape("Flame",.5,.55,.48,.62,true,-15);shape("Tongue",.5,.25,.22,.4,false,28);shape("Core",.5,.65,.22,.3,true).BackgroundColor3=Color3.fromRGB(255,190,45)
  elseif sasuke.line=="SasukeSummon" then
   for i=1,6 do shape("Snake",.5+math.sin(i)*.18,.18+i*.1,.23,.22,true) end
  else
   shape("Eye",.5,.5,.8,.42,true);shape("Iris",.5,.5,.38,.38,true).BackgroundColor3=Color3.fromRGB(173,35,79);shape("Pupil",.5,.5,.13,.13,true).BackgroundColor3=Color3.fromRGB(15,10,24)
   if id=="Mangekyo" or id=="EternalMangekyo" then
    for i=1,3 do shape("MangekyoBlade",.5,.5,.34,.065,false,i*60).BackgroundColor3=Color3.fromRGB(15,10,24) end
    if id=="EternalMangekyo" then
     local ring=shape("EternalRing",.5,.5,.28,.28,true);ring.BackgroundTransparency=1
     local stroke=Instance.new("UIStroke");stroke.Color=Color3.fromRGB(15,10,24);stroke.Thickness=1;stroke.Parent=ring
    end
   else
    for i=1,3 do local a=i*math.pi*2/3;shape("Tomoe",.5+math.cos(a)*.13,.5+math.sin(a)*.13,.07,.07,true).BackgroundColor3=Color3.fromRGB(15,10,24) end
   end
  end
 elseif id=="Rasengan" or id=="SageRasenganStrike" then
		for i=1,4 do
			local r=shape("ChakraRing",.5,.5,.18+i*.14,.18+i*.14,true); r.BackgroundTransparency=1
			local stroke=Instance.new("UIStroke"); stroke.Color=Color3.fromRGB(159,232,255); stroke.Thickness=2; stroke.Parent=r
		end
		shape("Core",.5,.5,.22,.22,true); shape("Flow",.5,.5,.78,.045,false,-35)
	elseif id=="Odama" or id=="ChoOdama" or id=="RasenshurikenEnlarge" then
        local outer=shape("LargeAura",.5,.5,.91,.91,true); outer.BackgroundColor3=Color3.fromRGB(83,198,255); outer.BackgroundTransparency=.35
        shape("LargeCore",.5,.5,.72,.72,true).BackgroundColor3=Color3.fromRGB(224,252,255)
        for i=1,3 do
            local r=shape("CompressedFlow",.5,.5,.25+i*.16,.25+i*.16,true);r.BackgroundTransparency=1
            local stroke=Instance.new("UIStroke");stroke.Color=Color3.fromRGB(79,166,237);stroke.Thickness=2;stroke.Parent=r
        end
    elseif id=="RasenRenShuriken" or id=="CloneShuriken" or id=="KuramaCloneCombo" then
        for side=1,2 do
            local x=if side==1 then .28 else .72
            for i=0,3 do local a=i*math.pi/2;shape("TwinBlade",x+math.cos(a)*.13,.5+math.sin(a)*.13,.08,.3,false,45+i*90).BackgroundColor3=Color3.fromRGB(190,245,255) end
            shape("TwinCore",x,.5,.23,.23,true).BackgroundColor3=Color3.fromRGB(80,205,245)
        end
    elseif id=="SageRasenshuriken" or id=="Rasenshuriken" or id=="RasenshurikenThrow" or id=="MiniRasenshuriken" or id=="RikudoHY" or id=="RikudoHZ" then
        for i=0,3 do
            local a=math.pi*i/2
            local blade=shape("WindBlade",.5+math.cos(a)*.24,.5+math.sin(a)*.24,.15,.48,false,45+i*90)
            blade.BackgroundColor3=Color3.fromRGB(210,255,255)
        end
        shape("WindCore",.5,.5,.45,.45,true).BackgroundColor3=Color3.fromRGB(115,228,255)
        local core=shape("Core",.5,.5,.29,.29,true);core.BackgroundColor3=Color3.fromRGB(245,255,255)
    elseif id=="PlanetaryRasenganAim" or id=="PlanetaryRasengan" then
        canvas.BackgroundColor3=Color3.fromRGB(35,126,176)
        shape("Planet",.5,.5,.42,.42,true)
        for i=1,3 do local a=i*math.pi*2/3;shape("Satellite",.5+math.cos(a)*.32,.5+math.sin(a)*.32,.19,.19,true) end
        if id=="PlanetaryRasenganAim" then shape("Direction",.5,.5,.85,.05,false,-30) end
    elseif id=="ChakraCloak" or id=="ChakraCloakCancel" then
        canvas.BackgroundColor3=Color3.fromRGB(180,129,29)
        shape("Cloak",.5,.55,.65,.75,true).BackgroundColor3=Color3.fromRGB(255,205,61)
        shape("Head",.5,.28,.22,.24,true)
        shape("Body",.5,.62,.26,.42,true).BackgroundColor3=Color3.fromRGB(85,49,15)
        if id=="ChakraCloakCancel" then shape("Cancel",.5,.5,.86,.08,false,-45).BackgroundColor3=Color3.fromRGB(198,65,48) end
    elseif id=="KuramaHead" or id=="KuramaThreeHead" then
        canvas.BackgroundColor3=Color3.fromRGB(193,115,25)
        local positions=if id=="KuramaThreeHead" then {.23,.5,.77} else {.5}
        local scale=if id=="KuramaThreeHead" then .55 else 1
        for _,x in positions do
            shape("FoxHead",x,.55,.56*scale,.48*scale,true).BackgroundColor3=Color3.fromRGB(255,211,84)
            for _,side in {-1,1} do
                shape("Ear",x+side*.19*scale,.3,.14*scale,.3*scale,false,side*20)
                shape("Eye",x+side*.12*scale,.52,.12*scale,.045,false,side*-15).BackgroundColor3=Color3.fromRGB(63,24,17)
            end
        end
    elseif id=="KcmDash" then
        canvas.BackgroundColor3=Color3.fromRGB(173,122,31)
        shape("Dash",.55,.45,.16,.65,false,30);shape("DashTip",.55,.68,.20,.37,false,-34)
        for i=1,3 do shape("Speed",.22,.22+i*.18,.32,.04,false,-12) end
    elseif id=="MeditationToggle" or id=="MeditationRecall" then
        canvas.BackgroundColor3=Color3.fromRGB(65,132,117)
        shape("Head",.5,.25,.22,.25,true);shape("Body",.5,.55,.28,.36,true)
        shape("Leg",.32,.79,.48,.13,true,-18);shape("Leg",.68,.79,.48,.13,true,18)
        if id=="MeditationRecall" then shape("Return",.82,.30,.09,.35,false,35) end
    elseif id=="ShadowClones" or id=="CloneCommand" then
		for i=1,3 do local x=.19+(i-1)*.30; shape("Head",x,.37,.18,.22,true); shape("Body",x,.66,.23,.30,true) end
		if id=="CloneCommand" then shape("Command",.5,.20,.74,.035,false) end
	elseif id=="Gamakichi" or id=="GamakichiOil" then
		shape("Frog",.5,.57,.74,.49,true); shape("Eye",.27,.31,.22,.25,true); shape("Eye",.73,.31,.22,.25,true)
		shape("Mouth",.5,.63,.44,.045,false).BackgroundColor3=palettes[id]
		if id=="GamakichiOil" then shape("Oil",.5,.81,.17,.24,true) end
	elseif id=="SageMode" then
		for _,x in {.28,.72} do
			shape("EyeMark",x,.49,.32,.28,true).BackgroundColor3=Color3.fromRGB(78,36,28)
			shape("Eye",x,.49,.24,.12,true); shape("Pupil",x,.49,.15,.035,false).BackgroundColor3=Color3.fromRGB(33,30,25)
		end
	elseif id=="KuramaBomb" then
  local orb=Instance.new("Frame");orb.Size=UDim2.fromScale(.64,.64);orb.Position=UDim2.fromScale(.18,.18);orb.BackgroundColor3=Color3.fromRGB(24,6,38);orb.BorderSizePixel=0;orb.Parent=canvas
  local corner=Instance.new("UICorner");corner.CornerRadius=UDim.new(1,0);corner.Parent=orb
  local edge=Instance.new("UIStroke");edge.Color=Color3.fromRGB(184,77,255);edge.Thickness=3;edge.Parent=orb
	elseif id=="KuramaForm" then
        canvas.BackgroundColor3=Color3.fromRGB(210,145,34)
        for i=1,9 do local a=(i-5)*.26;shape("Tail",.5+math.sin(a)*.32,.37+math.abs(a)*.08,.065,.50,true,(i-5)*17) end
        shape("Fox",.5,.68,.42,.34,true).BackgroundColor3=Color3.fromRGB(255,220,102)
        shape("Ear",.33,.5,.13,.28,false,-22);shape("Ear",.67,.5,.13,.28,false,22)
        for _,x in {.4,.6} do shape("Eye",x,.65,.10,.04,false).BackgroundColor3=Color3.fromRGB(75,33,18) end
	elseif id=="KCM" or id=="KcmCancel" or id=="KuramaConvert" then
		for i=1,5 do shape("Flame",.18+(i-1)*.16,.43,.13,.52,true,(i-3)*18) end
		shape("Seal",.5,.73,.40,.27,true).BackgroundColor3=Color3.fromRGB(77,49,22)
	elseif id=="GuardianArmor" then
		shape("Plate",.5,.46,.54,.58,true); shape("Shoulder",.20,.29,.25,.22,true); shape("Shoulder",.80,.29,.25,.22,true)
	elseif id=="SwiftBoots" then
		shape("Boot",.45,.37,.29,.50,false,-12); shape("Sole",.57,.65,.56,.22,true)
	elseif id=="HealingPotion" then
		shape("Bottle",.5,.50,.46,.57,true); shape("Cork",.5,.18,.26,.15,false)
	else
		shape("Blade",.54,.44,.14,.76,false,38); shape("Guard",.36,.67,.44,.09,false,38); shape("Grip",.24,.83,.10,.27,false,38)
	end
	return canvas
end
return Icons
