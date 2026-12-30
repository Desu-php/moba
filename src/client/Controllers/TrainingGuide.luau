--!strict
-- UI only. The existing controllers report what the player actually did.
local Input = game:GetService("UserInputService")
local player = game:GetService("Players").LocalPlayer
local I18n = require(script.Parent.Parent.Localization)
local View = require(script.Parent.MobaHUDView)
local Settings = require(script.Parent.AccountSettings)
local Lesson = require(script.Parent.TrainingLesson)
local Progression = require(game.ReplicatedStorage.Shared.Abilities.HeroAbilityProgression)
local xy = UDim2.fromOffset
local Guide = {observe=function(_key:string,_value:any?,_epoch:any?) end}
local firstAimed: {[string]:string} = {Neji="NejiPalm", Zabuza="ZabuzaPrison", Nagato="BanshoTenin"}

local function instruction(action: Lesson.Action, touch: boolean, arena: boolean): string
	if action=="Move" then
		return if touch then "Для движения потяни стик слева." else "Двигайся клавишами W A S D."
	elseif action=="Attack" then
		return if touch then "Подойди к врагу и нажми кнопку атаки справа." else "Атакуй врага левой кнопкой мыши."
	elseif action=="Cancel" then
		-- Some kits start with self casts only. An aimed shop item shares the
		-- same pointer and cancel controls and can be used before leveling up.
		local hero = tostring(player:GetAttribute("HeroId"))
		local stats = player:FindFirstChild("HeroState")
		local level = if stats then (stats:GetAttribute("Level") or 1) :: number else 1
		local model = player.Character
		local selected = player:GetAttribute("SelectingItem") or player:GetAttribute("SelectingCloneTarget") or player:GetAttribute("TouchSkillHeld")
		if not selected and hero=="OrangeNinja" and Progression.unlocked(hero,"KcmDash",level)
			and model and not model:GetAttribute("KcmActive") and not model:GetAttribute("KuramaActive") then
			return "Включи KCM для прицельного рывка."
		end
		if not selected and not arena and ((firstAimed[hero] and not Progression.unlocked(hero,firstAimed[hero],level))
			or (hero=="OrangeNinja" and not Progression.unlocked(hero,"KcmDash",level))) then
			return if touch then "Коснись золота. Купи сюрикен и выбери его в инвентаре."
				else "Открой лавку (B). Купи сюрикен и выбери его в инвентаре."
		end
		if player:GetAttribute("SelectingItem") then
			return if touch then "Коснись ×, чтобы отменить бросок." else "Прицелься и отмени бросок правой кнопкой мыши."
		end
		return if touch then "Потяни от кнопки направленной техники. Для отмены отпусти над ×."
			else "Выбери направленную технику и прицелься. Правая кнопка мыши отменяет прицел."
	elseif action=="Cast" then
		return if touch then "Коснись техники или веди палец к значку в веере."
			else "Выбери технику. Если появился прицел, нажми левую кнопку мыши."
	end
	return if arena then "Подбери артефакт. Подойди к другому и нажми «Заменить»."
		else "Проведи крипов к башне врага. Если башен нет, иди к трону."
end

local function button(parent: Instance,name: string,caption: string): TextButton
	local b = Instance.new("TextButton")
	b.Name,b.BorderSizePixel,b.AutoButtonColor = name,0,true
	b.Font,b.TextScaled,b.TextColor3 = Enum.Font.GothamBold,true,View.Text
	b.BackgroundColor3 = View.Card
	local padding = Instance.new("UIPadding",b)
	padding.PaddingLeft,padding.PaddingRight = UDim.new(0,5),UDim.new(0,5)
	Instance.new("UITextSizeConstraint",b).MaxTextSize = 14
	View.round(b,7)
	View.rim(b,View.Brass,1).Transparency = .45
	I18n.set(b,caption)
	b.Parent = parent
	return b
end

function Guide.exitButton(parent: Instance,state: Instance): TextButton
	local exit = button(parent,"ExitTraining","В деревню")
	exit.Activated:Connect(function()
		-- The shop may have opened after the last HUD tick.
		if player:GetAttribute("ShopOpen") or player:GetAttribute("InVillage") or not workspace:GetAttribute("TrainingSize") then return end
		local remote = state:FindFirstChild("ArenaReturn")
		if remote and remote:IsA("RemoteEvent") then
			remote:FireServer("ExitTraining",state:GetAttribute("RoundId"))
		end
	end)
	return exit
end

