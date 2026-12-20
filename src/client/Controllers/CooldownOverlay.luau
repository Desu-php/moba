--!strict
local Run = game:GetService("RunService")
local Overlay = {}
type Display = {
	round: boolean, root: Frame, halves: {Frame}, gradients: {UIGradient}, label: TextLabel,
	finish: number, duration: number, seconds: number,
}
local displays: {[GuiObject]: Display} = {}
local ticking: {[Display]: boolean} = {}
local connection: RBXScriptConnection? = nil
local edge = NumberSequence.new({
	NumberSequenceKeypoint.new(0,1), NumberSequenceKeypoint.new(.499,1),
	NumberSequenceKeypoint.new(.501,0), NumberSequenceKeypoint.new(1,0),
})

local function create(icon: GuiObject): Display
	local root=Instance.new("Frame")
	root.Name="Cooldown";root.BackgroundTransparency=1;root.Size=UDim2.fromScale(1,1)
	root.ZIndex=2;root.Parent=icon
	local display: Display={round=icon:GetAttribute("RoundArt")==true,root=root,halves={},gradients={},label=Instance.new("TextLabel"),finish=0,duration=0,seconds=-1}
	for i=1,2 do
		-- Both gradients rotate around the centre of the original square.
		local right=i==1
		local clip=Instance.new("Frame")
		clip.Name=if right then "Right" else "Left"
		clip.BackgroundTransparency=1;clip.ClipsDescendants=true
		clip.Size=UDim2.fromScale(.5,1);clip.Position=UDim2.fromScale(if right then .5 else 0,0);clip.Parent=root
		local shade=Instance.new("Frame")
		shade.Name="Fog";shade.BorderSizePixel=0;shade.BackgroundColor3=Color3.fromRGB(42,48,59)
		shade.BackgroundTransparency=.22;shade.Size=UDim2.fromScale(2,1)
		shade.Position=UDim2.fromScale(if right then -1 else 0,0);shade.Parent=clip
		if display.round then Instance.new("UICorner",shade).CornerRadius=UDim.new(1,0) end
		local gradient=Instance.new("UIGradient")
		gradient.Transparency=edge;gradient.Parent=shade
		display.halves[i]=clip;display.gradients[i]=gradient
	end
	local label=display.label
	label.Name="Seconds";label.BackgroundTransparency=1;label.Size=UDim2.fromScale(.94,.78)
	label.AnchorPoint=Vector2.new(.5,.5);label.Position=UDim2.fromScale(.5,.5)
	label.TextColor3=Color3.fromRGB(248,250,252);label.TextStrokeTransparency=.2
	label.Font=Enum.Font.GothamBold;label.TextScaled=true;label.ZIndex=3;label.Parent=root
	local constraint=Instance.new("UITextSizeConstraint")
	constraint.MinTextSize=7;constraint.MaxTextSize=25;constraint.Parent=label
	displays[icon]=display
	root.Destroying:Connect(function()
		ticking[display]=nil
		if displays[icon]==display then displays[icon]=nil end
	end)
	return display
end

local function paint(d: Display, now: number)
	local left=d.finish-now
	if left<=0 then
		d.root.Visible=false;ticking[d]=nil
		return
	end
	local seconds=math.ceil(left)
	if seconds~=d.seconds then d.seconds=seconds;d.label.Text=tostring(seconds) end
	-- A sweep along the perimeter removes equal areas in equal time, even in
	-- the corners of a square icon. Start at twelve o'clock and move clockwise.
	local progress=math.clamp(1-left/d.duration,0,1)
	local quadrant=math.floor(progress*4+.5)
	local angle=if d.round then 360*progress else 90*quadrant+math.deg(math.atan((4*progress-quadrant)*2))
	d.halves[1].Visible=progress<.5
	d.gradients[1].Rotation=math.min(180,angle)
	d.gradients[2].Enabled=progress>.5
	d.gradients[2].Rotation=math.max(180,angle)
end

function Overlay.update(icon: GuiObject, remaining: number, duration: number)
	local cached=displays[icon]
	if remaining<=0 or duration<=0 then
		if cached then cached.root.Visible=false;ticking[cached]=nil end
		return
	end
	local d:Display
	if cached and cached.root.Parent==icon and cached.round==(icon:GetAttribute("RoundArt")==true) then
		d=cached
	else
		if cached then
			ticking[cached]=nil
			cached.root:Destroy()
		end
		d=create(icon)
	end
	local now=workspace:GetServerTimeNow()
	d.finish=now+remaining;d.duration=duration;d.root.Visible=true
	if not ticking[d] then ticking[d]=true;paint(d,now) end
	if not connection then
		connection=Run.PreRender:Connect(function()
			local frameTime=workspace:GetServerTimeNow()
			for active in ticking do paint(active,frameTime) end
			if not next(ticking) and connection then connection:Disconnect();connection=nil end
		end)
	end
end
return Overlay
