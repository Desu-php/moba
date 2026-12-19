--!strict
-- Both thumbs are tracked by InputObject identity, including outside the
-- original hit areas. Only the three GuiButtons consume world taps.
local Touch = {}

function Touch.diameter(width: number, height: number): number
	return math.max(1, math.floor(math.min(width * .194, height * .32, 160)))
end

function Touch.axes(x: number, y: number, radius: number): (number, number)
	local length = math.sqrt(x*x + y*y)
	local dead = radius * .15
	if length <= dead or radius <= 0 then return 0, 0 end
	local scale = math.min(1, (length-dead)/(radius-dead)) / length
	return x*scale, y*scale
end

function Touch.mount(jump: InputAction, tapView: () -> ())
	local View = require(script.Parent.MobaHUDView)
	local input = game:GetService("UserInputService")
	local gui = Instance.new("ScreenGui")
	gui.Name = "TouchMovement"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 7
	gui.Enabled = false

	local cyan = Color3.fromRGB(121,227,235)
	local function button(name: string)
		local b = Instance.new("TextButton")
		b.Name, b.Text, b.AutoButtonColor = name, "", false
		b.AnchorPoint = Vector2.new(.5,.5)
		b.BackgroundColor3 = View.Ink
		b.BackgroundTransparency = .24
		View.round(b)
		View.rim(b, View.Brass, 1.5).Transparency = .22
		b.Parent = gui
		return b
	end
	local function dot(parent: GuiObject, name: string, size: number, color: Color3)
		local f = View.frame(parent, name, UDim2.fromScale(size,size), UDim2.fromScale(.5,.5))
		f.AnchorPoint = Vector2.new(.5,.5)
		f.BackgroundColor3 = color
		View.round(f)
		return f
	end
	local pad = button("Move")
	pad.BackgroundTransparency = .53
	local track = dot(pad, "Track", .73, View.Ink)
	track.BackgroundTransparency = .78
	View.rim(track, cyan, 1).Transparency = .56
	for i = 0,7 do
		local angle = i * math.pi/4
		local mark = dot(pad, "Bearing", if i%2 == 0 then .048 else .022, View.Gold)
		mark.Position = UDim2.fromScale(.5+.43*math.cos(angle), .5+.43*math.sin(angle))
	end
	local knob = dot(pad, "Thumb", .39, View.Ink)
	knob.BackgroundTransparency = .18
	local rim = View.rim(knob, View.Gold, 2)
	local core = dot(knob, "Core", .64, cyan)
	core.BackgroundTransparency = .65
	dot(core, "Center", .35, View.Text)
	local leap = button("Jump")
	for _, y in {.4, .61} do
		for side = -1,1,2 do
			local bar = View.frame(leap, "Chevron", UDim2.fromScale(.33,.076), UDim2.fromScale(.5+.12*side,y))
			bar.AnchorPoint, bar.Rotation, bar.BackgroundColor3 = Vector2.new(.5,.5), side*39, View.Text
			View.round(bar)
		end
	end
	local binding = Instance.new("InputBinding")
	binding.Name = "TouchJump"
	binding.UIButton, binding.Parent = leap, jump
	local scope = button("Scout")
	local lens = dot(scope, "Lens", .49, View.Ink)
	View.rim(lens, View.Text, 2)
	dot(lens, "Pupil", .37, cyan)
	for side = -1,1,2 do
		local mark = dot(scope, "Focus", .085, View.Text)
		mark.Position = UDim2.fromScale(.5+side*.35,.5)
	end

	local move: InputObject? = nil
	local scout: InputObject? = nil
	local start = Vector2.zero
	local dragged = false
	local function releaseMove()
		move = nil
		knob.Position = UDim2.fromScale(.5,.5)
		rim.Color, core.BackgroundTransparency = View.Gold, .65
	end
	local function releaseScout()
		scout = nil
		scope.BackgroundColor3 = View.Ink
	end
	local function reset()
		releaseMove()
		releaseScout()
	end
	local function resize()
		reset()
		local size = gui.AbsoluteSize
		local d = Touch.diameter(size.X, size.Y)
		local small = math.clamp(math.floor(d*.43), math.min(40, d*.46), 58)
		pad.Size = UDim2.fromOffset(d,d)
		pad.Position = UDim2.new(0,d*.65,1,-d*.65)
		scope.Size, leap.Size = UDim2.fromOffset(small,small), UDim2.fromOffset(small,small)
		local y = -d*1.22 - small/2
		scope.Position = UDim2.new(0,d*.4,1,y)
		leap.Position = UDim2.new(0,d*.9,1,y)
	end
	pad.InputBegan:Connect(function(touch)
		if move or touch.UserInputType ~= Enum.UserInputType.Touch then return end
		move = touch
		rim.Color, core.BackgroundTransparency = cyan, .28
	end)
	scope.InputBegan:Connect(function(touch)
		if scout or touch.UserInputType ~= Enum.UserInputType.Touch then return end
		scout = touch
		start, dragged = Vector2.new(touch.Position.X,touch.Position.Y), false
		scope.BackgroundColor3 = Color3.fromRGB(46,100,120)
	end)
	input.TouchEnded:Connect(function(touch)
		if touch == move then
			releaseMove()
		elseif touch == scout then
			releaseScout()
			local delta = Vector2.new(touch.Position.X,touch.Position.Y)-start
			if not dragged and delta.Magnitude < 9 and touch.UserInputState == Enum.UserInputState.End then tapView() end
		end
	end)
	gui.Parent = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	resize()

	local function sample(enabled: boolean): (number, number, Vector2)
		if gui.Enabled ~= enabled then
			gui.Enabled = enabled
			if not enabled then reset() end
		end
		local x, y = 0, 0
		local view = Vector2.zero
		local stick = move
		if stick and stick.UserInputState == Enum.UserInputState.Cancel then
			releaseMove()
		elseif stick then
			local center = pad.AbsolutePosition + pad.AbsoluteSize*.5
			x,y = Touch.axes(stick.Position.X-center.X, stick.Position.Y-center.Y, pad.AbsoluteSize.X*.32)
			knob.Position = UDim2.fromScale(.5+x*.31,.5+y*.31)
		end
		local finger = scout
		if finger and finger.UserInputState == Enum.UserInputState.Cancel then
			releaseScout()
		elseif finger then
			local delta = Vector2.new(finger.Position.X,finger.Position.Y)-start
			if delta.Magnitude >= 9 then
				dragged = true
				view = Vector2.new(Touch.axes(delta.X,delta.Y,scope.AbsoluteSize.X*1.2))
			end
		end
		return x, y, view
	end
	return {sample=sample, reset=reset}
end

return Touch
