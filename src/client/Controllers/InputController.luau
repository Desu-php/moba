--!strict

local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Gui = game:GetService("GuiService")
local player = game:GetService("Players").LocalPlayer
local Touch = require(script.Parent.TouchMovement)
local Lesson = require(script.Parent.TrainingLesson)
local Targeting = require(script.Parent.AbilityTargeting)
local Melee = require(script.Parent.MeleeController)
local Orders = require(game.ReplicatedStorage.Shared.Combat.MeleeOrders)
local Camera = require(script.Parent.CameraController)
local Overlay = require(script.Parent.CombatOverlay)
local Abilities = require(script.Parent.AbilityController)
local Throw=require(script.Parent.ItemThrowInput)
local Pointer=require(script.Parent.AbilityPointerInput)
local Neji=require(game.ReplicatedStorage.Shared.Abilities.NejiDefinitions)
local HeroMovement = require(game.ReplicatedStorage.Shared.Combat.HeroMovement)
local interruptKeys: { [string]: boolean } = {}
for _,key in {"Q","E","R","T","F","C","G","B","H","Z","X","V","One","Two","Three","Four","Five","Six","Seven","I"} do interruptKeys[key]=true end

local InputController = {}
local started = false
type Attack = {
	input: InputObject, button: GuiButton, start: Vector2, time: number, tool: string?, shuriken: boolean,
	mode: string, gesture: Orders.Gesture, actor: Model,
}
local attack: Attack? = nil

