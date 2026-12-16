--!strict
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local Voice = {}
local ContentProvider = game:GetService("ContentProvider")
local itachi=require(script.Parent.ItachiVoice)
local zabuza=require(script.Parent.ZabuzaVoice)
local mistOrigins: {[Model]: Attachment} = {}
-- Preload Sound instances so Roblox resolves these as audio, not images.
task.spawn(function()
	local tracks: {Instance} = {}
	local function prepare(uri:string)
		local sound=Instance.new("Sound")
		sound.SoundId=uri
		table.insert(tracks,sound)
	end
	prepare(itachi.uri)
	prepare(zabuza.uri)
	for _, folder in {"NejiJapanese", "GuyJapanese"} do
		local id = script:GetAttribute(folder)
		if typeof(id) == "string" then prepare(id) end
	end
	ContentProvider:PreloadAsync(tracks)
	for _,track in tracks do track:Destroy() end
end)
local castSounds: {[string]: string} = {}
local function register(file: string, ids: {string})
	for _, id in ids do castSounds[id] = file end
end
register("impact_explosion_03.mp3", {"SasukeFireball","PhoenixFlowers","Kirin","Amaterasu","Enton","EntonMagatama","KuramaBomb","KuramaHeadBomb","IndraArrow","ChoOdama"})
register("impact_water.mp3", {"KakashiWaterWall","ItachiWater"})
register("action_get_up.mp3", {"CellRecovery"})
register("action_jump_land.mp3", {"ShadowClones","MassShadowClones","KakashiClone","KakashiEarthWall","KakashiDive","KakashiEmerge","Gamakichi","Aoda","KakashiNinken","KakashiPakkun"})
register("action_get_up.mp3", {"Sharingan","Mangekyo","KakashiSharingan","KakashiMangekyo","KakashiGenjutsu","KakashiShelter","KakashiRescue","KakashiKamui","KCM","Susanoo","CompleteSusanoo"})
local function castSound(model: Model, id: string)
	local root = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart")
	local camera = workspace.CurrentCamera
	if not root or not root:IsA("BasePart") or not camera or (root.Position-camera.CFrame.Position).Magnitude >= 115 then return end
	-- A one-shot stays where the cast occurred, including when Kakashi disappears.
	local pin = Instance.new("Attachment")
	pin.Parent = workspace.Terrain
	pin.WorldPosition = root.Position
	local sound = Instance.new("Sound")
	sound.Name = id
	sound.SoundId = "rbxasset://sounds/"..(castSounds[id] or "action_jump.mp3")
	sound.Volume = .55
	sound.RollOffMinDistance = 14
	sound.RollOffMaxDistance = 115
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.Parent = pin
	sound.Ended:Once(function() pin:Destroy() end)
	Debris:AddItem(pin, 6)
	sound:Play()
end

function Voice.play(model: Model, folder: string, clip: string, settings: Instance)
	local head = model:FindFirstChild("Head") or model.PrimaryPart
	if not head or not head:IsA("BasePart") then return end
	local camera = workspace.CurrentCamera
	if not camera or (camera.CFrame.Position-head.Position).Magnitude>=115 then return end
	-- Published places use the experience's permitted Roblox audio IDs.
	local assetId = settings:GetAttribute(clip)
	-- Packed recordings store the track on the folder key and one region per cast.
	local region: NumberRange? = nil
	local pack=if folder=="ItachiJapanese" then itachi elseif folder=="ZabuzaJapanese" then zabuza else nil
	local times=if pack then pack.regions[clip] else nil
	if times and pack then
		assetId=pack.uri
		region=NumberRange.new(times[1],times[2])
	elseif typeof(assetId) == "NumberRange" then
		region = assetId
		assetId = settings:GetAttribute(folder)
	end
	local uri: string
	if typeof(assetId)=="number" and assetId>0 and assetId%1==0 then
		uri="rbxassetid://"..tostring(assetId)
	elseif typeof(assetId)=="string" and assetId:match("^%d+$") then
		uri="rbxassetid://"..assetId
	elseif typeof(assetId)=="string" and assetId:match("^rbxassetid://%d+$") then
		uri=assetId
	elseif RunService:IsStudio() then
		region = nil
		local directory = if folder=="UchihaJapanese" and (clip=="Sharingan" or clip=="SasukeGenjutsu") then "SasukeJapanese" else folder
		uri="rbxasset://sounds/"..directory.."/"..clip..".wav"
	else
		return
	end
	local origin = mistOrigins[model]
	if origin then
		mistOrigins[model] = nil
		local laugh = origin:FindFirstChildOfClass("Sound")
		if laugh then laugh:Stop() end
		origin:Destroy()
	end
	local previous=head:FindFirstChild(folder.."Voice")
	if previous and previous:IsA("Sound") then previous:Destroy() end
	local voice=Instance.new("Sound")
	voice.Name=folder.."Voice"
	voice.SoundId=uri
	if region then
		voice.PlaybackRegionsEnabled = true
		voice.PlaybackRegion = region
		voice.TimePosition = region.Min
	end
	voice.Volume=.88
	voice.RollOffMode=Enum.RollOffMode.InverseTapered
	voice.RollOffMinDistance=14
	voice.RollOffMaxDistance=115
	if clip=="ZabuzaVanish" then
		-- Keep the laugh at the cast point so it cannot track an invisible player.
		local pin = Instance.new("Attachment")
		pin.Name = "MistVoiceOrigin"
		pin.Parent = workspace.Terrain
		pin.WorldPosition = head.Position
		voice.Parent = pin
		mistOrigins[model] = pin
		pin.Destroying:Once(function()
			if mistOrigins[model] == pin then mistOrigins[model] = nil end
		end)
		voice.Ended:Once(function() pin:Destroy() end)
		Debris:AddItem(pin, 4)
	else
		voice.Parent = head
		voice.Ended:Once(function() voice:Destroy() end)
		Debris:AddItem(voice,18)
	end
	voice:Play()
