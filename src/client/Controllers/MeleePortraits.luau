--!strict
-- Preserve slot identity when HP, distance or the order of candidates changes.
local Portraits = {CardHeight = 42}
local capacity = 5
local cardHeight = Portraits.CardHeight
local names: {[string]: string} = {
	Hero = "Шиноби", Minion = "Миньон", Monster = "Монстр", Jungle = "Монстр",
	Boss = "Босс", JungleBoss = "Босс", Tower = "Башня", Base = "База",
	Summon = "Призыв", WatchBell = "Колокол",
}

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

-- Use the live score strip, which can drop to a second row in a full match.
-- Reserve all portrait slots even if only one enemy is currently in view.
function Portraits.cardMetrics(width: number, height: number, scoreBottom: number, mapSize: number,
	size: number, pitch: number, bottom: number): (number, number, number)
	local top = scoreBottom + 4
	local left, right = mapSize + 14, width - 122
	if top + cardHeight + 2 > height - bottom - size and size > 0 then
		right = math.min(right, width - 12 - size - (capacity-1)*pitch)
	end
	-- Short displays can put the upper favourite slot next to the card.
	if top + cardHeight + 2 > height - bottom then
		right = math.min(right, width - math.ceil(bottom * 284/265) - 4)
	end
	local w = math.min(202, right-left)
	if w < 134 or top + cardHeight > height then return 0, 0, 0 end
	return math.clamp(math.floor((width-w)/2), left, right-w), top, w
end

function Portraits.health(hp: number, maxHP: number): (number, number, number)
	local maximum = math.max(1,math.round(maxHP))
	local value = math.clamp(if hp > 0 then math.max(1, math.round(hp)) else 0, 0, maximum)
	return value, maximum, math.clamp(hp / math.max(1, maxHP), 0, 1)
end

