--!strict
local Players = game:GetService("Players")
local Run = game:GetService("RunService")
local Input = game:GetService("UserInputService")
local Obito = require(game.ReplicatedStorage.Shared.Abilities.ObitoDefinitions)
local Map = require(game.ReplicatedStorage.Shared.Config.MapConfig)
local Sight = require(game.ReplicatedStorage.Shared.Combat.ObitoKamuiSight)
local M = {}
local gold = Color3.fromRGB(236, 201, 129)
local player = Players.LocalPlayer

local function position(point: Vector3): UDim2
	local offset = point - Map.Origin
	return UDim2.fromScale(.5 + offset.X / Map.GroundSize.X, .5 + offset.Z / Map.GroundSize.Z)
end

local function button(parent: Instance, name: string, caption: string): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.BackgroundColor3 = Color3.fromRGB(44, 42, 55)
	b.BorderSizePixel = 0
	b.TextColor3 = Color3.fromRGB(244, 239, 227)
	b.Font = Enum.Font.GothamMedium
	b.TextSize = 15
	b.Text = caption
	b.Parent = parent
	return b
end

function M.new(screen: ScreenGui, cast: (any)->boolean, message: ()->string)
	local shortcut = button(screen, "ObitoKamuiExit", "E   Карта Камуи")
	shortcut.AnchorPoint = Vector2.new(.5, 0)
	shortcut.Position = UDim2.fromScale(.5, .10)
	shortcut.Size = UDim2.fromOffset(166, 36)
	shortcut.Visible = false
	local overlay = button(screen, "ObitoKamuiMap", "")
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.BackgroundTransparency = .16
	overlay.AutoButtonColor = false
	overlay.Modal = true
	overlay.Visible = false
	overlay.ZIndex = 40
	local board = button(overlay, "Battlefield", "")
	board.BackgroundColor3 = Color3.fromRGB(38, 53, 49)
	board.AutoButtonColor = false
	board.AnchorPoint = Vector2.new(.5, .5)
	board.Position = UDim2.fromScale(.5, .5)
	board.Size = UDim2.fromScale(.87, .66)
	board.ZIndex = 41
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = Map.GroundSize.X / Map.GroundSize.Z
	aspect.Parent = board
	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.TextColor3 = gold
	title.Font = Enum.Font.GothamMedium
	title.TextSize = 15
	title.TextWrapped = true
	title.Size = UDim2.fromScale(.96, .12)
	title.Position = UDim2.fromScale(.02, .025)
	title.ZIndex = 43
	title.Parent = overlay
	local closeButton = button(overlay, "Cancel", "Закрыть карту")
	closeButton.AnchorPoint = Vector2.new(.5, 1)
	closeButton.Position = UDim2.fromScale(.5, .97)
	closeButton.Size = UDim2.fromOffset(150, 38)
	closeButton.ZIndex = 43
	local function route(points: {Vector3}, color: Color3, width: number)
		for i=2,#points do
			local a,b=points[i-1],points[i]
			local segment=Instance.new("Frame")
			segment.AnchorPoint=Vector2.new(.5,.5)
			segment.Position=position(Map.Origin+(a+b)/2)
			segment.Size=UDim2.new((b-a).Magnitude/Map.GroundSize.X,0,0,width)
			segment.Rotation=math.deg(math.atan2(b.Z-a.Z,b.X-a.X))
			segment.BackgroundColor3=color
			segment.BorderSizePixel=0
			segment.ZIndex=42
			segment.Parent=board
		end
	end
	for _,path in Map.Paths do route(path,Color3.fromRGB(76,90,73),3) end
	for _,lane in Map.Routes do route(lane,Color3.fromRGB(170,154,119),5) end
	local function marker(name: string, caption: string, color: Color3): TextButton
		local b=button(board,name,caption)
		b.AnchorPoint=Vector2.new(.5,.5)
		b.Size=UDim2.fromOffset(24,24)
		b.TextColor3=color
		b.ZIndex=43
		local corner=Instance.new("UICorner");corner.CornerRadius=UDim.new(1,0);corner.Parent=b
		return b
	end
	for _,team in {"Blue","Red"} do
		local layout=(Map.Teams :: {[string]: {Base: Vector3}})[team]
		local base=marker(team,"◆",if team=="Blue" then Color3.fromRGB(106,183,250) else Color3.fromRGB(247,128,123))
		local world=Map.Origin+layout.Base
		base.Position=position(world)
		base.Activated:Connect(function() cast(world) end)
	end
	local entry=marker("Entry","↩",gold)
	local function close()
		overlay.Visible=false
		player:SetAttribute("ObitoKamuiMapOpen",nil)
	end
	local function open()
		local c=player.Character
		if not c or not c:GetAttribute("ObitoDimension") then return end
		overlay.Visible=true
		player:SetAttribute("ObitoKamuiMapOpen",true)
	end
	local function toggle()
		if overlay.Visible then close() else open() end
	end
	shortcut.Activated:Connect(toggle)
	closeButton.Activated:Connect(close)
	entry.Activated:Connect(function()
		local c=player.Character
		local point=if c then c:GetAttribute("ObitoKamuiEntry") else nil
		if typeof(point)=="Vector3" then cast(point) end
	end)
	board.Activated:Connect(function(input)
		local p=Vector2.new(input.Position.X,input.Position.Y)-board.AbsolutePosition
		local uv=p/board.AbsoluteSize
		if uv.X>=0 and uv.X<=1 and uv.Y>=0 and uv.Y<=1 then
			cast(Map.Origin+Vector3.new((uv.X-.5)*Map.GroundSize.X,0,(uv.Y-.5)*Map.GroundSize.Z))
		end
	end)
	Input.InputBegan:Connect(function(input)
		if overlay.Visible and (input.UserInputType==Enum.UserInputType.MouseButton2 or input.KeyCode==Enum.KeyCode.Escape) then close() end
	end)
	local markers: {[Model]: TextButton}={}
	local nextAt=0
	local function refresh()
		local c=player.Character
		local h=if c then c:FindFirstChildOfClass("Humanoid") else nil
		local away=c~=nil and h~=nil and h.Health>0 and c:GetAttribute("ObitoDimension")==true
		if not away then close() end
		shortcut.Visible=away and not overlay.Visible
		if not c or not overlay.Visible then return end
		local from=c:GetAttribute("ObitoKamuiEntry")
		entry.Visible=typeof(from)=="Vector3"
		if typeof(from)=="Vector3" then entry.Position=position(from) end
		local feedback=message()
		title.Text=if feedback~="" and feedback~=Obito.ControlsHint then feedback else "Выберите точку выхода   •   ↩ Место входа"
		local shown: {[Model]: boolean}={}
		for _,other in Players:GetPlayers() do
			local model=other.Character
			if not model or model==c or model:GetAttribute("ObitoRealm") then continue end
			local health=model:FindFirstChildOfClass("Humanoid")
			if not health or health.Health<=0 or model:GetAttribute("RoundId")~=c:GetAttribute("RoundId") then continue end
			local ally=model:GetAttribute("TeamId")==c:GetAttribute("TeamId")
			if not ally and not Sight.canSpot(c,model) then continue end
			shown[model]=true
			local dot=markers[model]
			if not dot then
				dot=marker(other.Name,if ally then "●" else "×",if ally then Color3.fromRGB(105,211,175) else Color3.fromRGB(248,112,107))
				dot.Activated:Connect(function() cast(if ally then model:GetPivot().Position else model) end)
				markers[model]=dot
			end
			dot.Position=position(model:GetPivot().Position)
		end
		for model,dot in markers do if not shown[model] then dot:Destroy();markers[model]=nil end end
	end
	player.CharacterRemoving:Connect(close)
	Run.Heartbeat:Connect(function()
		if os.clock()<nextAt then return end
		nextAt=os.clock()+.1
		refresh()
	end)
	return {toggle=toggle,close=close}
end
return M
