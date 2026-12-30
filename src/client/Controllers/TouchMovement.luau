--!strict
-- Follow the stick finger by identity so the other thumb can attack or aim.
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

function Touch.mount()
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
	local function dot(parent: GuiObject, name: string, size: number, color: Color3)
		local f = View.frame(parent, name, UDim2.fromScale(size,size), UDim2.fromScale(.5,.5))
		f.AnchorPoint = Vector2.new(.5,.5)
		f.BackgroundColor3 = color
		View.round(f)
		return f
	end
	local pad = Instance.new("TextButton")
	pad.Name, pad.Text, pad.AutoButtonColor = "Move", "", false
	pad.AnchorPoint = Vector2.new(.5,.5)
	pad.BackgroundColor3 = View.Ink
	View.round(pad)
	View.rim(pad, View.Brass, 1.5).Transparency = .22
	pad.Parent = gui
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
	local move: InputObject? = nil
	local tapUntil, recenter = 0, false
	local function nearCenter(touch: InputObject): boolean
		local center = pad.AbsolutePosition + pad.AbsoluteSize*.5
		return (Vector2.new(touch.Position.X,touch.Position.Y)-center).Magnitude <= pad.AbsoluteSize.X*.15
	end
	local function reset()
		tapUntil, recenter = 0, false
		move = nil
		knob.Position = UDim2.fromScale(.5,.5)
		rim.Color, core.BackgroundTransparency = View.Gold, .65
	end
	local function resize()
		reset()
		local size = gui.AbsoluteSize
		local d = Touch.diameter(size.X, size.Y)
		pad.Size = UDim2.fromOffset(d,d)
		pad.Position = UDim2.new(0,d*.65,1,-d*.65)
	end
	pad.InputBegan:Connect(function(touch)
		if move or touch.UserInputType ~= Enum.UserInputType.Touch then return end
		move = touch
		tapUntil = if nearCenter(touch) then os.clock()+.25 else 0
		rim.Color, core.BackgroundTransparency = cyan, .28
	end)
	input.TouchEnded:Connect(function(touch)
		if touch ~= move then return end
		local tap = touch.UserInputState == Enum.UserInputState.End and os.clock() <= tapUntil and nearCenter(touch)
		reset()
		recenter = tap
	end)
	gui.Parent = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	resize()

	local function sample(enabled: boolean): (number, number, boolean)
		if gui.Enabled ~= enabled then
			gui.Enabled = enabled
			if not enabled then reset() end
		end
		local x, y = 0, 0
		local tap = recenter
		recenter = false
		local stick = move
		if stick and (stick.UserInputState == Enum.UserInputState.Cancel or stick.UserInputState == Enum.UserInputState.End) then
			reset()
		elseif stick then
			if tapUntil > 0 and not nearCenter(stick) then tapUntil = 0 end
			local center = pad.AbsolutePosition + pad.AbsoluteSize*.5
			x,y = Touch.axes(stick.Position.X-center.X, stick.Position.Y-center.Y, pad.AbsoluteSize.X*.32)
			knob.Position = UDim2.fromScale(.5+x*.31,.5+y*.31)
		end
		return x, y, tap
	end
	return {sample=sample, reset=reset}
end

return Touch