function Portraits.mount(toggle: (Model) -> ())
	local I18n = require(script.Parent.Parent.Localization)
	local input = game:GetService("UserInputService")
	local players = game:GetService("Players")
	local player = players.LocalPlayer
	local storage = game:GetService("ReplicatedStorage")
	local range = require(storage.Shared.Combat.MeleeOrders).LockRadius
	local Camera = require(script.Parent.CameraController)
	local Abilities = require(script.Parent.AbilityController)
	local Throw = require(script.Parent.ItemThrowInput)
	local Targeting = require(script.Parent.AbilityTargeting)
	local Identity = require(game:GetService("ReplicatedStorage").Shared.Game.CloneIdentity)
	local function identity(model: Model): Model
		local id = Identity.cloneOwnerId(model)
		local owner = if id then players:GetPlayerByUserId(id) else nil
		return (owner and owner.Character) or model
	end
	local Rounds = require(script.Parent.RoundController)
	local Layout = require(script.Parent.TouchLayout)
	local MapRules = require(script.Parent.TacticalMapRules)
	local Heroes = require(storage.Shared.Config.HeroConfig).Heroes
	local Forest = require(storage.Shared.Config.JungleConfig).Profiles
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
	local mix = Random.new()
	Targeting.OnEnemyCopy(function(owner,id)
		-- Leave unrelated portraits in place. Refill vacated slots from a
		-- shuffled set, so the old slot no longer follows the original.
		for i,model in slots do
			if Identity.belongsTo(model,owner,id) then slots[i] = nil end
		end
		nextScan = 0
	end)
	local function origin(): Vector3?
		if input.PreferredInput ~= Enum.PreferredInput.Touch or not Camera.CanMove()
			or player:GetAttribute("Eliminated") or player:GetAttribute("Spectating")
			or player:GetAttribute("TouchSkillHeld") or player:GetAttribute("MeleeAiming")
			or player:GetAttribute("SelectingCloneTarget") or Abilities.SelectedAbility() or Throw.selected()
			or not Rounds.Accepts(Rounds.Current()) then return nil end
		local match = storage:FindFirstChild("SurvivalState")
		if match and match:GetAttribute("Phase") ~= "InProgress" then return nil end
		local own = player.Character
		if not own or own:GetAttribute("CombatDisabled") or Abilities.ThrowEquipped(own) then return nil end
		local hp = own:FindFirstChildOfClass("Humanoid")
		local root = own:FindFirstChild("HumanoidRootPart")
		return if hp and hp.Health > 0 and root and root:IsA("BasePart") then root.Position else nil
	end

	-- A purchase receipt can cover the portrait strip, but never the unlock control.
	local function hasRoom(): boolean
		if size == 0 then return false end
		local top = gui.AbsoluteSize.Y - bottom - size
		if top < 134 then
			local hud = playerGui:FindFirstChild("HeroHUD")
			local shop = if hud then hud:FindFirstChild("QuickShop") else nil
			local receipt = if shop and shop:IsA("Frame") and shop.Visible then shop:FindFirstChild("Feedback") else nil
			if receipt and receipt:IsA("TextLabel") and receipt.Visible
				and receipt.AbsolutePosition.Y+receipt.AbsoluteSize.Y > gui.AbsolutePosition.Y+top then return false end
		end
		return true
	end

	local function paint(art: Frame, id: string)
		art:ClearAllChildren()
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
		local track = View.frame(button, "Health", UDim2.new(.88,0,0,7), UDim2.new(.06,0,1,-7))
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
		button.InputBegan:Connect(function(touch: InputObject)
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
			local id = if model then identity(model):GetAttribute("HeroId") else nil
			if not model or not hp or hp.Health <= 0 or typeof(id) ~= "string" then
				button.Visible = false
				return
			end
			if painted ~= id then
				paint(art,id)
				painted = id
			end
			local ratio = math.clamp(hp.Health / math.max(1, hp.MaxHealth), 0, 1)
			bar.Size = UDim2.new(ratio, -2 * ratio, 0, 5)
			ring.Color = if model == lock then View.Gold else View.Ember
			ring.Thickness = if model == lock then 3 else 1
			button.Visible = true
		end
		return {button = button, show = show}
	end

	-- One card per local HUD. The same slot also works for a tower or minion
	-- even if no enemy heroes are on screen.
	local function createCard()
		local offset = UDim2.fromOffset
		local card = View.frame(gui,"LockedTarget",UDim2.new(),UDim2.new())
		card.Visible = false
		card.BackgroundColor3 = Color3.new(1,1,1)
		View.round(card,10)
		View.tint(card,Color3.fromRGB(37,52,67),View.Ink)
		View.rim(card,View.Brass,1.5)
		local seal = View.frame(card,"Seal",offset(32,32),offset(5,5))
		View.round(seal)
		View.rim(seal,View.Gold,1.5)
		local art = View.frame(seal,"Portrait",offset(30,30),offset(1,1))
		art.BackgroundTransparency = 1
		art:SetAttribute("RoundArt",true)
		local mark = View.frame(seal,"Reticle",offset(16,16),offset(8,8))
		mark.BackgroundTransparency = 1
		View.round(mark)
		View.rim(mark,View.Gold,2)
		local dot = View.frame(mark,"Center",offset(6,6),offset(5,5))
		dot.BackgroundColor3 = View.Gold
		View.round(dot)
		local badge = View.label(seal,"Level",offset(17,14),offset(18,20),11)
		badge.ZIndex = 2
		badge.BackgroundTransparency = 0
		badge.BackgroundColor3 = View.Ink
		badge.Font = Enum.Font.GothamBold
		View.round(badge,4)
		View.rim(badge,View.Brass,1)
		local title = View.label(card,"TargetName",UDim2.new(1,-86,0,16),offset(43,2),13)
		title.Font = Enum.Font.GothamBold
		title.TextColor3 = Color3.fromRGB(255,221,159)
		local track = View.frame(card,"Health",UDim2.new(1,-86,0,7),offset(43,18))
		track.BackgroundColor3 = View.Ink
		View.round(track,3)
		local bar = View.frame(track,"Fill",UDim2.new(),offset(1,1))
		bar.BackgroundColor3 = Color3.fromRGB(255,108,92)
		View.round(bar,2)
		local hpText = View.label(card,"HealthText",UDim2.new(1,-86,0,15),offset(43,25),12)
		hpText.Font = Enum.Font.GothamBold
		View.fit(hpText,12)
		local unlock = Instance.new("TextButton")
		unlock.Name = "Unlock"
		unlock.Size = offset(cardHeight,cardHeight)
		unlock.Position = UDim2.new(1,-cardHeight,0,0)
		unlock.BackgroundTransparency = 1
		unlock.Text = ""
		unlock.Parent = card
		local cross = View.label(unlock,"Cross",offset(26,26),offset(8,8),23)
		cross.BackgroundTransparency = 0
		cross.BackgroundColor3 = View.Ink
		cross.Font = Enum.Font.GothamBold
		cross.Text = "×"
		cross.TextColor3 = View.Gold
		View.round(cross)
		View.rim(cross,View.Brass,1)
		local current: Model? = nil
		local pressed: InputObject? = nil
		local painted: string? = nil
		local function clear()
			if not current then return end
			pressed, current = nil, nil
			card.Visible = false
			player:SetAttribute("MeleeLockBottom",nil)
		end
		unlock.InputBegan:Connect(function(touch: InputObject)
			if touch.UserInputType == Enum.UserInputType.Touch then pressed = touch end
		end)
		unlock.Activated:Connect(function(touch: InputObject)
			local target = current
			if target and pressed == touch and Targeting.MeleeLock() == target then
				toggle(target)
				clear()
				nextScan = 0
			end
		end)
		local function show(model: Model)
			local hp = model:FindFirstChildOfClass("Humanoid")
			if not hp or hp.Health <= 0 then clear(); return end
			local hud = playerGui:FindFirstChild("SurvivalHUD")
			local strip = hud and hud:FindFirstChild("MatchPanel")
			local scoreBottom = if strip and strip:IsA("Frame") then strip.Position.Y.Offset + strip.Size.Y.Offset else 32
			local w,h = gui.AbsoluteSize.X,gui.AbsoluteSize.Y
			local x,y,width = Portraits.cardMetrics(w,h,scoreBottom,MapRules.size(w,h,true),size,pitch,bottom)
			if width == 0 then clear(); return end
			if current ~= model then current, pressed = model, nil end
			local source = identity(model)
			local kind = source:GetAttribute("EntityKind") :: string
			local id = source:GetAttribute("HeroId") :: string?
			local owner = model:GetAttribute("SummonOwner")
			local user = if kind == "Hero" then players:GetPlayerFromCharacter(source) else nil
			if kind == "Summon" and typeof(owner) == "number" and model:GetAttribute("NpcSkin") then
				-- A copy wearing its owner's costume should retain that hero's identity.
				user = players:GetPlayerByUserId(owner)
				if not id and user then id = user:GetAttribute("HeroId") :: string? end
			end
			local hero = if id and (kind == "Hero" or kind == "Summon") then Heroes[id] else nil
			local guard = model:GetAttribute("GuardName")
			local wild = Forest[model:GetAttribute("ForestKind") :: string]
			if hero and id then
				if painted ~= id then paint(art,id); painted = id end
				I18n.set(title, hero.Name:split(" · ")[1])
			elseif typeof(guard) == "string" then
				I18n.set(title, guard)
			elseif wild then
				I18n.set(title, if model:GetAttribute("PackSlot") == 1 then wild.name else wild.young or wild.name)
			else
				I18n.set(title, names[kind] or "Цель")
			end
			art.Visible, mark.Visible = hero ~= nil, hero == nil
			local stats = if user then user:FindFirstChild("HeroState") elseif source:GetAttribute("TrainingBotId") then source else nil
			local level = stats and stats:GetAttribute("Level")
			badge.Visible = typeof(level) == "number"
			if badge.Visible then badge.Text = tostring(level) end
			local value, maximum, ratio = Portraits.health(hp.Health,hp.MaxHealth)
			bar.Size = UDim2.new(ratio,-2*ratio,0,5)
			hpText.Text = if (user or source:GetAttribute("TrainingBotId")) and kind == "Hero" then string.format("%d%%",math.ceil(ratio*100)) else string.format("%d / %d",value,maximum)
			card.Position, card.Size = offset(x,y),offset(width,cardHeight)
			card.Visible = true
			if player:GetAttribute("MeleeLockBottom") ~= y+cardHeight then
				player:SetAttribute("MeleeLockBottom",y+cardHeight)
			end
		end
		return {clear=clear, show=show}
	end
	local card: typeof(createCard())? = nil
	local items: {typeof(create(1))} = {}
	local function hide()
		gui.Enabled = false
		nextScan = 0
		if card then card.clear() end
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
	player:GetAttributeChangedSignal("MeleeButton"):Connect(function()
		if not player:GetAttribute("MeleeButton") then nextScan = 0 end
	end)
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
		local visible = if hasRoom() then Targeting.MeleeHeroes(from, range) else {}
		-- Shuffle candidates only. assign preserves all established slots.
		mix:Shuffle(visible)
		Portraits.assign(slots, visible)
		local lock = Targeting.MeleeLock()
		if not lock and #visible == 0 then
			if gui.Enabled then hide() end
			return
		end
		if #visible > 0 and #items == 0 then
			for i = 1, capacity do items[i] = create(i) end
			resize()
		end
		for i, item in items do item.show(slots[i], lock) end
		if lock then
			local active = card or createCard()
			card = active
			active.show(lock)
		elseif card then
			card.clear()
		end
		gui.Enabled = true
	end)
end
return table.freeze(Portraits)
