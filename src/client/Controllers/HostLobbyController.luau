--!strict
local I18n = require(script.Parent.Parent.Localization)
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Run = game:GetService("RunService")
local View = require(script.Parent.MobaHUDView)
local Village = require(script.Parent.LobbyVillage)
local Config = require(RS.Shared.Config.VillageLobby)
local Cards = require(RS.Shared.Config.Battlefields).Cards
local Lobby = {}
local cream = Color3.fromRGB(255,240,204)
local v, size, scale = Vector3.new, UDim2.fromOffset, UDim2.fromScale
local center = Vector2.new(.5,.5)
local middle = scale(.5,.5)

local function captions(pad: Config.Pad): (string,string,string)
	local duel = pad.Mode == "SingleLane"
	local mode = if duel then "МОБА" else "АРЕНА"
	if pad.Training then return mode.."  •  БОТЫ","Тренировка",mode.." • БОТЫ" end
	if duel then
		local side = pad.Size/2
		local team = string.format("%d×%d",side,side)
		return mode,team,mode.."  "..team
	end
	return mode,pad.Size..(if pad.Size<5 then " игрока" else " игроков"),mode.."  "..pad.Size
end

-- A scroll for the valley, a throwing star for the arena and a practice
-- target on the two bot pads. Nothing on the surface intercepts input.
local function engrave(face: Part, pad: Config.Pad)
	local art = Instance.new("SurfaceGui")
	art.Name, art.Face, art.CanvasSize = "Inscription", Enum.NormalId.Right, Vector2.new(256,256)
	art.LightInfluence, art.Active = 0,false
	local color = pad.Color
	local function mark(x: number, y: number, w: number, h: number, angle: number, tint: Color3)
		local f = View.frame(art,"Mark",size(w,h),size(x,y))
		f.AnchorPoint, f.Rotation, f.BackgroundColor3 = center, angle, tint
		return f
	end
	local function circle(width: number, tint: Color3, stroke: number?)
		local rim = mark(128,128,width,width,0,tint)
		View.round(rim)
		if stroke then
			rim.BackgroundTransparency = 1
			View.rim(rim,tint,stroke)
		end
	end
	circle(194,color,2)
	for i=0,15 do
		local a = math.pi*i/8
		local major = i%4==0
		local w = if major then 15 else 5
		mark(128+math.sin(a)*111,128+math.cos(a)*111,w,15,
			-math.deg(a)+(if major then 45 else 0), if major then cream else color)
	end
	if pad.Training then
		circle(142,cream,9)
		circle(87,color,12)
		circle(37,cream)
	elseif pad.Mode == "Arena" then
		for i=0,3 do
			local a = i*math.pi/2
			for j=0,5 do
				local r = 29+j*10
				local bend = .25-j*.036
				mark(128+math.sin(a+bend)*r,128+math.cos(a+bend)*r,45-j*7,13,18-i*90,color)
			end
		end
		circle(83,color)
		circle(60,cream)
		circle(34,View.Ink)
	else
		mark(128,128,28,122,45,color)
		for _, s in {-1,1} do
			mark(128+46*s,128-46*s,34,34,45,cream)
			mark(128+46*s,128-46*s,17,17,45,View.Ink)
			mark(128+31*s,128+31*s,6,78,45,cream)
		end
	end
	art.Parent = face
end

local function seal(parent: Instance, gui: ScreenGui, id: string, pad: Config.Pad, title: string)
	local origin, radius, color = Config.Origin + pad.Offset, pad.Radius, pad.Color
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
	disc("Stone",radius+.51,.04,View.Ink)
	disc("Brass",radius+.34,.074,View.Brass)
	disc("Recess",radius+.19,.108,View.Ink)
	disc("Chakra",radius,.142,color,true)
	local face = disc("Seal",radius-.33,.176,View.Ink:Lerp(color,.15))
	engrave(face,pad)
	model.Parent = parent

	local panel = View.frame(gui,id,UDim2.new(),middle)
	panel.AnchorPoint = center
	panel.BackgroundColor3, panel.BackgroundTransparency = View.Ink,.055
	View.round(panel,6)
	local stroke = View.rim(panel,color,1.4)
	local mode, heading, compact = captions(pad)
	local function line(name: string, label: string, y: number, h: number, tint: Color3, maxSize: number)
		local t = View.label(panel,name,scale(.92,h),scale(.04,y),maxSize)
		I18n.set(t, label)
		t.Font, t.TextColor3 = Enum.Font.GothamBold,tint
		View.fit(t,maxSize)
		return t
	end
	local subtitle = line("Mode",mode,.08,.33,color,14)
	local description = line("Format",heading,.42,.49,cream,22)
	local small = line("Compact",compact,.12,.76,cream,16)
	local hint = title.."  •  "..(if pad.Training then "Тренировка с ботами" else heading)
	return {
		panel=panel, origin=origin, face=face, border=stroke, color=color, hint=hint,
		mode=subtitle, format=description, compact=small, training=pad.Training,
		edge=origin+v(0,.16,-radius-.45), onScreen=false,
	}
