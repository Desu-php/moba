--!strict

local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local CombatController = require(script.Parent.CombatController)
local Aim = require(script.Parent.BasicAimController)
local Camera = require(script.Parent.CameraController)
local Abilities = require(script.Parent.AbilityController)
local Pointer=require(script.Parent.AbilityPointerInput)
local Nagato=require(game.ReplicatedStorage.Shared.Abilities.NagatoDefinitions)
local Neji=require(game.ReplicatedStorage.Shared.Abilities.NejiDefinitions)
local CameraRules = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Combat.CombatCameraRules)
local interruptKeys: { [string]: boolean } = {}
for _,key in {"Q","E","R","T","F","C","G","B","H","One","Two","Three","Four","Five","I"} do interruptKeys[key]=true end

local InputController = {}
local started = false
local held = false
local function setHeld(value: boolean)
	held = value
	Aim.SetHeld(value)
end
local nextPoll = 0

function InputController.Start()
	if started then
		return
	end
	started = true
	local player = game:GetService("Players").LocalPlayer
	local function configureMovement(character: Model)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if player.Character ~= character or not humanoid or not humanoid:IsA("Humanoid") then return end
		-- SetStateEnabled does not replicate; apply on the physics-owning client too.
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
		humanoid.AutoJumpEnabled = false
	end
	player.CharacterAdded:Connect(configureMovement)
	if player.Character then task.spawn(configureMovement, player.Character) end
	if UserInputService.KeyboardEnabled then
		-- Own PC locomotion so user-selected ClickToMove never competes with aim clicks.
		-- The existing Humanoid still applies authoritative speed, jump and control locks.
		task.spawn(function()
			local scripts = player:WaitForChild("PlayerScripts")
			local module = scripts:WaitForChild("PlayerModule", 15)
			if module and module:IsA("ModuleScript") then
				-- Roblox injects PlayerModule at runtime, outside the Rojo source map.
				local loadRuntimeModule: any = require
				local defaultPlayer = loadRuntimeModule(module)
				defaultPlayer:GetControls():Disable()
			end
		end)
		RunService:BindToRenderStep("CombatMovement", Enum.RenderPriority.Character.Value + 1, function()
			local character = player.Character
			local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
			if not humanoid then return end
			if not Camera.IsCaptured() or humanoid.Health <= 0 then player:Move(Vector3.zero, false); humanoid.Jump = false; return end
			local x = (if UserInputService:IsKeyDown(Enum.KeyCode.D) then 1 else 0) - (if UserInputService:IsKeyDown(Enum.KeyCode.A) then 1 else 0)
			local z = (if UserInputService:IsKeyDown(Enum.KeyCode.S) then 1 else 0) - (if UserInputService:IsKeyDown(Enum.KeyCode.W) then 1 else 0)
			x, z = CameraRules.move(x, z)
			player:Move(Vector3.new(x, 0, z), true)
			humanoid.Jump = UserInputService:IsKeyDown(Enum.KeyCode.Space)
		end)
	end
	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		-- A skill/command key interrupts a held attack; it cannot manufacture M1.
		local key=input.KeyCode.Name
		if player:GetAttribute("HeroId")=="Nagato" or player:GetAttribute("HeroId")=="Kakashi" then
			if table.find(Nagato.GroupKeys,key) or key=="I" or ((player:GetAttribute("AbilityFamily")=="NagatoGroup" or player:GetAttribute("AbilityFamily")=="KakashiGroup") and table.find(Nagato.ActionKeys,key)) then setHeld(false) end
		elseif interruptKeys[key] then setHeld(false) end
		if not Camera.IsCaptured() then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton3 and not gameProcessed then
			Aim.TogglePin()
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			if not Pointer.worldClick(gameProcessed,input.Position) then return end
			if game:GetService("Players").LocalPlayer:GetAttribute("SelectingCloneTarget") == true then return end
			if Abilities.TryThrowRasenshuriken() then setHeld(false); return end
			setHeld(true)
			CombatController.TryAttack()
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject, processed: boolean)
		if input.UserInputType ~= Enum.UserInputType.MouseWheel or processed then return end
		if player:GetAttribute("HeroId") ~= "Neji" or not Camera.IsCaptured() then return end
		local character = player.Character
		if not character or not Neji.switchSight(input.Position.Z, character:GetAttribute("NejiForward") == true) then return end
		-- Don't cancel a targeted technique or send extra toggles during a wheel burst.
		if Abilities.SelectedAbility() or Abilities.Remaining("NejiSight") > 0 or Abilities.AbilityUnavailable("NejiSight") then return end
		Abilities.TryCast("NejiSight")
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then setHeld(false) end
	end)
	UserInputService.WindowFocusReleased:Connect(function() setHeld(false) end)
	player.CharacterAdded:Connect(function() setHeld(false) end)
	player.CharacterRemoving:Connect(function() setHeld(false) end)
	require(script.Parent.RoundController).Watch(function() setHeld(false) end)
	RunService.Heartbeat:Connect(function()
		if not held or os.clock() < nextPoll then return end
		nextPoll = os.clock() + 0.05
		local player = game:GetService("Players").LocalPlayer
		if not Camera.IsCaptured() or player:GetAttribute("SelectingCloneTarget") == true then
			setHeld(false); return
		end
		CombatController.TryHeldAttack()
	end)
end

return InputController