local function touchMode(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

local function finish()
	attack = nil
	player:SetAttribute("MeleeButton",nil)
	player:SetAttribute("MeleeAiming",nil)
	Melee.SetThrowDrag(nil)
end

function InputController.StopTouchAttack()
	if attack then finish() end
	Melee.Cancel()
end

function InputController.BeginTouchAttack(input: InputObject, button: GuiButton, priority: string?)
	if attack or input.UserInputType ~= Enum.UserInputType.Touch or not touchMode()
		or not Camera.CanMove() or Abilities.SelectedAbility() or player:GetAttribute("TouchSkillHeld") then return end
	local model = player.Character
	if not model then return end
	local tool, shuriken = Throw.selected(), Abilities.ThrowEquipped(model)
	local mode = priority or "Main"
	if mode ~= "Main" and (tool or shuriken) then return end
	Melee.Cancel()
	player:SetAttribute("MeleeButton",mode)
	local width = if mode=="Main" then button.AbsoluteSize.X else nil
	local scale = player:GetAttribute("MeleeSwipeScale")
	attack = {
		input=input, button=button, actor=model, start=Vector2.new(input.Position.X, input.Position.Y),
		time=os.clock(), tool=tool, shuriken=shuriken, mode=mode,
		gesture=Orders.newGesture(width,if typeof(scale)=="number" then scale else nil),
	}
end

-- Only the initiating finger can release a tap or commit a lock. Beginning
-- a drag ends repeat attacks immediately, including after a long hold.
local function updateAttack(release: boolean)
	local a = attack
	if not a then return end
	local model = player.Character
	if (release and a.input.UserInputState~=Enum.UserInputState.End) or not model or model~=a.actor or not touchMode() or not Camera.CanMove() or Abilities.SelectedAbility()
		or not a.button.Parent or not a.button.Visible or a.input.UserInputState == Enum.UserInputState.Cancel
		or model:GetAttribute("CombatState")=="Stunned" or model:GetAttribute("CombatDisabled")
		or a.tool ~= Throw.selected() or a.shuriken ~= Abilities.ThrowEquipped(model) then
		InputController.StopTouchAttack()
		return
	end
	local delta = Vector2.new(a.input.Position.X, a.input.Position.Y)-a.start
	if a.tool or a.shuriken then
		local aim = if delta.Magnitude >= 10 then delta else nil
		Melee.SetThrowDrag(aim)
		if release then
			if a.tool then Throw.cast(a.tool,false)
			else Abilities.TryThrowRasenshuriken(Targeting.TouchPoint("RasenshurikenThrow", aim)) end
		end
	else
		local wasDragging = a.gesture.dragging
		local action = Orders.gesture(a.gesture,delta.X,delta.Y,os.clock()-a.time,release)
		if action=="Tap" or action=="Hold" then
			if Abilities.TryThrowRasenshuriken() then InputController.StopTouchAttack(); return end
			Melee.Begin(a.mode,action=="Hold")
		elseif a.gesture.dragging then
			if not wasDragging then player:SetAttribute("MeleeAiming",true) end
			Melee.Drag(if action=="Clear" then Vector2.zero else delta,release,action=="Retarget")
		elseif action=="Stop" then
			Melee.Cancel()
		end
	end
	if release then finish() end
end

function InputController.ChangeSight(direction: number)
	local character = player.Character
	if not character or not Neji.switchSight(direction, character:GetAttribute("NejiForward") == true) then return end
	if Abilities.SelectedAbility() or player:GetAttribute("TouchSkillHeld") then return end
	-- Suppress repeated wheel ticks, but let explicit swipes show cast errors.
	if not touchMode() and (Abilities.Remaining("NejiSight") > 0 or Abilities.AbilityUnavailable("NejiSight")) then return end
	Abilities.TryCast("NejiSight")
end

function InputController.Start()
	if started then
		return
	end
	started = true
	require(script.Parent.MeleePortraits).mount(Melee.TogglePin)
	local function configureMovement(character: Model)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if player.Character ~= character or not humanoid or not humanoid:IsA("Humanoid") then return end
		HeroMovement.bind(humanoid)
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
		local recenter = bind(Enum.KeyCode.Space)
		context.Parent = game:GetService("ReplicatedStorage")
		context.Enabled = true
		local controls: typeof(Touch.mount())? = nil
		local function reset()
			InputController.StopTouchAttack()
			Melee.Cancel(true)
			if controls then controls.reset() end
			Camera.SetTravelInput(0,0,false)
		end
		local function switchInput()
			reset()
			if touchMode() then
				-- Use only our movement stick. Hide Roblox's native pad and jump.
				Gui.TouchControlsEnabled = false
				if not controls then controls = Touch.mount() end
			elseif controls then
				controls.sample(false)
			end
		end
		switchInput()
		UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(switchInput)
		UserInputService.WindowFocusReleased:Connect(reset)
		Gui.MenuOpened:Connect(reset)
		Overlay.watch(player, function()
			if attack then InputController.StopTouchAttack() end
			if controls then controls.reset() end
		end)
		player.CharacterAdded:Connect(reset)
		player.CharacterRemoving:Connect(reset)
		require(script.Parent.RoundController).Watch(reset)
		local traveling = false
		RunService:BindToRenderStep("CombatMovement", Enum.RenderPriority.Character.Value + 1, function()
			local character = player.Character
			local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
			local x, z, center = 0, 0, false
			local village = player:GetAttribute("InVillage") == true
			if touchMode() and controls then
				local state = game.ReplicatedStorage:FindFirstChild("SurvivalState")
				local enabled = humanoid ~= nil and humanoid.Health > 0 and (Camera.CanWalkVillage()
					or (Camera.CanAim() and not player:GetAttribute("Spectating") and (not state or state:GetAttribute("Phase") == "InProgress")))
				if traveling ~= Camera.IsTraveling() then controls.reset() end
				traveling = Camera.IsTraveling()
				x, z, center = controls.sample(enabled)
				if not enabled and attack then InputController.StopTouchAttack() end
			elseif UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
				center = recenter:GetState()
				x = (if right:GetState() then 1 else 0) - (if left:GetState() then 1 else 0)
				z = (if back:GetState() then 1 else 0) - (if forward:GetState() then 1 else 0)
			else
				return
			end
			if not character or not humanoid then return end
			if village then
				local move = Vector3.new(x,0,z)
				if move.Magnitude > 1 then move = move.Unit end
				humanoid:Move(if Camera.CanWalkVillage() then move else Vector3.zero, false)
				return
			end
			if Camera.IsTraveling() then Camera.SetTravelInput(x,z,center) end
			if not Camera.CanMove() or humanoid.Health <= 0 then
				Melee.Cancel(humanoid.Health<=0)
				player:Move(Vector3.zero,false)
				return
			end
			local motion, swing = Melee.Motion(Camera.MoveDirection(x,z))
			local resolved = Camera.ResolveMotion(character, humanoid, motion, swing)
			if (x~=0 or z~=0) and resolved.Magnitude>0 then Lesson.observe("Move") end
			player:Move(resolved, false)
		end)
	end
	Camera.WorldTap.Event:Connect(function(point: Vector2)
		if not attack and not Throw.selected() and not player:GetAttribute("SelectingCloneTarget") then
			Melee.Redirect(point)
		end
	end)
	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if touchMode() then return end
		-- A skill/command key interrupts a held attack; it cannot manufacture M1.
		local key=input.KeyCode.Name
		if interruptKeys[key] then Melee.Cancel() end
		if key=="Escape" or input.UserInputType==Enum.UserInputType.MouseButton2 then
			if Throw.selected() then Lesson.observe("Cancel") end
			Throw.cancel(); Melee.Cancel(true)
		end
		if Camera.IsTraveling() or not Camera.CanAim() then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton3 and not gameProcessed then
			Melee.TogglePin(nil)
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			if not Pointer.worldClick(gameProcessed,input.Position) then return end
			if player:GetAttribute("SelectingCloneTarget") == true then return end
			local tool = Throw.selected()
			if tool then Melee.Cancel(); Throw.cast(tool,false); return end
			if Abilities.TryThrowRasenshuriken() then Melee.Cancel(); return end
			if not Melee.Redirect(nil) then Melee.Begin("Main",true) end
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject, processed: boolean)
		if input.UserInputType ~= Enum.UserInputType.MouseWheel or processed then return end
		if not Camera.CanAim() then return end
		if player:GetAttribute("HeroId") ~= "Neji" or UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl) then
			Camera.Zoom(input.Position.Z)
			return
		end
		InputController.ChangeSight(input.Position.Z)
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if attack and input == attack.input then updateAttack(true)
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 and not touchMode() then Melee.Release() end
	end)
	RunService.Heartbeat:Connect(function()
		if Throw.selected() and not Camera.CanMove() then Throw.cancel() end
		if attack then updateAttack(false) end
	end)
end

return InputController
