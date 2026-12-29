--!strict
local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local RunService=game:GetService("RunService")
local Input=game:GetService("UserInputService")
local Shared=RS:WaitForChild("Shared")
local VFX=require(script.Parent.VFXController)
local Rounds=require(script.Parent.RoundController)
local View=require(script.Parent.MobaHUDView)
local Layout=require(script.Parent.HUDLayout)
local MapRules=require(script.Parent.TacticalMapRules)
local Visibility=require(script.Parent.KamuiVisibility)
local CameraRules = require(Shared.Combat.CombatCameraRules)
local HUD={}

local started=false
function HUD.Start()
	if started then return end; started=true
	task.spawn(function()
		local state=RS:WaitForChild("SurvivalState",30); if not state then return end
		local player=Players.LocalPlayer
		local gui=Instance.new("ScreenGui"); gui.Name="SurvivalHUD"; gui.ResetOnSpawn=false; gui.Enabled=not player:GetAttribute("InVillage"); gui.DisplayOrder=5
		gui.ScreenInsets=Enum.ScreenInsets.None; gui.Parent=player:WaitForChild("PlayerGui")
		local function teamColor(teamId: string): Color3
			local team = state:FindFirstChild(teamId)
			local color = if team then team:GetAttribute("Color") else nil
			return if typeof(color) == "Color3" then color else View.Gold
		end
		local panel=View.frame(gui,"MatchPanel",UDim2.new(),UDim2.new())
		panel.BackgroundTransparency = 1
		local clock=View.label(panel,"Clock",UDim2.new(),UDim2.new(),15)
		clock.BackgroundColor3 = View.Ink
		clock.BackgroundTransparency = .12
		View.fit(clock,17)
		local scores: {[string]: TextLabel} = {}
		local status=View.label(gui,"Status",UDim2.new(),UDim2.new(),14); status.AnchorPoint=Vector2.new(.5,0); status.TextColor3=View.Gold
		status.TextStrokeTransparency = .4
		View.fit(status,14)
		local capacity = (state:GetAttribute("TeamCapacity") or 1) :: number
		local slots: { {frame: Frame,portrait: Frame,hero: string?,condition: TextLabel,shade: Frame,team: string,index: number} }={}
		for _,team in {"Blue","Red"} do
			local color = teamColor(team)
			local score = View.label(panel,team.."Score",UDim2.new(),UDim2.new(),18)
			score.Font = Enum.Font.GothamBold
			score.TextColor3 = color:Lerp(Color3.new(1,1,1),.4)
			score.BackgroundColor3 = View.Ink:Lerp(color,.24)
			score.BackgroundTransparency = .08
			View.fit(score,22)
			scores[team] = score
			for index=1,capacity do
				local cell=View.frame(panel,team..index,UDim2.new(),UDim2.new())
				cell.Visible = false
				cell.BackgroundColor3 = color
				local portrait=View.frame(cell,"Portrait",UDim2.new(1,0,1,-2),UDim2.new())
				portrait.ClipsDescendants=true
				local shade=View.frame(cell,"Dead",portrait.Size,UDim2.new())
				shade.BackgroundTransparency=.25
				shade.ZIndex=2
				local condition=View.label(shade,"Condition",UDim2.fromScale(1,1),UDim2.new(),12)
				condition.Font=Enum.Font.GothamBold
				condition.ZIndex=3
				View.fit(condition,16)
				table.insert(slots,{frame=cell,portrait=portrait,hero=nil,condition=condition,shade=shade,team=team,index=index})
			end
		end
		local ending=View.frame(gui,"Result",UDim2.fromOffset(420,140),UDim2.fromScale(.5,.38)); ending.AnchorPoint=Vector2.new(.5,.5); ending.Visible=false; View.border(ending,View.Gold)
		local endingScale=Instance.new("UIScale"); endingScale.Parent=ending
		local result=View.label(ending,"ResultText",UDim2.new(1,-24,0,58),UDim2.fromOffset(12,16),30)
		local explanation=View.label(ending,"Explanation",UDim2.new(1,-24,0,42),UDim2.fromOffset(12,80),14); explanation.TextWrapped=true
		local feed = Instance.new("Frame")
		feed.Name = "HeroKillFeed"
		feed.BackgroundTransparency = 1
		feed.Parent = gui
		local layout = Instance.new("UIListLayout")
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Padding = UDim.new(0, 3)
		layout.Parent = feed
		local rows: {Frame} = {}
		local serial = 0
		local sideCount = 0
		local function reflow()
			local touch = Input.PreferredInput == Enum.PreferredInput.Touch
			gui.ScreenInsets = if touch then Enum.ScreenInsets.DeviceSafeInsets else Enum.ScreenInsets.None
			local width, height = gui.AbsoluteSize.X, gui.AbsoluteSize.Y
			if width < 1 or height < 1 then return end
			local strip = Layout.matchStrip(width,height,touch,sideCount)
			local side = strip.step*sideCount
			panel.Size = UDim2.fromOffset(strip.width,strip.height)
			panel.Position = UDim2.fromOffset(strip.x,strip.y)
			clock.Size = UDim2.fromOffset(strip.score*2,strip.height)
			clock.Position = UDim2.fromOffset(side+strip.score,0)
			scores.Blue.Size = UDim2.fromOffset(strip.score,strip.height)
			scores.Red.Size = scores.Blue.Size
			scores.Blue.Position = UDim2.fromOffset(side,0)
			scores.Red.Position = UDim2.fromOffset(side+strip.score*3,0)
			local size = strip.step-2
			for _,slot in slots do
				local offset = strip.step*slot.index
				local x = if slot.team=="Blue" then side-offset else strip.width-side+offset-size
				slot.frame.Position = UDim2.fromOffset(x,math.floor((strip.height-size)/2))
				slot.frame.Size = UDim2.fromOffset(size,size)
			end
			endingScale.Scale = math.min(1,math.max(.1,(width-24)/420))
			local below = strip.y+strip.height+3
			local lockBottom = player:GetAttribute("MeleeLockBottom")
			if touch and typeof(lockBottom) == "number" then below = math.max(below,lockBottom+3) end
			-- Leave the map free to drag, including during a triple kill.
			-- On phones the forest statuses also occupy the strip to its right.
			local sideMap = MapRules.size(width,height,touch)
			local feedWidth = if touch then math.min(228,width*.28) else math.min(320,width*.45)
			local feedX = if touch then math.max(sideMap+14+math.min(150,height*.38),(width-feedWidth)/2) else sideMap+14
			local gap = if touch and lockBottom and status.Text == "" then 0 else 25
			feed.Position = UDim2.fromOffset(feedX,if touch then math.max(58,below+gap) else math.max(100,below+25))
			feed.Size = UDim2.fromOffset(feedWidth,84)
			local margin = if touch then math.max(120,feed.Size.X.Offset+10) elseif width < 850 then 120 else 204
			status.Position = UDim2.new(.5,0,0,below)
			status.Size = UDim2.fromOffset(math.clamp(width-2*margin,1,300),25)
			-- The movement stick and combat controls occupy the lower half.
			if touch and height < 310 then
				feed.Size = UDim2.fromOffset(feed.Size.X.Offset,math.max(51,height*.45-58))
			end
		end
		gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(reflow)
		player:GetAttributeChangedSignal("MeleeLockBottom"):Connect(reflow)
		status:GetPropertyChangedSignal("Text"):Connect(function()
			if player:GetAttribute("MeleeLockBottom") then reflow() end
		end)
		Input:GetPropertyChangedSignal("PreferredInput"):Connect(reflow)
		reflow()
		Rounds.Watch(function()
			for _,row in rows do row:Destroy() end
			table.clear(rows)
		end)
		local kill = state:WaitForChild("HeroKill") :: RemoteEvent
		kill.OnClientEvent:Connect(function(attacker: string, attackerTeam: string, victim: string, victimTeam: string, epoch: number)
			if not Rounds.Accepts(epoch) then return end
			if #rows >= 3 then
				rows[1]:Destroy()
				table.remove(rows, 1)
			end
			serial += 1
			local row = View.frame(feed, "HeroKill", UDim2.new(1, 0, 1/3, -4), UDim2.new())
			row.BackgroundTransparency = 0.25
			row.LayoutOrder = serial
			local left = View.label(row, "Killer", UDim2.new(.5, -16, 1, 0), UDim2.fromOffset(4, 0), 14)
			left.Text, left.TextColor3, left.TextXAlignment = attacker, teamColor(attackerTeam), Enum.TextXAlignment.Right
			local icon = View.label(row, "Kill", UDim2.fromOffset(24, 24), UDim2.new(.5, -12, 0, 0), 16)
			icon.Text = "⚔"
			local right = View.label(row, "Victim", UDim2.new(.5, -16, 1, 0), UDim2.new(.5, 12, 0, 0), 14)
			right.Text, right.TextColor3, right.TextXAlignment = victim, teamColor(victimTeam), Enum.TextXAlignment.Left
			table.insert(rows, row)
			task.delay(5, function()
				local index = table.find(rows, row)
				if index then table.remove(rows, index); row:Destroy() end
			end)
		end)
		local arenaHUD=require(script.Parent.ArenaHUD).mount(state)
		local nextUpdate=0
		RunService.Heartbeat:Connect(function()
			local now=workspace:GetServerTimeNow(); if now<nextUpdate then return end; nextUpdate=now+.2
			gui.Enabled=not player:GetAttribute("InVillage")
			if not gui.Enabled then return end
			local phase=state:GetAttribute("Phase"); local finished=phase=="Finished"
			local arena=state:GetAttribute("MatchMode")=="Arena"
			panel.Visible=not arena
			status.Visible=not arena
			arenaHUD(arena,finished,now)
			if arena then ending.Visible=false;return end
			local start=state:GetAttribute("StartedAt"); local finish=state:GetAttribute("FinishedAt")
			local elapsed=if typeof(start)=="number" and start>0 then math.max(0,(if finished and typeof(finish)=="number" then finish else now)-start) else 0
			clock.Text=string.format("%02d:%02d",math.floor(elapsed/60),math.floor(elapsed%60))
			local members: {[string]: {Player}}={Blue={},Red={}}
			for _,member in Players:GetPlayers() do
				local id=member:GetAttribute("TeamId")
				if typeof(id)=="string" and members[id] and member:GetAttribute("Spectating")~=true
					and typeof(member:GetAttribute("HeroId"))=="string" then
					table.insert(members[id],member)
				end
			end
			for _,team in members do table.sort(team,function(a: Player,b: Player) return a.UserId<b.UserId end) end
			local count = math.min(capacity,math.max(#members.Blue,#members.Red))
			if count ~= sideCount then
				sideCount = count
				reflow()
			end
			for id,score in scores do
				local team = state:FindFirstChild(id)
				score.Text = tostring(if team then team:GetAttribute("Kills") or 0 else 0)
			end
			for _,slot in slots do
				local member=members[slot.team][slot.index]
				-- Lane bot bodies can stream out. The scoreboard is round-scoped.
				local side=if not member and slot.index==1 then state:FindFirstChild(slot.team) else nil
				local hero=if member then member:GetAttribute("HeroId") elseif side then side:GetAttribute("TrainingHero") else nil
				if typeof(hero)~="string" then
					if slot.frame.Visible then
						slot.frame.Visible = false
						slot.portrait:ClearAllChildren()
						slot.hero=nil
					end
					continue
				end
				slot.frame.Visible = true
				local model=if member then member.Character else nil
				-- Share draft artwork with the target selector. A KO removes
				-- the character model but must keep the portrait and its timer.
				if slot.hero~=hero then
					slot.hero=hero
					slot.portrait:ClearAllChildren()
					require(script.Parent.DraftPortraits).draw(slot.portrait,hero)
				end
				local humanoid=if model then model:FindFirstChildOfClass("Humanoid") else nil
				local respawnAt=if member then member:GetAttribute("RespawnAt") elseif side then side:GetAttribute("TrainingRespawnAt") else nil
				local dead=if member then not humanoid or humanoid.Health<=0 else typeof(respawnAt)=="number"
				slot.shade.Visible=dead
				if dead then
					slot.condition.Text = if not finished and typeof(respawnAt) == "number"
						then tostring(math.max(0, math.ceil(respawnAt - now))) else "×"
				end
			end
			status.Text=if phase=="WaitingForPlayers" then "Ожидание игроков" elseif phase=="SelectingHeroes" then "Выбор героев" elseif phase=="Preparing" then "Начало через "..math.max(0,math.ceil((state:GetAttribute("PreparationEnds") :: number)-now)) elseif not finished and player:GetAttribute("Spectating")==true then "Наблюдение" else ""
			ending.Visible=finished
			local siege = state:GetAttribute("CoreDamageMultiplier")
			if phase == "InProgress" and status.Text == "" and typeof(siege) == "number" and siege > 1 then
				status.Text = string.format("Урон по базе ×%g", siege)
			end
			local winner=state:GetAttribute("Winner"); local team=player:GetAttribute("TeamId")
			result.Text=if winner==team then "ПОБЕДА" elseif typeof(team)=="string" then "ПОРАЖЕНИЕ" else "МАТЧ ЗАВЕРШЁН"
			result.TextColor3=if winner==team then Color3.fromRGB(127,192,111) else View.Gold
			local winningTeam=if typeof(winner)=="string" then state:FindFirstChild(winner) else nil
			explanation.Text=if winningTeam then tostring(winningTeam:GetAttribute("DisplayName")).."\n"..(if winner==team then "Вражеский трон разрушен" elseif typeof(team)=="string" then "Ваш трон разрушен" else "Трон разрушен") else "Трон разрушен"
		end)
		local shots=state:WaitForChild("MinionShot") :: UnreliableRemoteEvent
		shots.OnClientEvent:Connect(function(epoch: number, batch: {{any}})
			if not Rounds.Accepts(epoch) then return end
			local view = CameraRules.view(workspace.CurrentCamera)
			for _, shot in batch do
				if not CameraRules.crosses(view, shot[1], shot[2], 8) then continue end
				-- Both attack types arrive on contact. A thrown weapon has
				-- already completed its flight by this server confirmation.
				local target = shot[3]
				if target and target.Parent and Visibility.presentation(target)<1 then
					VFX.Hit(target, shot[2], false)
				end
			end
		end)
	end)
end
return HUD
