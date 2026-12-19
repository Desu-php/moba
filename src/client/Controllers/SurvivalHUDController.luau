--!strict
local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local RunService=game:GetService("RunService")
local Input=game:GetService("UserInputService")
local Shared=RS:WaitForChild("Shared")
local Minions=require(Shared.Config.MinionConfig)
local VFX=require(script.Parent.VFXController)
local Rounds=require(script.Parent.RoundController)
local View=require(script.Parent.MobaHUDView)
local Layout=require(script.Parent.HUDLayout)
local CameraRules = require(Shared.Combat.CombatCameraRules)
local HUD={}

local started=false
function HUD.Start()
	if started then return end; started=true
	task.spawn(function()
		local state=RS:WaitForChild("SurvivalState",30); if not state then return end
		local player=Players.LocalPlayer
		local gui=Instance.new("ScreenGui"); gui.Name="SurvivalHUD"; gui.ResetOnSpawn=false; gui.DisplayOrder=5
		gui.ScreenInsets=Enum.ScreenInsets.None; gui.Parent=player:WaitForChild("PlayerGui")
		local panel=View.frame(gui,"MatchPanel",UDim2.new(),UDim2.new()); panel.AnchorPoint=Vector2.new(.5,0)
		local scale=Instance.new("UIScale"); scale.Parent=panel
		local clock=View.label(panel,"Clock",UDim2.new(),UDim2.new(),15)
		local score=View.label(panel,"Score",UDim2.new(),UDim2.new(),23); score.TextColor3=View.Gold
		local status=View.label(gui,"Status",UDim2.new(),UDim2.new(),14); status.AnchorPoint=Vector2.new(.5,0); status.TextColor3=View.Gold
		local capacity = (state:GetAttribute("TeamCapacity") or 1) :: number
		local slots: { {frame: Frame,portrait: View.Portrait,name: TextLabel,condition: TextLabel,shade: Frame,team: string,index: number} }={}
		for side,team in {"Blue","Red"} do
			for index=1,capacity do
				local cell=View.frame(panel,team..index,UDim2.new(),UDim2.new()); View.border(cell,if side==1 then Color3.fromRGB(81,151,112) else Color3.fromRGB(186,82,74))
				local portrait=View.portrait(cell,UDim2.new(1,-2,1,-2),UDim2.fromOffset(1,0))
				local shade=View.frame(cell,"Dead",portrait.viewport.Size,UDim2.fromOffset(1,0)); shade.BackgroundTransparency=.35; shade.Visible=false
				local condition=View.label(cell,"Condition",UDim2.new(),UDim2.new(),11); condition.ZIndex=3
				local name=View.label(cell,"Player",UDim2.fromOffset(70,13),UDim2.fromOffset(1,30),9)
				table.insert(slots,{frame=cell,portrait=portrait,name=name,condition=condition,shade=shade,team=team,index=index})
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
		local touch = false
		local function reflow()
			touch = Input.PreferredInput == Enum.PreferredInput.Touch
			gui.ScreenInsets = if touch then Enum.ScreenInsets.DeviceSafeInsets else Enum.ScreenInsets.None
			local width, height = gui.AbsoluteSize.X, gui.AbsoluteSize.Y
			if width < 1 or height < 1 then return end
			-- Never shrink the clock to the scale of a ten-player roster. Reserve
			-- space on both sides for Roblox controls and the quick-buy cards.
			local step = if touch then math.clamp(math.floor((width-450)/(2*capacity)),0,38) else 76
			if step < 22 then step = 0 end
			local center = if touch then 90 else 160
			local side = step*capacity
			local inset = if touch and width < 450 then 56 else 0
			scale.Scale = if touch then 1 else Layout.scale(width,height)
			panel.Size = UDim2.fromOffset(side*2+center,if touch then 42 else Layout.TopHeight)
			panel.Position = UDim2.new(.5,0,0,inset)
			clock.Size = UDim2.fromOffset(center-20,if touch then 17 else 20)
			score.Size = UDim2.fromOffset(center-20,if touch then 23 else 27)
			clock.Position = UDim2.fromOffset(side+10,if touch then 22 else 25)
			score.Position = UDim2.fromOffset(side+10,0)
			score.TextSize = if touch then 18 else 23
			clock.TextSize = if touch then 13 else 15
			local size = if touch then math.max(2,step-2) else 72
			local h = if touch then size else 46
			for _,slot in slots do
				local x = if slot.team=="Blue" then (slot.index-1)*step else side+center+(slot.index-1)*step
				local dx = if touch then 1 elseif slot.team=="Blue" then 4 else -4
				slot.frame.Visible = step > 0
				slot.frame.Position = UDim2.fromOffset(x+dx,if touch then (42-h)/2 else 0)
				slot.frame.Size = UDim2.fromOffset(size,h)
				slot.name.Visible = not touch
				slot.condition.Position = if touch then UDim2.new() else UDim2.fromOffset(1,11)
				slot.condition.Size = if touch then UDim2.fromScale(1,1) else UDim2.fromOffset(70,22)
			end
			endingScale.Scale = math.min(1,math.max(.1,(width-24)/420))
			status.Position = UDim2.new(.5,0,0,inset+panel.Size.Y.Offset*scale.Scale+7)
			status.Size = UDim2.fromOffset(if touch then math.clamp(width-400,148,300) else math.min(460,width-16),25)
			feed.Position = if touch then UDim2.fromOffset(6,58) else UDim2.fromOffset(12,100)
			feed.Size = UDim2.fromOffset(if touch then math.min(228,width*.31) else math.min(320,width*.45),84)
			-- The movement stick and scout controls occupy the lower half.
			if touch and height < 310 then
				feed.Size = UDim2.fromOffset(feed.Size.X.Offset,math.max(51,height*.45-58))
			end
		end
		gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(reflow)
		Input:GetPropertyChangedSignal("PreferredInput"):Connect(reflow)
		reflow()
		Rounds.Watch(function()
			for _,row in rows do row:Destroy() end
			table.clear(rows)
		end)
		local function teamColor(teamId: string): Color3
			local team = state:FindFirstChild(teamId)
			local color = if team then team:GetAttribute("Color") else nil
			return if typeof(color) == "Color3" then color else View.Gold
		end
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
		local nextUpdate=0
		RunService.Heartbeat:Connect(function()
			local now=workspace:GetServerTimeNow(); if now<nextUpdate then return end; nextUpdate=now+.2
			local phase=state:GetAttribute("Phase"); local finished=phase=="Finished"
			local start=state:GetAttribute("StartedAt"); local finish=state:GetAttribute("FinishedAt")
			local elapsed=if typeof(start)=="number" and start>0 then math.max(0,(if finished and typeof(finish)=="number" then finish else now)-start) else 0
			clock.Text=string.format("%02d:%02d",math.floor(elapsed/60),math.floor(elapsed%60))
			local members: {[string]: {Player}}={Blue={},Red={}}
			for _,member in Players:GetPlayers() do
				local id=member:GetAttribute("TeamId")
				if typeof(id)=="string" and members[id] and member:GetAttribute("Spectating")~=true then
					table.insert(members[id],member)
				end
			end
			for _,team in members do table.sort(team,function(a: Player,b: Player) return a.UserId<b.UserId end) end
			local blue=state:FindFirstChild("Blue"); local red=state:FindFirstChild("Red")
			score.Text=string.format(if touch then "%d : %d" else "%d   :   %d",if blue then (blue:GetAttribute("Kills") or 0) :: number else 0,if red then (red:GetAttribute("Kills") or 0) :: number else 0)
			for _,slot in slots do
				local member=members[slot.team][slot.index]; local model=if member then member.Character else nil
				View.updatePortrait(slot.portrait,if slot.frame.Visible then model else nil)
				slot.name.Text=if member then member.DisplayName else "Пусто"
				local humanoid=if model then model:FindFirstChildOfClass("Humanoid") else nil
				local dead=member~=nil and (not humanoid or humanoid.Health<=0)
				slot.shade.Visible=dead; slot.condition.Text=if not member then "—" elseif dead then (if touch then "×" else "Погиб") else ""
				local respawnAt = if member then member:GetAttribute("RespawnAt") else nil
				if dead and not finished and typeof(respawnAt) == "number" then slot.condition.Text = tostring(math.max(0, math.ceil(respawnAt - now))) end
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
		local function drawShot(origin: Vector3,destination: Vector3,kind: string,id: string,target: Model?,epoch: number)
			local team=state:FindFirstChild(id); local color=if team then team:GetAttribute("Color") else Color3.new(1,1,1)
			if kind == "Ranged" then
				VFX.Projectile(origin, destination, color :: Color3, Minions.ProjectileDuration)
				task.delay(Minions.ProjectileDuration, function()
					if Rounds.Accepts(epoch) and target and target.Parent then VFX.Hit(target, destination, false) end
				end)
			elseif target and target.Parent then
				VFX.Hit(target, destination, false)
			end
		end
		shots.OnClientEvent:Connect(function(epoch: number, batch: {{any}})
			if not Rounds.Accepts(epoch) then return end
			local view = CameraRules.view(workspace.CurrentCamera)
			for _, shot in batch do
				if not CameraRules.crosses(view, shot[1], shot[2], 8) then continue end
				drawShot(shot[1], shot[2], shot[3], shot[4], shot[5], epoch)
			end
		end)
	end)
end
return HUD