end

type Ring = {
	panel: Frame, origin: Vector3, face: Part, border: UIStroke, color: Color3, hint: string,
	mode: TextLabel, format: TextLabel, compact: TextLabel, training: boolean,
	edge: Vector3, onScreen: boolean,
}

-- Use each row's projected width to keep neighbouring labels apart. On
-- small screens merge the mode and size into one readable line.
local function place(ring: Ring, camera: Camera, pixels: number, safe: Vector2)
	local point, visible = camera:WorldToScreenPoint(ring.edge)
	ring.onScreen = false
	if not visible then return end
	local unit = pixels/math.max(1,point.Z)
	local compact = pixels < 950 or unit < 8.6
	local span = if compact or ring.training then 16.4 else 12.7
	local width = math.min(if ring.training then 194 else 158,math.floor(unit*span))
	local height = math.clamp(math.floor(unit*4),17,48)
	local x,y = math.floor(point.X),math.floor(point.Y-height*.5-2)
	if x-width*.5 < 2 or x+width*.5 > safe.X-2 or y-height*.5 < 2 or y+height*.5 > safe.Y*.86 then return end
	ring.onScreen = true
	ring.mode.Visible, ring.format.Visible, ring.compact.Visible = not compact,not compact,compact
	ring.panel.Size = size(width,height)
	ring.panel.Position = size(x,y)
end

