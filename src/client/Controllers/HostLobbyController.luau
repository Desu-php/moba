--!strict
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Run = game:GetService("RunService")
local View = require(script.Parent.MobaHUDView)
local Village = require(script.Parent.LobbyVillage)
local Config = require(RS.Shared.Config.VillageLobby)
local Cards = require(RS.Shared.Config.Battlefields).Cards
local Lobby = {}
local cream = Color3.fromRGB(255,240,204)
local v = Vector3.new
local size = UDim2.fromOffset
local center = Vector2.new(.5,.5)
local middle = UDim2.fromScale(.5,.5)

-- Layered, walk-through stone plinths. The luminous edge is exactly the
-- server's radius. Surface art is local and cannot intercept movement.
local function seal(parent: Instance, gui: ScreenGui, id: string, offset: Vector3, radius: number, color: Color3)
	local origin = Config.Origin + offset
	local model = Instance.new("Model")
	model.Name = id
	local function disc(name: string, r: number, h: number, tint: Color3, light: boolean?)
		local p = Instance.new("Part")
		p.Shape = Enum.PartType.Cylinder
		p.Name, p.Color = name, tint
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Material = if light then Enum.Material.Neon else Enum.Material.SmoothPlastic
		p.Size = v(.06,r*2,r*2)
		p.CFrame = CFrame.new(origin + v(0,h,0)) * CFrame.Angles(0,0,math.pi/2)
		p.Parent = model
		return p
	end
	disc("Stone",radius+.55,.04,Color3.fromHex("3A343A"))
	disc("Brass",radius+.42,.067,View.Brass)
	disc("Recess",radius+.26,.091,View.Ink)
	local edge = disc("Chakra",radius,.118,color,true)
	local face = disc("Seal",radius-.38,.144,View.Ink:Lerp(color,.15))
	local art = Instance.new("SurfaceGui")
	art.Name, art.Face, art.CanvasSize = "Inscription", Enum.NormalId.Right, Vector2.new(512,512)
	art.LightInfluence = 0
	local function mark(x: number, y: number, w: number, h: number, angle: number, tint: Color3)
		local f = View.frame(art,"Mark",size(w,h),size(x,y))
		f.AnchorPoint, f.Rotation, f.BackgroundColor3 = center, angle, tint
		return f
	end
	for _, width in {382,472} do
		local rim = mark(256,256,width,width,0,color)
		rim.BackgroundTransparency = 1
		View.round(rim)
		View.rim(rim,color,3)
	end
	for i=0,31 do
		local angle = math.pi*i/16
		local major = i%4==0
		mark(256+math.sin(angle)*214,256+math.cos(angle)*214, if major then 24 else 5, if major then 24 else 17,
			-math.deg(angle)+(if major then 45 else 0), if major then cream else color)
	end
	if id == "Arena" then
		-- Four blades of a throwing star.
		for i=0,3 do
			local a = i*math.pi/2
			for j=0,7 do
				local r = 64+j*13
				local bend = .25-j*.029
				mark(256+math.sin(a+bend)*r,256+math.cos(a+bend)*r,86-j*11,19,18-i*90,color)
			end
		end
		View.round(mark(256,256,167,167,0,color))
		View.round(mark(256,256,120,120,0,cream))
		View.round(mark(256,256,67,67,0,View.Ink))
	else
		mark(256,256,54,244,45,color)
		for _, sign in {-1,1} do
			mark(256+93*sign,256-93*sign,68,68,45,cream)
			mark(256+93*sign,256-93*sign,35,35,45,View.Ink)
			mark(256+61*sign,256+61*sign,9,156,45,cream)
		end
	end
	art.Parent = face
	local panel = View.frame(gui,id,UDim2.new(),middle)
	panel.AnchorPoint = center
	panel.BackgroundColor3 = View.Ink
	panel.BackgroundTransparency = .075
	View.round(panel,7)
	local stroke = View.rim(panel,color,1.7)
	local function line(name: string, y: number, h: number, tint: Color3)
		local t = View.label(panel,name,UDim2.fromScale(.93,h),UDim2.fromScale(.035,y),16)
		t.TextTruncate, t.TextScaled, t.TextColor3 = Enum.TextTruncate.None,true,tint
		return t
	end
	local heading = line("Mode",.06,.43,cream)
	heading.Font = Enum.Font.GothamBold
	local details = line("Players",.55,.34,color)
	model.Parent = parent
	return {heading=heading, details=details, edge=edge, border=stroke, face=face, panel=panel, anchor=origin+v(0,6.6,-4)}
end

type Ring = {heading: TextLabel, details: TextLabel, edge: Part, border: UIStroke, face: Part, panel: Frame, anchor: Vector3}