end

local folders: {[string]: string} = {
	OrangeNinja = "NarutoJapanese", Sasuke = "SasukeJapanese", Kakashi = "KakashiJapanese",
	Itachi = "ItachiJapanese",
	Zabuza = "ZabuzaJapanese",
	Neji = "NejiJapanese",
	Guy = "GuyJapanese",
	Obito = "UchihaJapanese", Madara = "UchihaJapanese",
}

-- FIX20.3 uses one recording for both targeting modes of these techniques.
local uchihaAliases: {[string]: string} = {
	ObitoEye="Sharingan", ObitoMangekyo="Sharingan", MadaraEye="Sharingan",
	ObitoIllusion="SasukeGenjutsu", MadaraIllusion="SasukeGenjutsu",
	ObitoGuardSelf="ObitoBarrier", ObitoWoodSpear="ObitoWood",
	ObitoDimension="ObitoVortex", ObitoTravel="ObitoVortex",
	SusanooBones="MadaraSusanoo", LimboPush="LimboBind",
	KyuinShield="MadaraKyuin", KyuinDrain="MadaraKyuin",
}

Voice.effect = castSound

function Voice.cast(model: Model, clip: string)
	local hero = model:GetAttribute("HeroId")
	local folder = folders[tostring(hero)]
	if not folder then return end
	if folder=="ZabuzaJapanese" then
		if zabuza.regions[clip] then Voice.play(model,folder,clip,script) end
		return
	end
	if folder=="ItachiJapanese" then
		if clip=="ItachiWater" then castSound(model,clip)
		elseif itachi.regions[clip] then Voice.play(model,folder,clip,script) end
		return
	end
	if folder=="NejiJapanese" or folder=="GuyJapanese" then Voice.play(model,folder,clip,script);return end
	if folder=="UchihaJapanese" then
		-- These recordings already contain the cast effects.
		if hero=="Obito" and clip=="RinneStatue" then clip="ObitoStatue" end
		Voice.play(model, folder, uchihaAliases[clip] or clip, script)
		return
	end
	if folder=="KakashiJapanese" then
		local spells=require(game:GetService("ReplicatedStorage").Shared.Abilities.KakashiDefinitions).Spells
		if not spells[clip] then return end
	end
	castSound(model,clip)
	if folder=="KakashiJapanese" then
		local clips:{[string]:string}={KakashiSharingan="KakashiSharingan",KakashiMangekyo="KakashiMangekyo",KakashiWolf="KakashiWolf",KakashiRaiden="KakashiRaiden",KakashiShelter="KakashiKamui",KakashiRescue="KakashiKamui",KakashiKamui="KakashiKamui",KakashiEarthWall="KakashiEarthWall",KakashiWaterWall="KakashiWaterWall",KakashiNinken="KakashiNinken",KakashiRaikiri="KakashiRaikiri",KakashiPakkun="KakashiNinken"}
		if not clips[clip] then return end
		clip=clips[clip]
	end
	if folder then Voice.play(model, folder, clip, script) end
end

return Voice
