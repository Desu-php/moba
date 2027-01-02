--!strict
local I18n = require(script.Parent.Parent.Localization)
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Run = game:GetService("RunService")
local View = require(script.Parent.MobaHUDView)
local Village = require(script.Parent.LobbyVillage)
local Config = require(RS.Shared.Config.VillageLobby)
local Timing = require(RS.Shared.Config.MatchSizes).Search
local Lobby = {observe=function(_key:string,_value:any?,_epoch:any?) end}
local cream = Color3.fromRGB(255,240,204)
local v, size, scale = Vector3.new, UDim2.fromOffset, UDim2.fromScale
local center = Vector2.new(.5,.5)
local middle = scale(.5,.5)

local function captions(pad: Config.Pad): (string,string,string,string)
	local mode = if pad.Mode == "SingleLane" then "МОБА" else "АРЕНА"
	if pad.Training then
		return mode, "Тренировка", mode.." • БОТЫ", mode.."  •  ".."Тренировка с ботами"
	end
	if pad.Side then
		local side = pad.Size/2
		local name = if pad.Side == "Blue" then "Альянс" else "Акацуки"
		local format = string.format("%d×%d",side,side)
		return name,mode.."  "..format,name.."  "..format,mode.."  "..format.."  •  "..name
	end
	local count = pad.Size..(if pad.Size<5 then " игрока" else " игроков")
	return mode,count,mode.."  "..pad.Size,"Арена шиноби".."  •  "..count
end

-- Each team has a distinct crest as well as a colour. Keep these static,
-- distance-limited inscriptions small even when every seat is visible.
local function engrave(face: Part, pad: Config.Pad)
	local art = Instance.new("SurfaceGui")
	art.Name, art.Face, art.CanvasSize = "Inscription", Enum.NormalId.Right, Vector2.new(256,256)
	art.LightInfluence, art.Active, art.MaxDistance = 0,false,108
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
	circle(200,color,4)
	for i=0,3 do
		local a = math.pi*i/2
		mark(128+math.sin(a)*104,128+math.cos(a)*104,17,17,45,cream)
	end
	if pad.Training then
		circle(139,cream,9)
		circle(84,color,12)
		circle(32,cream)
	elseif pad.Mode == "Arena" then
		for i=0,3 do
			local a = i*math.pi/2
			mark(128+math.sin(a)*44,128+math.cos(a)*44,32,73,22-i*90,color)
		end
		circle(66,cream)
		circle(33,View.Ink)
	elseif pad.Side == "Red" then
		for _, sign in {-1,1} do
			mark(128+28*sign,128,62,62,45,color)
			mark(128+28*sign,128,34,34,45,View.Ink)
		end
		mark(128,128,29,29,45,cream)
	else
		mark(128,128,98,98,45,color)
		mark(128,128,71,71,45,View.Ink)
		mark(128,128,39,39,45,cream)
	end
	art.Parent = face
end

type Ring = {
	origin: Vector3, face: Part, glow: Part, color: Color3, hint: string, wing: string, occupied: boolean,
}
type Sign = {
	panel: Frame, border: UIStroke, mode: TextLabel, format: TextLabel, compact: TextLabel,
	edge: Vector3, onScreen: boolean, training: boolean, halfSpan: number,
}

local function seal(parent: Instance, id: string, pad: Config.Pad): Ring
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
	local glow = disc("Chakra",radius,.142,color,true)
	local face = disc("Seal",radius-.33,.176,View.Ink:Lerp(color,.15))
	engrave(face,pad)
	model.Parent = parent

	local _,_,_,hint = captions(pad)
	return {origin=origin, face=face, glow=glow, color=color, hint=hint, wing=pad.Wing, occupied=false}
end

local function paint(ring: Ring, near: boolean)
	local tint = if ring.occupied then cream else ring.color
	ring.glow.Color = tint
	ring.face.Color = View.Ink:Lerp(tint,if ring.occupied then .1 elseif near then .45 else .15)
end

local function sign(gui: ScreenGui, id: string, pad: Config.Pad): Sign
	local color = pad.Color
	local panel = View.frame(gui,id,UDim2.new(),middle)
	panel.Visible = false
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
	-- Project one nameplate per bank of seats. Use the outermost centre
	-- from the shared layout so a wider group still has a centred sign.
	local far = pad.Offset
	for _, other in Config.Pads do
		if other.Wing == id and math.abs(other.Offset.X) > math.abs(far.X) then far = other.Offset end
	end
	return {
		panel=panel, border=stroke, mode=subtitle, format=description, compact=small,
		edge=Config.Origin+(pad.Offset+far)*.5-v(0,-.16,pad.Radius+.7),
		onScreen=false, training=pad.Training, halfSpan=math.abs(far.X-pad.Offset.X)*.5,
	}
end

