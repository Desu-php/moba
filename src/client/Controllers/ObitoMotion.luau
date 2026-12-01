--!strict
-- R15 drives locomotion and attacks. Only the phasing overlay is hero-specific.
local Players = game:GetService("Players")
local Motion = {}
local function bind(character: Model)
	local function apply(item: Instance)
		if item:IsA("BasePart") then item.LocalTransparencyModifier = if character:GetAttribute("ObitoPhase") then .65 else 0 end
	end
	local function update()
		if character:GetAttribute("HeroId")=="Obito" then
			for _,item in character:GetDescendants() do apply(item) end
		end
	end
	character:GetAttributeChangedSignal("ObitoPhase"):Connect(update)
	character.DescendantAdded:Connect(function(item)
		if character:GetAttribute("ObitoPhase") then apply(item) end
	end)
	update()
end
function Motion.Start()
	local function playerAdded(player: Player)
		player.CharacterAdded:Connect(bind)
		if player.Character then bind(player.Character) end
	end
	Players.PlayerAdded:Connect(playerAdded)
	for _,player in Players:GetPlayers() do playerAdded(player) end
end
return Motion
