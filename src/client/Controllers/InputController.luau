--!strict

local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Gui = game:GetService("GuiService")
local player = game:GetService("Players").LocalPlayer
local Touch = require(script.Parent.TouchMovement)
local Targeting = require(script.Parent.AbilityTargeting)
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
type Attack = {input: InputObject, button: GuiButton, start: Vector2, time: number, tool: string?, shuriken: boolean}
local attack: Attack? = nil

local function touchMode(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

function InputController.StopTouchAttack()
	if not attack then return end
	attack = nil
	setHeld(false)
	Aim.SetTouchDrag(nil)
end

function InputController.BeginTouchAttack(input: InputObject, button: GuiButton)
	if attack or input.UserInputType ~= Enum.UserInputType.Touch or not touchMode()
		or not Camera.CanMove() or Abilities.SelectedAbility() then return end
	local model = player.Character
	if not model then return end
	attack = {
		input=input, button=button, start=Vector2.new(input.Position.X, input.Position.Y),
		time=os.clock(), tool=Throw.selected(), shuriken=Abilities.ThrowEquipped(model),
	}
end

-- Give a tap and a directed swipe one shared first strike. Repeats go through
-- the existing recovery gate, never a second timer for touch.
local function updateAttack(release: boolean)
	local a = attack
	if not a then return end
	local model = player.Character
	if not model or not touchMode() or not Camera.CanMove() or Abilities.SelectedAbility()
		or not a.button.Parent or not a.button.Visible or a.input.UserInputState == Enum.UserInputState.Cancel
		or a.tool ~= Throw.selected() or a.shuriken ~= Abilities.ThrowEquipped(model) then
		InputController.StopTouchAttack()
		return
	end
	local delta = Vector2.new(a.input.Position.X, a.input.Position.Y)-a.start
	local drag = if delta.Magnitude >= 10 then delta else nil
	Aim.SetTouchDrag(drag)
	if a.tool then
		if release then Throw.cast(a.tool,false) end
	elseif a.shuriken then
		if release then Abilities.TryThrowRasenshuriken(Targeting.TouchPoint("RasenshurikenThrow", drag)) end
	elseif not held and (release or drag or os.clock()-a.time >= .1) then
		if Abilities.TryThrowRasenshuriken() then InputController.StopTouchAttack(); return end
		setHeld(true)
		CombatController.TryAttack()
	end
	if release then InputController.StopTouchAttack() end
end

local function changeSight()
	if Abilities.SelectedAbility() or player:GetAttribute("TouchSkillHeld") then return end
	-- Suppress repeated wheel ticks, but let explicit taps show cast errors.
	if not touchMode() and (Abilities.Remaining("NejiSight") > 0 or Abilities.AbilityUnavailable("NejiSight")) then return end
	Abilities.TryCast("NejiSight")
end

function InputController.Start()
	if started then
		return
	end
	started = true
	local function configureMovement(character: Model)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if player.Character ~= character or not humanoid or not humanoid:IsA("Humanoid") then return end
		-- SetStateEnabled does not replicate; apply on the physics-owning client too.
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
		humanoid.AutoJumpEnabled = false
	end
	player.CharacterAdded:Connect(configureMovement)
	if player.Character then task.spawn(configureMovement, player.Character) end
	do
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
		local controls: typeof(Touch.mount(jump, function() end))? = nil
		local function reset()
			InputController.StopTouchAttack()
			setHeld(false)
			if controls then controls.reset() end
			Camera.SetTouchScout(Vector2.zero)
			Camera.SetTravelInput(0,0,false)
		end
		local function switchInput()
			reset()
			if touchMode() then
				-- The tactical controller owns both movement and jump. Suppress
				-- Roblox's built-in mobile pad underneath the attack buttons.
				Gui.TouchControlsEnabled = false
				if not controls then
					controls = Touch.mount(jump, function()
						if not Camera.CanAim() then return end
						if player:GetAttribute("HeroId") == "Neji" and Abilities.IsUnlocked("NejiSight") then
							changeSight()
						else
							Camera.CycleZoom()
						end
					end)
				end
			elseif controls then
				controls.sample(false)
			end
		end
		switchInput()
		UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(switchInput)
		UserInputService.WindowFocusReleased:Connect(reset)
		Gui.MenuOpened:Connect(reset)
		player.CharacterAdded:Connect(reset)
		player.CharacterRemoving:Connect(reset)
		require(script.Parent.RoundController).Watch(reset)
		local traveling = false
		RunService:BindToRenderStep("CombatMovement", Enum.RenderPriority.Character.Value + 1, function()
			local character = player.Character
			local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
			local x, z = 0, 0
			if touchMode() and controls then
				local state = game.ReplicatedStorage:FindFirstChild("SurvivalState")
				local enabled = humanoid ~= nil and humanoid.Health > 0 and Camera.CanAim()
					and not player:GetAttribute("Spectating") and (not state or state:GetAttribute("Phase") == "InProgress")
				if traveling and not Camera.IsTraveling() then controls.reset() end
				traveling = Camera.IsTraveling()
				local scout
				x, z, scout = controls.sample(enabled)
				Camera.SetTouchScout(scout)
				if not enabled then InputController.StopTouchAttack() end
			elseif UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
				x = (if right:GetState() then 1 else 0) - (if left:GetState() then 1 else 0)
				z = (if back:GetState() then 1 else 0) - (if forward:GetState() then 1 else 0)
			else
				return
			end
			if not humanoid then return end
			if Camera.IsTraveling() then Camera.SetTravelInput(x,z,jump:GetState()) end
			if not Camera.CanMove() or humanoid.Health <= 0 then player:Move(Vector3.zero, false); humanoid.Jump = false; return end
			player:Move(Camera.MoveDirection(x, z), false)
			humanoid.Jump = jump:GetState()
		end)
	end
	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if touchMode() then return end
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
		changeSight()
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if attack and input == attack.input then updateAttack(true)
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 and not touchMode() then setHeld(false) end
	end)
	RunService.Heartbeat:Connect(function()
		if Throw.selected() and not Camera.CanMove() then Throw.cancel() end
		if attack then updateAttack(false) end
		if not held or os.clock() < nextPoll then return end
		nextPoll = os.clock() + 0.05
		if not Camera.CanAim() or player:GetAttribute("SelectingCloneTarget") == true then
			setHeld(false); return
		end
		CombatController.TryHeldAttack()
	end)
end

return InputController