-- Use each row's projected width to keep neighbouring labels apart. On
-- small screens merge the mode and size into one readable line.
local function place(ring: Sign, camera: Camera, pixels: number, safe: Vector2)
	local point = camera:WorldToScreenPoint(ring.edge)
	ring.onScreen = false
	if point.Z < 1 or point.Y < 0 or point.Y > safe.Y then return end
	local unit = pixels/math.max(1,point.Z)
	local compact = pixels < 720 or unit < 8.6
	local span = if compact or ring.training then 18 else 14
	local width = math.min(if ring.training then 194 else 158,math.floor(unit*span))
	local height = math.clamp(math.floor(unit*(if compact then 3.2 else 4.1)),17,46)
	local x,y = math.floor(point.X),math.floor(point.Y-height*.5-2)
	if width+8 >= safe.X or y-height*.5 < 2 or y+height*.5 > safe.Y*.86 then return end
	local clamped = math.clamp(x,width*.5+4,safe.X-width*.5-4)
	if math.abs(clamped-x) > unit*(ring.halfSpan+1) then return end
	x = clamped
	ring.onScreen = true
	ring.mode.Visible, ring.format.Visible, ring.compact.Visible = not compact,not compact,compact
	ring.panel.Size = size(width,height)
	ring.panel.Position = size(x,y)
end

local function counts(label: Sign, lobby: Instance, pad: Config.Pad)
	if pad.Training then return end
	local key="Waiting"..pad.Mode..pad.Size
	local count=lobby:GetAttribute(key)
	local side=pad.Side
	local filled=if side then lobby:GetAttribute(key..side) else count
	local capacity=if side then pad.Size/2 else pad.Size
	local known=typeof(filled)=="number" and typeof(count)=="number"
	local open=known and (filled :: number)<capacity
	local close=open and count==pad.Size-1
	local value=if known then tostring(filled).."/"..capacity else "—"
	local name,heading,compact=captions(pad)
	I18n.set(label.mode,name)
	I18n.set(label.format,(if side then heading.."  ·  " else "")..value)
	I18n.set(label.compact,(if side then compact.."  ·  " else name.."  ")..value)
	local tint=if close then Color3.fromRGB(116,247,182) elseif not known then View.Brass else pad.Color
	label.border.Color=tint
	label.panel.BackgroundColor3=if close then Color3.fromRGB(15,66,60) else View.Ink
	label.format.TextColor3,label.compact.TextColor3=tint,tint
end