function Lobby.Start()
	local player = Players.LocalPlayer
	local state = RS:WaitForChild("SurvivalState")
	if not state:GetAttribute("HeroSelectionRequired") then return end
	local lobby = state:WaitForChild("HostLobby")
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.DisplayOrder, gui.ResetOnSpawn = "MatchLobby",40,false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.Enabled = false
	local message = View.frame(gui,"Guidance",scale(.52,.082),scale(.5,.962))
	message.AnchorPoint = Vector2.new(.5,1)
	message.BackgroundColor3, message.BackgroundTransparency = View.Ink,.08
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize, limit.MinSize = Vector2.new(466,42),Vector2.new(0,28)
	limit.Parent = message
	View.round(message)
	local trim = View.rim(message,View.Brass,1.4)
	local text = View.label(message,"Hint",scale(.92,.72),middle,18)
	text.AnchorPoint, text.TextColor3 = center,cream
	View.fit(text,18)
	local pointer = View.frame(gui,"You",size(12,12),middle)
	pointer.BackgroundColor3 = cream
	pointer.AnchorPoint, pointer.Rotation, pointer.Visible = center,45,false
	pointer.ZIndex = 3
	View.rim(pointer,View.Ink,2)
	gui.Parent = player:WaitForChild("PlayerGui")

	local rejoin = Instance.new("TextButton")
	rejoin.Name, rejoin.Visible, rejoin.AnchorPoint = "Rejoin",false,Vector2.new(.5,0)
	rejoin.Position, rejoin.Size = UDim2.new(.5,0,0,4),UDim2.new(.72,0,0,46)
	rejoin.BackgroundColor3, rejoin.TextColor3, rejoin.Font = View.Gold,View.Ink,Enum.Font.GothamBold
	rejoin.BorderSizePixel, rejoin.TextScaled, rejoin.ZIndex = 0,true,6
	local cap = Instance.new("UISizeConstraint",rejoin)
	cap.MaxSize = Vector2.new(424,46)
	Instance.new("UITextSizeConstraint",rejoin).MaxTextSize = 17
	View.round(rejoin,8)
	rejoin.Parent = gui
	local nextRequest = 0
	rejoin.Activated:Connect(function()
		if not gui.Enabled or not rejoin.Visible or not rejoin.Active or os.clock()<nextRequest then return end
		local remote = lobby:FindFirstChild("Rejoin")
		if remote and remote:IsA("RemoteEvent") then
			nextRequest = os.clock()+1
			remote:FireServer()
		end
	end)

	local scene: Folder? = nil
	local fadeTrees: ((Vector3)->())? = nil
	local seals: {[string]: Ring} = {}
	local nearest: Ring? = nil
	local previous: CFrame? = nil
	local previousSize = Vector2.zero
	local previousSafe = Vector2.zero
	local function placeSigns()
		local camera = workspace.CurrentCamera
		if not camera or not gui.Enabled then return end
		local viewport, safe = camera.ViewportSize, gui.AbsoluteSize
		if previous ~= camera.CFrame or viewport ~= previousSize or safe ~= previousSafe then
			local pixels = viewport.Y/(2*math.tan(math.rad(camera.FieldOfView*.5)))
			for _,ring in seals do place(ring,camera,pixels,safe) end
			previous, previousSize, previousSafe = camera.CFrame, viewport, safe
		end
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local position = if root and root:IsA("BasePart") then root.Position else nil
		local closest: Ring? = nil
		local distance = 11^2
		local body: Vector3? = nil
		if position then
			if fadeTrees then fadeTrees(position) end
			body = camera:WorldToScreenPoint(position)
			local screen, visible = camera:WorldToScreenPoint(position + v(0,4.4,0))
			local visitors = lobby:GetAttribute("Visitors")
			pointer.Visible = visible and typeof(visitors) == "number" and visitors > 1
			pointer.Position = size(math.floor(screen.X),math.floor(screen.Y))
		else
			pointer.Visible = false
		end
		for _,ring in seals do
			local showLabel = ring.onScreen
			if position and body then
				local offset = position-ring.origin
				local d = offset.X^2 + offset.Z^2
				if d < distance then distance,closest = d,ring end
				-- Let the local avatar pass in front of a sign. The nearest
				-- format remains visible in the bottom guidance bar.
				if showLabel then
					local pos, extent = ring.panel.Position, ring.panel.Size
					local unit = viewport.Y/math.max(1,body.Z)
					showLabel = math.abs(body.X-pos.X.Offset)>extent.X.Offset*.5+2.2*unit
						or math.abs(body.Y-pos.Y.Offset)>extent.Y.Offset*.5+3.5*unit
				end
			end
			ring.panel.Visible = showLabel
		end
		if closest ~= nearest then
			if nearest then
				nearest.face.Color, nearest.border.Thickness = View.Ink:Lerp(nearest.color,.15),1.4
			end
			if closest then
				closest.face.Color, closest.border.Thickness = View.Ink:Lerp(closest.color,.37),2.8
			end
			nearest = closest
		end
		local busy = player:GetAttribute("QueueStatus") == "Busy"
		local ends = player:GetAttribute("RejoinEnds")
		local left = if typeof(ends)=="number" then math.ceil(ends-workspace:GetServerTimeNow()) else 0
		rejoin.Visible = left>0
		if rejoin.Visible then
			local mode = if player:GetAttribute("RejoinMode")=="Arena" then "Арена" else "Долина"
			rejoin.Active = not player:GetAttribute("RejoinBusy")
			I18n.set(rejoin, if rejoin.Active then "Вернуться в матч  ·  "..mode.."  ·  "..left.." с" else "Подключение…")
		end
		local suggested = player:GetAttribute("SuggestedMode")
		local hint = if player:GetAttribute("QueueMessage") then tostring(player:GetAttribute("QueueMessage"))
			elseif busy then "В Studio уже идёт матч" elseif closest then closest.hint
			elseif player:GetAttribute("PartyHint") then tostring(player:GetAttribute("PartyHint"))
			elseif suggested=="Arena" then "Арена шиноби  ·  оранжевые круги справа"
			elseif suggested=="SingleLane" then "Долина Завершения  ·  бирюзовые круги слева"
			else "Войди в круг, чтобы найти матч"
		if I18n.source(text) ~= hint then
			I18n.set(text, hint)
			trim.Color = if closest then closest.color else View.Brass
		end
	end
	local function show()
		local visible = player:GetAttribute("InVillage") == true
		local status = player:GetAttribute("QueueStatus")
		gui.Enabled = visible and (status == nil or status == "Busy")
		previous = nil
		if not visible then
			if scene then
				Run:UnbindFromRenderStep("VillageBanners")
				for _, ring in seals do ring.panel:Destroy() end
				scene:Destroy()
				scene, nearest, fadeTrees = nil,nil,nil
				table.clear(seals)
			end
			return
		end
		if scene then return end
		local folder = Instance.new("Folder")
		folder.Name = "LobbyVillage"
		scene = folder
		for _,card in Cards do
			for id,pad in Config.Pads do
				if pad.Mode == card.Id then seals[id] = seal(folder,gui,id,pad,card.Name) end
			end
		end
		fadeTrees = Village.build(folder,Config.Origin)
		folder.Parent = workspace
		Run:BindToRenderStep("VillageBanners",Enum.RenderPriority.Camera.Value+2,placeSigns)
	end
	player:GetAttributeChangedSignal("InVillage"):Connect(show)
	player:GetAttributeChangedSignal("QueueStatus"):Connect(show)
	show()
end
return Lobby
