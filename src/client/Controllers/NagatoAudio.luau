--!strict
local Debris = game:GetService("Debris")
local HeroVoice = require(script.Parent.HeroVoice)
local Audio = {}

-- Only techniques with a corresponding recording in the Naruto Legend pack.
local recordings: {[string]: string} = {
	ShinraTensei="ShinraTensei", StrongShinra="StrongShinra", GreatShinra="GreatShinra",
	BanshoTenin="BanshoTenin", NagatoChibaku="NagatoChibaku",
	KingOfHell="KingOfHell", SoulExtraction="SoulExtraction", ShuraCannon="ShuraCannon",
	KyuinShield="Kyuin", KyuinDrain="Kyuin", RinneBird="RinneBird",
	RinneHound="RinneHound", RinneChameleon="RinneChameleon",
}

function Audio.cast(model: Model, id: string)
	local clip = recordings[id]
	if clip then HeroVoice.play(model, "NagatoJapanese", clip, script) end
end

type Cue = {file: string, gain: number, speed: number, range: number}
local function cue(file: string, gain: number, speed: number, range: number): Cue
	return {file=file,gain=gain,speed=speed,range=range}
end
local boom = "impact_explosion_03.mp3"
local water = "impact_water.mp3"
local land = "action_jump_land.mp3"
local rush = "action_jump.mp3"
local pulse = "action_get_up.mp3"
local effects: {[string]: Cue} = {
	ShinraTensei=cue(boom,.60,1.35,130), StrongShinra=cue(boom,.80,.91,150),
	GreatShinra=cue(boom,.98,.63,200), BanshoTenin=cue(rush,.60,.67,95),
	NagatoChibaku=cue(pulse,.46,.53,115), ChibakuImpact=cue(boom,.95,.74,180),
	SummoningSeal=cue(boom,.48,1.66,90), HoundDivision=cue(land,.46,.84,75),
	AsuraBeam=cue(boom,.70,1.16,135), ReceiverHit=cue(land,.53,1.8,80),
	RainTiger=cue(water,.38,.63,95), CrabFoam=cue(water,.34,1.15,65),
	KingOfHell=cue(pulse,.50,.56,100), NarakaJudge=cue(land,.56,.61,85),
	RinneRebirth=cue(pulse,.60,.8,120), SoulExtraction=cue(rush,.42,.75,80),
	KyuinShield=cue(pulse,.35,1.36,78), KyuinDrain=cue(rush,.37,.86,78),
	ChakraAbsorbed=cue(water,.29,1.69,60), ReceiverStance=cue(land,.33,1.65,62),
	SoulMode=cue(pulse,.24,1.65,48), KyuinCancel=cue(rush,.27,1.8,50),
	AsuraFlight=cue(rush,.52,.84,95), ReceiverFlight=cue(rush,.4,1.48,75),
	BirdBombDrop=cue(boom,.66,1.24,110),
}
local function playSound(parent: Instance, id: string, effect: Cue): Sound
	local sound = Instance.new("Sound")
	sound.Name = id
	sound.SoundId = "rbxasset://sounds/"..effect.file
	sound.Volume = effect.gain
	sound.PlaybackSpeed = effect.speed
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = 15
	sound.RollOffMaxDistance = effect.range
	sound.Parent = parent
	sound:Play()
	return sound
end
function Audio.moving(id: string, part: BasePart)
	local effect = effects[id]
	if effect then Debris:AddItem(playSound(part,id,effect),5) end
end
function Audio.at(id: string, position: Vector3, parent: Instance)
	local effect = effects[id]
	local camera = workspace.CurrentCamera
	if not effect or not camera or (position-camera.CFrame.Position).Magnitude >= effect.range then return end
	local pin = Instance.new("Attachment")
	pin.Name = "NagatoAudioPoint"
	pin.Parent = workspace.Terrain
	pin.WorldPosition = position
	local sound = playSound(pin,id,effect)
	local connection = parent.Destroying:Once(function() pin:Destroy() end)
	pin.Destroying:Once(function() connection:Disconnect() end)
	sound.Ended:Once(function() pin:Destroy() end)
	Debris:AddItem(pin,6)
end
return Audio