function Guide.mount(state: Instance)
	local gui = Instance.new("ScreenGui")
	gui.Name,gui.ResetOnSpawn,gui.DisplayOrder,gui.Enabled = "TrainingGuide",false,22,false
	gui.ScreenInsets,gui.ZIndexBehavior = Enum.ScreenInsets.CoreUISafeInsets,Enum.ZIndexBehavior.Sibling
	local playerGui = player:WaitForChild("PlayerGui")
	gui.Parent = playerGui
	local bar = View.frame(gui,"Lesson",UDim2.new(),UDim2.new())
	bar.AnchorPoint,bar.BackgroundColor3,bar.BackgroundTransparency = Vector2.new(.5,0),View.Ink,.07
	View.round(bar,10)
	View.rim(bar,View.Brass,1)
	local count = View.label(bar,"Step",xy(32,32),UDim2.new(0,7,.5,-16),13)
	count.BackgroundColor3,count.BackgroundTransparency,count.TextColor3 = View.Card,0,View.Gold
	count.Font = Enum.Font.GothamBold
	View.round(count)
	View.rim(count,View.Brass,1)
	View.fit(count,13)
	local hint = View.label(bar,"Hint",UDim2.new(),xy(45,4),16)
	hint.TextWrapped = true
	View.fit(hint,16)
	local toggle = button(bar,"Toggle","Обучение")
	toggle.TextColor3 = View.Gold
	local exit = Guide.exitButton(bar,state)
	local epoch: number? = nil
	local manual = false
	local reported = -1
	local finishedAt = 0
	local function objectives(): number
		return (player:GetAttribute("TrainingObjective") or 0) :: number
	end
	local function key(): string?
		return Lesson.preference(tostring(state:GetAttribute("MatchMode")))
	end
	toggle.Activated:Connect(function()
		local field = key()
		if not field or not gui.Enabled or epoch~=state:GetAttribute("RoundId") then return end
		finishedAt = 0
		manual = true
		if Lesson.nextStep(objectives()) then
			Guide.observe("Lesson","Skipped",epoch)
			Lesson.stop()
			if player:GetAttribute(field) ~= "Completed" then Settings.set(field,"Skipped") end
		else
			reported = -1
			Lesson.start(objectives())
		end
	end)
	-- Reuse the shared HUD cadence. An account snapshot may arrive after spawn.
	return function(playing: boolean,now: number)
		local field = if playing and workspace:GetAttribute("TrainingSize") and not player:GetAttribute("Spectating") then key() else nil
		local round = state:GetAttribute("RoundId")
		if not field or typeof(round)~="number" then
			if epoch then Lesson.stop();gui.Enabled=false;epoch=nil end
			return
		end
		if epoch ~= round then
			epoch,manual,finishedAt,reported = round,false,0,-1
			Lesson.start(objectives())
		end
		-- A request from village preferences may arrive after the first
		-- training frame. Consume it once, only in the requested mode.
		local replay = "Replay"..field
		if player:GetAttribute(replay)==true then
			if not manual then
				manual,reported,finishedAt=true,-1,0
				Lesson.start(objectives())
			end
			Settings.set(replay,false)
		end
		if not manual and player:GetAttribute(field) then Lesson.stop() end
		local action,index,total = Lesson.nextStep(objectives())
		local completed=if action then index-1 else index
		if (action or index==total) and completed>reported then
			reported=completed
			Guide.observe("Lesson",completed,epoch)
		end
		if not action and index==total then
			Lesson.stop()
			finishedAt = now+3
			Settings.set(field,"Completed")
		end
		local touch = Input.PreferredInput==Enum.PreferredInput.Touch
		local arena = field=="TutorialArena"
		local panel = if arena then playerGui:FindFirstChild("ArenaHUD") else nil
		local standings = panel and panel:FindFirstChild("Results")
		local covered = player:GetAttribute("ShopOpen") or player:GetAttribute("StatsOpen")
			or (standings and standings:IsA("Frame") and standings.Visible)
		local expanded = not covered and (action~=nil or now<finishedAt)
		local width = gui.AbsoluteSize.X
		local compact = touch or width<730
		local narrow = width<640
		local portrait = narrow and gui.AbsoluteSize.Y>width
		local side = if narrow then 66 elseif compact then 76 else 96
		local height = if touch then (if portrait then 58 else 50) else 46
		local span = if expanded then math.min(if compact then 404 else 540,width-8,if portrait then width else math.max(310,width-265))
			else (if covered then side+8 else 2*side+12)
		local y = if covered then 4 elseif portrait then 148 elseif arena then 52 else 26
		local lock = player:GetAttribute("MeleeLockBottom")
		if not covered and touch and typeof(lock)=="number" then
			-- The lock card uses device insets. Do not add the top bar twice.
			local targets = playerGui:FindFirstChild("MeleePortraits")
			local inset = if targets and targets:IsA("ScreenGui") then targets.AbsolutePosition.Y-gui.AbsolutePosition.Y else 0
			y=math.max(y,lock+inset+4)
		end
		bar.Position,bar.Size = UDim2.new(.5,0,0,y),xy(span,height)
		exit.Position,exit.Size = xy(span-side-4,4),xy(side,height-8)
		toggle.Position,toggle.Size = xy(span-2*side-8,4),exit.Size
		hint.Size = xy(math.max(0,span-2*side-59),height-8)
		count.Visible,hint.Visible,toggle.Visible = expanded,expanded,not covered
		if expanded then
			count.Text = if action then index.."/"..total else "✓"
			I18n.set(hint,if action then instruction(action,touch,arena) else "Обучение пройдено!")
		end
		I18n.set(toggle,if action then "Пропустить" else "Обучение")
		-- The guide renders above combat. Keep the whole arc and the cancel button reachable.
		gui.Enabled = not player:GetAttribute("ShopOpen") and not player:GetAttribute("StatsOpen")
			and not player:GetAttribute("TouchSkillHeld") and not player:GetAttribute("MeleeAiming")
	end
end

return Guide