function Lobby.Start()
	local player = Players.LocalPlayer
	local state = RS:WaitForChild("SurvivalState")
	if not state:GetAttribute("HeroSelectionRequired") then return end
	local lobby = state:WaitForChild("HostLobby")
	local solo = lobby:WaitForChild("Solo") :: RemoteEvent
	local playerGui = player:WaitForChild("PlayerGui")
	local capacity = (state:GetAttribute("TeamCapacity") :: number)*2
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.DisplayOrder, gui.ResetOnSpawn = "MatchLobby",40,false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.Enabled = false
	local message = View.frame(gui,"Guidance",UDim2.fromScale(.58,.105),UDim2.new(.5,0,.965,0))
	message.AnchorPoint = Vector2.new(.5,1)
	message.BackgroundColor3, message.BackgroundTransparency = View.Ink,.08
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize, limit.MinSize = Vector2.new(504,48),Vector2.new(0,32)
	limit.Parent = message
	View.round(message)
	local trim = View.rim(message,View.Brass,1.4)
	local text = View.label(message,"Hint",UDim2.fromScale(.92,.72),middle,18)
	text.AnchorPoint, text.TextColor3 = center,cream
	View.fit(text,18)
	local practice = Instance.new("TextButton")
	practice.Name = "Solo"
	practice.AnchorPoint = Vector2.new(1,1)
	practice.Position = UDim2.fromScale(.985,.965)
	practice.Size = UDim2.new(.18,0,0,44)
	practice.BackgroundColor3 = View.Ink
	practice.Font = Enum.Font.GothamBold
	practice.TextColor3 = cream
	practice.Text = "Играть одному"
	practice.TextScaled = true
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize, cap.Parent = 16,practice
	local max = Instance.new("UISizeConstraint")
	max.MaxSize, max.Parent = Vector2.new(174,44),practice
	View.round(practice,10)
	View.rim(practice,View.Gold,1.5)
	practice.Visible = false
	practice.Activated:Connect(function() solo:FireServer() end)
	practice.Parent = gui
	gui.Parent = playerGui

	local scene: Folder? = nil
	local seals: {[string]: Ring} = {}
	local pointer = View.frame(gui,"You",size(12,12),middle)
	pointer.BackgroundColor3 = cream
	pointer.AnchorPoint, pointer.Rotation, pointer.Visible = center,45,false
	pointer.ZIndex = 3
	View.rim(pointer,View.Ink,2)
	local function placeSigns()
		local camera = workspace.CurrentCamera
		if not camera then return end
		local viewport = camera.ViewportSize
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			local screen, visible = camera:WorldToScreenPoint(root.Position + v(0,4.4,0))
			pointer.Visible = visible and (lobby:GetAttribute("Visitors") or 0) > 1
			pointer.Position = size(math.floor(screen.X),math.floor(screen.Y))
		else
			pointer.Visible = false
		end
		for _, ring in seals do
			local screen = camera:WorldToScreenPoint(ring.anchor)
			local width = math.clamp(viewport.Y*.34, math.min(156,viewport.X*.30), 288)
			local height = math.floor(width*.253)
			ring.panel.Size = size(width,height)
			ring.panel.Position = size(math.floor(screen.X),math.floor(screen.Y))
		end
	end
	local function show()
		local visible = player:GetAttribute("InVillage") == true
		gui.Enabled = visible
		if not visible then
			if scene then
				Run:UnbindFromRenderStep("VillageBanners")
				for _, ring in seals do ring.panel:Destroy() end
				scene:Destroy()
				scene = nil
				table.clear(seals)
			end
			return
		end
		if scene then return end
		local folder = Instance.new("Folder")
		folder.Name = "LobbyVillage"
		scene = folder
		for _, card in Cards do
			local pad = Config.Pads[card.Id]
			if not pad then continue end
			local ring = seal(folder,gui,card.Id,pad.Offset,pad.Radius,pad.Color)
			ring.heading.Text = card.Name
			seals[card.Id] = ring
		end
		folder.Parent = workspace
		Run:BindToRenderStep("VillageBanners", Enum.RenderPriority.Camera.Value + 2, placeSigns)
		Village.build(folder,Config.Origin)
	end
	player:GetAttributeChangedSignal("InVillage"):Connect(show)
	show()
	local nextTick = 0
	Run.Heartbeat:Connect(function()
		if not scene or os.clock() < nextTick then return end
		nextTick = os.clock()+.1
		local selected = player:GetAttribute("QueueMode")
		local status = player:GetAttribute("QueueStatus")
		local now = workspace:GetServerTimeNow()
		local hint = "Войди в круг, чтобы найти матч"
		local accent = View.Brass
		for _, card in Cards do
			local id = card.Id
			local ring = seals[id]
			if not ring then continue end
			local count = (lobby:GetAttribute("Count"..id) or 0) :: number
			local deadline = lobby:GetAttribute("Ends"..id)
			local seconds = if typeof(deadline)=="number" then math.max(0,math.ceil(deadline-now)) else nil
			local color = Config.Pads[id].Color
			local active = selected == id
			local detail = if seconds then "Старт через "..seconds.." с" elseif id == "SingleLane" then "Одна линия" else "Каждый за себя"
			ring.details.Text = string.format("%s  ·  %d/%d",detail,count,capacity)
			ring.edge.Transparency = if active then 0 else .15+.12*math.sin(now*2.5)
			ring.face.Color = View.Ink:Lerp(color,if active then .37 else .15)
			ring.border.Thickness = if active then 3 else 1.7
			if active then
				accent = color
				hint = (if seconds then "Старт через "..seconds.." с" else "Ищем игроков").."  ·  Для отмены выйди из круга"
			end
		end
		if status == "Departing" then hint = "Подключаемся к серверу…"
		elseif status == "Gathering" then hint = "Ждём подключения участников…"
		elseif status == "Retry" then hint = "Переход не удался. Выйди из круга и зайди снова"
		elseif status == "Busy" then hint = "В Studio уже идёт матч" end
		practice.Visible = not status and selected == "SingleLane" and lobby:GetAttribute("CountSingleLane") == 1
		text.Text, trim.Color = hint,accent
	end)
end
return Lobby
