--!strict

local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local CombatController = require(script.Parent.CombatController)
local Aim = require(script.Parent.BasicAimController)
local Camera = require(script.Parent.CameraController)
local Abilities = require(script.Parent.AbilityController)
local Throw=require(script.Parent.ItemThrowInput)
local Pointer=require(script.Parent.AbilityPointerInput)
local Neji=require(game.ReplicatedStorage.Shared.Abilities.NejiDefinitions)
local interruptKeys: { [string]: boolean } = {}
for _,key in {"Q","E","R","T","F","C","G","B","H","Z","X","V","One","Two","Three","Four","Five","Six","Seven","I"} do interruptKeys[key]=true end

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
		-- Consume only our movement keys. Abilities, text input and UI retain
		-- their own bindings and a pointer click can never issue a move order.
		local context = Instance.new("InputContext")
		context.Name = "CombatMovement"
		context.Priority = 2000
		context.Sink = true
		local function bind(key: Enum.KeyCode): InputAction
			local action = Instance.new("InputAction")
			action.Name = key.Name
			action.Type = Enum.InputActionType.Bool
			local binding = Instance.new("InputBinding")
			binding.KeyCode = key
			binding.Parent = action
			action.Parent = context
			return action
		end
		local forward, back = bind(Enum.KeyCode.W), bind(Enum.KeyCode.S)
		local left, right = bind(Enum.KeyCode.A), bind(Enum.KeyCode.D)
		local jump = bind(Enum.KeyCode.Space)
		context.Parent = game:GetService("ReplicatedStorage")
		context.Enabled = true
		RunService:BindToRenderStep("CombatMovement", Enum.RenderPriority.Character.Value + 1, function()
			local character = player.Character
			local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
			if not humanoid then return end
			local x = (if right:GetState() then 1 else 0) - (if left:GetState() then 1 else 0)
			local z = (if back:GetState() then 1 else 0) - (if forward:GetState() then 1 else 0)
			if Camera.IsTraveling() then Camera.SetTravelInput(x, z, jump:GetState()) end
			if not Camera.CanMove() or humanoid.Health <= 0 then player:Move(Vector3.zero, false); humanoid.Jump = false; return end
			player:Move(Camera.MoveDirection(x, z), false)
			humanoid.Jump = jump:GetState()
		end)
	end
	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		-- A skill/command key interrupts a held attack; it cannot manufacture M1.
		local key=input.KeyCode.Name
		if interruptKeys[key] then setHeld(false) end
		if key=="Escape" or input.UserInputType==Enum.UserInputType.MouseButton2 then Throw.cancel() end
		if Camera.IsTraveling() or not Camera.CanAim() then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton3 and not gameProcessed then
			Aim.TogglePin()
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			if not Pointer.worldClick(gameProcessed,input.Position) then return end
			if player:GetAttribute("SelectingCloneTarget") == true then return end
			local tool = Throw.selected()
			if tool then setHeld(false); Throw.cast(tool,false); return end
			if Abilities.TryThrowRasenshuriken() then setHeld(false); return end
			setHeld(true)
			CombatController.TryAttack()
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject, processed: boolean)
		if input.UserInputType ~= Enum.UserInputType.MouseWheel or processed then return end
		if not Camera.CanAim() then return end
		if player:GetAttribute("HeroId") ~= "Neji" or UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl) then
			Camera.Zoom(input.Position.Z)
			return
		end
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
		if Throw.selected() and not Camera.CanMove() then Throw.cancel() end
		if not held or os.clock() < nextPoll then return end
		nextPoll = os.clock() + 0.05
		local player = game:GetService("Players").LocalPlayer
		if not Camera.CanAim() or player:GetAttribute("SelectingCloneTarget") == true then
			setHeld(false); return
		end
		CombatController.TryHeldAttack()
	end)
end

return InputController