-- One primary action. The two filters join the very same search as the pads.
local function shortcuts(gui: ScreenGui, lobby: Instance, player: Player)
	local bar=View.frame(gui,"Battle",UDim2.new(.52,0,0,52),UDim2.new(.5,0,1,-54))
	bar.AnchorPoint,bar.BackgroundTransparency,bar.ZIndex=Vector2.new(.5,1),1,8
	local cap=Instance.new("UISizeConstraint",bar)
	cap.MaxSize=Vector2.new(396,52)
	local function action(name:string, title:string, position:UDim2, extent:UDim2, primary:boolean):TextButton
		local b=Instance.new("TextButton")
		b.Name,b.Size,b.Position,b.ZIndex=name,extent,position,9
		b.Font,b.TextScaled,b.BorderSizePixel=Enum.Font.GothamBold,true,0
		b.TextColor3,b.BackgroundColor3=if primary then View.Ink else cream,if primary then View.Gold else View.Ink
		Instance.new("UITextSizeConstraint",b).MaxTextSize=if primary then 22 else 16
		local pad=Instance.new("UIPadding",b)
		pad.PaddingLeft,pad.PaddingRight=UDim.new(0,6),UDim.new(0,6)
		View.round(b,10)
		View.rim(b,if primary then cream else View.Brass,1.5)
		I18n.set(b,title)
		b.Parent=bar
		return b
	end
	local quick=action("Quick","Быстрый бой",size(0,0),UDim2.new(.6,-3,1,0),true)
	local menu=action("Filter","Любой режим",UDim2.new(.6,3,0,0),UDim2.new(.4,-3,1,0),false)
	local arena=action("Arena","Арена шиноби",size(0,-53),UDim2.new(.5,-3,0,46),false)
	local valley=action("SingleLane","Долина Завершения",UDim2.new(.5,3,0,-53),UDim2.new(.5,-3,0,46),false)
	local expanded=false
	local nextTap=0
	local function refresh()
		local count=(player:GetAttribute("PartyTotal") :: number?) or 1
		arena.Visible,valley.Visible=expanded and count<=8,expanded and count<=5
		bar.Visible=not lobby:GetAttribute("RewardsPaused") and not player:GetAttribute("QueueStatus")
			and not player:GetAttribute("RejoinBusy") and count<=8
		menu.Visible=count<=5
		quick.Size=if menu.Visible then UDim2.new(.6,-3,1,0) else scale(1,1)
		I18n.set(quick,if menu.Visible then "Быстрый бой" else "Арена шиноби")
		I18n.set(menu,if expanded then "Отменить" else "Любой режим".."  ▴")
	end
	menu.Activated:Connect(function() expanded=not expanded;refresh() end)
	for _,b in {quick,arena,valley} do
		b.Activated:Connect(function()
			if not gui.Enabled or not bar.Visible or not b.Visible or os.clock()<nextTap then return end
			local remote=lobby:FindFirstChild("QuickPlay")
			if not remote or not remote:IsA("RemoteEvent") then return end
			nextTap=os.clock()+Timing.InputCooldown
			expanded=false
			refresh()
			remote:FireServer("Quick",if b==quick then "Any" else b.Name)
		end)
	end
	for _,attr in {"PartyTotal","QueueStatus","RejoinBusy"} do player:GetAttributeChangedSignal(attr):Connect(refresh) end
	lobby:GetAttributeChangedSignal("RewardsPaused"):Connect(refresh)
	refresh()
	return function():number
		return if not bar.Visible then 0 elseif expanded then 161 else 108
	end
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
	local reservedHeight=shortcuts(gui,lobby,player)
	local message = View.frame(gui,"Guidance",scale(.52,.082),UDim2.new(.5,0,1,-6))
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
	local signs: {[string]: Sign} = {}
	local occupancy: RBXScriptConnection? = nil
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
			for _,label in signs do place(label,camera,pixels,safe) end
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
		if position then
			for _,ring in seals do
				local offset = position-ring.origin
				local d = offset.X^2 + offset.Z^2
				if d < distance then distance,closest = d,ring end
			end
		end
		for _,label in signs do
			local showLabel = label.onScreen
			if showLabel then
				local pos,extent=label.panel.Position,label.panel.Size
				if pos.Y.Offset+extent.Y.Offset*.5>safe.Y-reservedHeight()
					and math.abs(pos.X.Offset-safe.X*.5)<math.min(205,safe.X*.26)+extent.X.Offset*.5 then showLabel=false end
				if pos.Y.Offset-extent.Y.Offset*.5<60 and (rejoin.Visible or pos.X.Offset+extent.X.Offset*.5>safe.X-142) then showLabel=false end
			end
			if showLabel and body then
				local pos, extent = label.panel.Position, label.panel.Size
				local unit = viewport.Y/math.max(1,body.Z)
				showLabel = math.abs(body.X-pos.X.Offset)>extent.X.Offset*.5+2.2*unit
					or math.abs(body.Y-pos.Y.Offset)>extent.Y.Offset*.5+3.5*unit
			end
			if label.panel.Visible ~= showLabel then label.panel.Visible = showLabel end
		end
		if closest ~= nearest then
			if nearest then
				paint(nearest,false)
				signs[nearest.wing].border.Thickness = 1.4
			end
			if closest then
				paint(closest,true)
				signs[closest.wing].border.Thickness = 2.8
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
			elseif busy then "В Studio уже идёт матч"
			elseif lobby:GetAttribute("RewardsPaused") and (not closest or not Config.Pads[closest.wing].Training) then
				"Сбой сохранения. Доступны тренировки"
			elseif closest and closest.occupied then "Место занято · выбери свободный круг"
			elseif closest and not Config.Pads[closest.wing].Training then
				closest.hint.."  ·  "..(if lobby:GetAttribute("Waiting"..Config.Pads[closest.wing].Mode..Config.Pads[closest.wing].Size)==nil
					then "Пока нет данных" else tostring(lobby:GetAttribute("Waiting"..Config.Pads[closest.wing].Mode..Config.Pads[closest.wing].Size)).."/"..Config.Pads[closest.wing].Size)
			elseif closest then closest.hint
			elseif player:GetAttribute("PartyHint") then tostring(player:GetAttribute("PartyHint"))
			elseif suggested=="Arena" then "Арена · золотые круги · каждый за себя"
			elseif suggested=="SingleLane" then "МОБА · слева Альянс, справа Акацуки"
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
				if occupancy then occupancy:Disconnect(); occupancy = nil end
				for _, label in signs do label.panel:Destroy() end
				table.clear(signs)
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
		local function updateSeat(id: string)
			if id:sub(1,7)=="Waiting" then
				for wing,label in signs do
					local pad=Config.Pads[wing]
					local key="Waiting"..pad.Mode..pad.Size
					if id==key or (pad.Side and id==key..pad.Side) then counts(label,lobby,pad) end
				end
				return
			end
			local ring = seals[id]
			if not ring then return end
			ring.occupied = lobby:GetAttribute(id) ~= nil
			paint(ring,ring == nearest)
		end
		for id,pad in Config.Pads do
			seals[id] = seal(folder,id,pad)
			if id == pad.Wing then
				signs[id] = sign(gui,id,pad)
				counts(signs[id],lobby,pad)
			end
			updateSeat(id)
		end
		if next(seals) then occupancy = lobby.AttributeChanged:Connect(updateSeat) end
		fadeTrees = Village.build(folder,Config.Origin)
		folder.Parent = workspace
		Lobby.observe("Village",nil,nil)
		Run:BindToRenderStep("VillageBanners",Enum.RenderPriority.Camera.Value+2,placeSigns)
	end
	player:GetAttributeChangedSignal("InVillage"):Connect(show)
	player:GetAttributeChangedSignal("QueueStatus"):Connect(show)
	show()
end
return Lobby
