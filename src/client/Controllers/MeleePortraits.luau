--!strict
-- Preserve slot identity when HP, distance or the order of candidates changes.
local Portraits = {}
local capacity = 5

function Portraits.assign<T>(slots: {[number]: T}, visible: {T})
	for i = 1, capacity do
		local current = slots[i]
		if current and not table.find(visible, current) then slots[i] = nil end
	end
	for _, hero in visible do
		local vacant: number? = nil
		for i = 1, capacity do
			if slots[i] == hero then vacant = nil; break end
			if not slots[i] and not vacant then vacant = i end
		end
		if vacant then slots[vacant] = hero end
	end
end

-- Right to left, in the strip between the shop offers and the combat buttons.
-- Keep the hit box larger than the art and include the health bar in it.
function Portraits.metrics(width: number, height: number, scale: number): (number, number, number)
	local bottom = math.ceil(265 * scale)
	local size = math.floor(math.min(math.clamp(44 * scale, 42, 52), (width - 24) / capacity, height - bottom - 76))
	if size < 30 then return 0, 0, bottom end
	return size, size + 2, bottom
end

function Portraits.mount(toggle: (Model) -> ())
	local input = game:GetService("UserInputService")
	local player = game:GetService("Players").LocalPlayer
	local storage = game:GetService("ReplicatedStorage")
	local range = require(storage.Shared.Combat.MeleeOrders).LockRadius
	local Camera = require(script.Parent.CameraController)
	local Abilities = require(script.Parent.AbilityController)
	local Throw = require(script.Parent.ItemThrowInput)
	local Targeting = require(script.Parent.AbilityTargeting)
	local Rounds = require(script.Parent.RoundController)
	local Layout = require(script.Parent.TouchLayout)
	local View = require(script.Parent.MobaHUDView)
	local gui = Instance.new("ScreenGui")
	gui.Name = "MeleePortraits"
	gui.DisplayOrder = 7
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	local playerGui = player:WaitForChild("PlayerGui")
	gui.Parent = playerGui
	local slots: {[number]: Model} = {}
	local size, pitch, bottom = 0, 0, 0
	local nextScan = 0
	local function origin(): Vector3?
		if size == 0 or input.PreferredInput ~= Enum.PreferredInput.Touch or not Camera.CanMove()
			or player:GetAttribute("Eliminated") or player:GetAttribute("Spectating")
			or player:GetAttribute("TouchSkillHeld") or player:GetAttribute("MeleeAiming")
			or player:GetAttribute("SelectingCloneTarget") or Abilities.SelectedAbility() or Throw.selected()
			or not Rounds.Accepts(Rounds.Current()) then return nil end
		local match = storage:FindFirstChild("SurvivalState")
		if match and match:GetAttribute("Phase") ~= "InProgress" then return nil end
		-- A short phone temporarily uses this same strip for shop receipts.
		local top = gui.AbsoluteSize.Y - bottom - size
		if top < 134 then
			local hud = playerGui:FindFirstChild("HeroHUD")
			local shop = if hud then hud:FindFirstChild("QuickShop") else nil
			local receipt = if shop and shop:IsA("Frame") and shop.Visible then shop:FindFirstChild("Feedback") else nil
			if receipt and receipt:IsA("TextLabel") and receipt.Visible
				and receipt.AbsolutePosition.Y+receipt.AbsoluteSize.Y > gui.AbsolutePosition.Y+top then return nil end
		end
		local own = player.Character
		if not own or own:GetAttribute("CombatDisabled") or Abilities.ThrowEquipped(own) then return nil end
		local hp = own:FindFirstChildOfClass("Humanoid")
		local root = own:FindFirstChild("HumanoidRootPart")
		return if hp and hp.Health > 0 and root and root:IsA("BasePart") then root.Position else nil
	end

	local function create(index: number)
		local button = Instance.new("TextButton")
		button.Name = "Enemy"..index
		button.Text = ""
		button.BackgroundTransparency = 1
		button.AnchorPoint = Vector2.one
		button.Visible = false
		button.Parent = gui
		local disc = View.frame(button, "Seal", UDim2.new(1,-8,1,-8), UDim2.fromOffset(4,3))
		disc.BackgroundColor3 = View.Ink
		View.round(disc)
		local ring = View.rim(disc, View.Ember, 1)
		local art = View.frame(disc, "Portrait", UDim2.new(1,-4,1,-4), UDim2.fromOffset(2,2))
		art.BackgroundTransparency = 1
		art:SetAttribute("RoundArt", true)
		local track = View.frame(button, "Health", UDim2.new(.78,0,0,5), UDim2.new(.11,0,1,-6))
		track.ZIndex = 2
		track.BackgroundColor3 = View.Ink
		View.round(track, 2)
		local bar = View.frame(track, "Fill", UDim2.new(), UDim2.fromOffset(1,1))
		bar.BackgroundColor3 = Color3.fromRGB(255,108,92)
		View.round(bar, 2)
		local pressed: InputObject? = nil
		local target: Model? = nil
		local painted = ""
		local function allowTap()
			-- Another finger may be holding the main attack button. Keep
			-- the portraits steady and do not interrupt or replace that order.
			pressed = nil
			button.Active = player:GetAttribute("MeleeButton") == nil
		end
		player:GetAttributeChangedSignal("MeleeButton"):Connect(allowTap)
		allowTap()
		button.InputBegan:Connect(function(touch)
			if button.Active and touch.UserInputType == Enum.UserInputType.Touch then pressed = touch end
		end)
		button.Activated:Connect(function(touch: InputObject)
			local hero = target
			if not hero or not gui.Enabled or pressed ~= touch or player:GetAttribute("MeleeButton") then return end
			pressed = nil
			local from = origin()
			if from and table.find(Targeting.MeleeHeroes(from, range), hero) then
				toggle(hero)
				nextScan = 0
			end
		end)
		local function show(model: Model?, lock: Model?)
			if target ~= model then target, pressed = model, nil end
			local hp = if model then model:FindFirstChildOfClass("Humanoid") else nil
			local id = if model then model:GetAttribute("HeroId") else nil
			if not model or not hp or hp.Health <= 0 or typeof(id) ~= "string" then
				button.Visible = false
				return
			end
			if painted ~= id then
				art:ClearAllChildren()
				-- Use the same shared atlas as hero selection, even after leaving vision.
				require(script.Parent.DraftPortraits).draw(art, id)
				for _, child in art:GetChildren() do
					if child:IsA("ImageLabel") and not child:FindFirstChildOfClass("UICorner") then
						View.round(child)
					elseif child:IsA("Frame") and child.Size.X.Scale == .5 then
						-- Draft's low-memory fallback consists of two gradient strips per row.
						local y = child.Position.Y.Scale + child.Size.Y.Scale/2
						local half = math.sqrt(math.max(0, y*(1-y)))
						child.Position = UDim2.fromScale(if child.Position.X.Scale == 0 then .5-half else .5, child.Position.Y.Scale)
						child.Size = UDim2.new(half,0,child.Size.Y.Scale,1)
					end
				end
				painted = id
			end
			local ratio = math.clamp(hp.Health / math.max(1, hp.MaxHealth), 0, 1)
			bar.Size = UDim2.new(ratio, -2 * ratio, 0, 3)
			ring.Color = if model == lock then View.Gold else View.Ember
			ring.Thickness = if model == lock then 3 else 1
			button.Visible = true
		end
		return {button = button, show = show}
	end

	local items: {typeof(create(1))} = {}
	local function hide()
		gui.Enabled = false
		nextScan = 0
		for _, item in items do item.show(nil, nil) end
	end
	local function reset()
		hide()
		table.clear(slots)
	end
	local function resize()
		hide()
		local w, h = gui.AbsoluteSize.X, gui.AbsoluteSize.Y
		size, pitch, bottom = Portraits.metrics(w, h, (Layout.metrics(w,h)))
		for i, item in items do
			item.button.Size = UDim2.fromOffset(size, size)
			item.button.Position = UDim2.new(1,-8-(i-1)*pitch,1,-bottom)
		end
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	input:GetPropertyChangedSignal("PreferredInput"):Connect(reset)
	player.CharacterRemoving:Connect(reset)
	Rounds.Watch(reset)
	for _, key in {"ShopOpen","HeroSelectionOpen","StatsOpen","DeveloperConsoleOpen","TouchSkillHeld","MeleeAiming","Spectating"} do
		player:GetAttributeChangedSignal(key):Connect(hide)
	end
	resize()
	game:GetService("RunService").Heartbeat:Connect(function()
		local now = os.clock()
		if now < nextScan then return end
		nextScan = now + .2
		local from = origin()
		if not from then
			if gui.Enabled then hide() end
			return
		end
		local visible = Targeting.MeleeHeroes(from, range)
		Portraits.assign(slots, visible)
		if #visible == 0 then
			if gui.Enabled then hide() end
			return
		end
		if #items == 0 then
			for i = 1, capacity do items[i] = create(i) end
			resize()
		end
		local lock = Targeting.MeleeLock()
		for i, item in items do item.show(slots[i], lock) end
		gui.Enabled = true
	end)
end
return table.freeze(Portraits)
